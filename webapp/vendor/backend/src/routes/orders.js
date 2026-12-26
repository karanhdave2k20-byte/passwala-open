// Orders, appointments and tickets that customers booked on the vendor's
// shops, services and events (the customer app's app_bookings rows).
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { cleanText, paging, requireUuid } from '../lib/validate.js';
import { requireApproved } from '../middleware/auth.js';
import { notify } from '../services/notify.js';

const router = express.Router();
router.use(['/orders', '/dashboard', '/stats'], requireApproved);

// The customer's name and phone are shown so the vendor can deliver / call.
const BASE_SELECT = 'id, reference, kind, status, quantity, scheduled_at, notes, subtotal, delivery_fee, discount, total, '
  + 'payment_method, payment_status, cancelled_at, created_at, updated_at, '
  + 'items:app_booking_items(product_id, product_name, unit_price, quantity, line_total), '
  + 'customer:app_users(full_name, phone), '
  + 'address:app_addresses(label, full_name, mobile_number, house_flat, street_area, full_address, landmark, city, postal_code, latitude, longitude), '
  + 'shop:app_shops(id, name), service:app_services(id, name), event:app_events(id, title, starts_at, event_type)';
// Event tickets: which ticket type and date/session was bought, and gate entry.
// These columns come from the event-tickets and ticket-scan migrations.
const ORDER_SELECT = `${BASE_SELECT}, ticket_id, ticket_name, event_date_id, checked_in_at, `
  + 'event_date:app_event_dates(id, starts_at, ends_at, venue, city)';

const missingColumn = (error) => error && ['42703', 'PGRST204', 'PGRST200'].includes(error.code);

/** Runs build(select) with the ticket columns; on a database that has not run
 *  the ticket migrations yet, runs it again without them. */
async function selectOrders(build) {
  const first = await build(ORDER_SELECT);
  if (!missingColumn(first.error)) return check(first);
  const legacy = await build(BASE_SELECT.replace(', event_type)', ')'));
  return check(legacy);
}

/** Ids of everything this vendor owns (active or not, so old orders still show). */
async function ownedIds(vendorId) {
  const [shops, services, events] = await Promise.all([
    db.from('app_shops').select('id').eq('vendor_id', vendorId),
    db.from('app_services').select('id').eq('vendor_id', vendorId),
    db.from('app_events').select('id').eq('vendor_id', vendorId),
  ]);
  return {
    shops: check(shops).map((r) => r.id),
    services: check(services).map((r) => r.id),
    events: check(events).map((r) => r.id),
  };
}

/** PostgREST or() filter matching bookings on the vendor's listings, or null. */
function ownerFilter(ids) {
  const parts = [];
  if (ids.shops.length) parts.push(`shop_id.in.(${ids.shops.join(',')})`);
  if (ids.services.length) parts.push(`service_id.in.(${ids.services.join(',')})`);
  if (ids.events.length) parts.push(`event_id.in.(${ids.events.join(',')})`);
  return parts.length ? parts.join(',') : null;
}

const STATUS_GROUPS = {
  new: ['pending', 'confirmed'],
  active: ['pending', 'confirmed', 'in_progress'],
  past: ['completed', 'cancelled'],
};

router.get('/orders', handle(async (req, res) => {
  const filter = ownerFilter(await ownedIds(req.vendor.id));
  if (!filter) return res.json({ success: true, orders: [] });
  const { from, to } = paging(req);
  const s = String(req.query.status || '');
  const orders = await selectOrders((cols) => {
    let query = db.from('app_bookings').select(cols).or(filter)
      .order('created_at', { ascending: false }).range(from, to);
    if (['shop_order', 'service', 'event'].includes(req.query.kind)) query = query.eq('kind', req.query.kind);
    if (STATUS_GROUPS[s]) query = query.in('status', STATUS_GROUPS[s]);
    else if (['pending', 'confirmed', 'in_progress', 'completed', 'cancelled'].includes(s)) query = query.eq('status', s);
    return query;
  });
  res.json({ success: true, orders });
}));

async function ownOrder(id, vendorId) {
  requireUuid(id, 'Order');
  const filter = ownerFilter(await ownedIds(vendorId));
  if (!filter) fail(404, 'Order not found.');
  const row = check(await db.from('app_bookings').select('*').eq('id', id).or(filter).maybeSingle());
  if (!row) fail(404, 'Order not found.');
  return row;
}

router.get('/orders/:id', handle(async (req, res) => {
  const row = await ownOrder(req.params.id, req.vendor.id);
  const order = await selectOrders((cols) => db.from('app_bookings').select(cols).eq('id', row.id).single());
  res.json({ success: true, order });
}));

// Which status a vendor may move an order to, from which statuses.
const MOVES = {
  confirmed: ['pending'],
  in_progress: ['pending', 'confirmed'],
  completed: ['confirmed', 'in_progress'],
  cancelled: ['pending', 'confirmed', 'in_progress'],
};

const CUSTOMER_TEXT = {
  confirmed: (ref, name) => ['Order accepted', `${name} accepted ${ref}.`],
  in_progress: (ref, name, kind) => [
    kind === 'shop_order' ? 'Order on the way' : 'Booking in progress',
    kind === 'shop_order' ? `${name} is preparing / delivering ${ref}.` : `${name} has started ${ref}.`,
  ],
  completed: (ref, name, kind) => [
    kind === 'shop_order' ? 'Order delivered' : 'Booking completed',
    `${ref} from ${name} is complete. Thank you!`,
  ],
  cancelled: (ref, name, kind, reason) => ['Booking cancelled by seller',
    `${name} cancelled ${ref}.${reason ? ` Reason: ${reason}` : ''} Any wallet payment is refunded.`],
};

router.patch('/orders/:id/status', handle(async (req, res) => {
  const status = String(req.body?.status || '');
  if (!MOVES[status]) fail(400, 'Status must be confirmed, in_progress, completed or cancelled.');
  const reason = cleanText(req.body?.reason, 200);
  const current = await ownOrder(req.params.id, req.vendor.id);

  const patch = { status };
  if (status === 'cancelled') patch.cancelled_at = new Date().toISOString();
  // Cash orders are paid when they are completed. A service stays unpaid: the
  // customer now pays with UPI in the app, or the vendor taps "Cash received".
  const payLater = current.kind === 'service' && Number(current.total) > 0;
  if (status === 'completed' && !payLater && current.payment_method === 'cash' && current.payment_status === 'pending') {
    patch.payment_status = 'paid';
  }
  // Conditional update: only one request can make each move.
  const updated = check(await db.from('app_bookings').update(patch)
    .eq('id', current.id).in('status', MOVES[status]).select('*').maybeSingle());
  if (!updated) {
    const now = check(await db.from('app_bookings').select('status').eq('id', current.id).single());
    fail(409, `This order is ${now.status.replace('_', ' ')} and cannot be moved to ${status.replace('_', ' ')}.`);
  }

  if (status === 'cancelled') {
    if (updated.kind === 'event') {
      // A ticket type keeps its own seats; otherwise the event's seats are used.
      if (updated.ticket_id) await db.rpc('app_release_ticket_seats', { p_ticket_id: updated.ticket_id, p_qty: updated.quantity });
      else await db.rpc('app_release_event_seats', { p_event_id: updated.event_id, p_qty: updated.quantity });
    }
    if (updated.kind === 'shop_order') {
      await db.rpc('app_return_product_stock', { p_booking_id: updated.id });
    }
    const refund = await db.rpc('app_refund_booking', {
      p_booking_id: updated.id, p_description: `Refund for ${updated.reference} (cancelled by seller)`,
    });
    if (refund.error) console.error('vendor-cancel refund failed for', updated.reference, refund.error.message);
  }

  let [title, body] = CUSTOMER_TEXT[status](updated.reference, req.vendor.business_name, updated.kind, reason);
  if (status === 'completed' && updated.kind === 'service' && updated.payment_status === 'pending') {
    title = 'Service completed: please pay';
    body = `${updated.reference} from ${req.vendor.business_name} is complete. Pay ₹${updated.total} in My Bookings with Paytm or any UPI app, or in cash.`;
  }
  await notify(updated.user_id, title, body,
    updated.kind === 'shop_order' ? 'orders' : updated.kind === 'service' ? 'services' : 'events',
    { bookingId: updated.id });

  const order = await selectOrders((cols) => db.from('app_bookings').select(cols).eq('id', updated.id).single());
  res.json({ success: true, order });
}));

// A completed service was paid in cash.
router.post('/orders/:id/cash-received', handle(async (req, res) => {
  const current = await ownOrder(req.params.id, req.vendor.id);
  const paid = check(await db.from('app_bookings').update({ payment_status: 'paid' })
    .eq('id', current.id).eq('kind', 'service').eq('status', 'completed').eq('payment_method', 'cash').eq('payment_status', 'pending')
    .select('*').maybeSingle());
  if (!paid) fail(409, current.payment_status === 'paid' ? 'This booking is already paid.' : 'Complete the booking first.');
  await notify(paid.user_id, 'Cash received', `${req.vendor.business_name} received ₹${paid.total} in cash for ${paid.reference}.`,
    'services', { bookingId: paid.id });
  const order = await selectOrders((cols) => db.from('app_bookings').select(cols).eq('id', paid.id).single());
  res.json({ success: true, order });
}));

// Move a service booking to a new time. The customer is told and can still
// cancel from their app (allowed until the booking starts).
router.patch('/orders/:id/reschedule', handle(async (req, res) => {
  const current = await ownOrder(req.params.id, req.vendor.id);
  if (current.kind !== 'service') fail(400, 'Only service bookings can be rescheduled.');
  const when = new Date(req.body?.scheduledAt);
  if (Number.isNaN(when.getTime()) || when.getTime() < Date.now() + 30 * 60 * 1000) {
    fail(400, 'Choose a time at least 30 minutes from now.');
  }
  if (when.getTime() > Date.now() + 60 * 24 * 60 * 60 * 1000) fail(400, 'You can reschedule up to 60 days ahead.');
  const reason = cleanText(req.body?.reason, 200);

  const updated = check(await db.from('app_bookings')
    .update({ scheduled_at: when.toISOString() })
    .eq('id', current.id).in('status', ['pending', 'confirmed']).select('*').maybeSingle());
  if (!updated) {
    const now = check(await db.from('app_bookings').select('status').eq('id', current.id).single());
    fail(409, `This booking is ${now.status.replace('_', ' ')} and cannot be rescheduled.`);
  }
  const shown = when.toLocaleString('en-IN', {
    timeZone: 'Asia/Kolkata', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit',
  });
  await notify(updated.user_id, 'Booking rescheduled',
    `${req.vendor.business_name} moved ${updated.reference} to ${shown}.${reason ? ` Reason: ${reason}` : ''}`
      + ' You can cancel it from My Bookings if this time does not suit you.',
    'services', { bookingId: updated.id });

  const order = await selectOrders((cols) => db.from('app_bookings').select(cols).eq('id', updated.id).single());
  res.json({ success: true, order });
}));

// Real business numbers for the dashboards: bookings per day for the last
// `days` days (India time) by kind, and per event: tickets sold, revenue and
// seats left. Read-only; counts only what is in app_bookings.
router.get('/stats', handle(async (req, res) => {
  const days = Math.min(Math.max(parseInt(req.query.days, 10) || 30, 7), 90);
  const ids = await ownedIds(req.vendor.id);
  const filter = ownerFilter(ids);
  const dayMs = 24 * 60 * 60 * 1000;
  const istOffset = 5.5 * 60 * 60 * 1000;
  const todayIst = Math.floor((Date.now() + istOffset) / dayMs);
  const since = new Date((todayIst - days + 1) * dayMs - istOffset).toISOString();

  const daily = [];
  for (let i = days - 1; i >= 0; i--) {
    daily.push({ date: new Date((todayIst - i) * dayMs).toISOString().slice(0, 10), orders: 0, services: 0, tickets: 0, revenue: 0 });
  }
  const byDate = new Map(daily.map((d) => [d.date, d]));
  if (filter) {
    const rows = check(await db.from('app_bookings').select('kind, status, quantity, total, payment_status, created_at')
      .or(filter).gte('created_at', since).neq('status', 'cancelled').limit(10000));
    for (const r of rows) {
      const key = new Date(new Date(r.created_at).getTime() + istOffset).toISOString().slice(0, 10);
      const d = byDate.get(key);
      if (!d) continue;
      if (r.kind === 'shop_order') d.orders += 1;
      else if (r.kind === 'service') d.services += 1;
      else d.tickets += r.quantity || 1;
      if (r.payment_status === 'paid') d.revenue = Math.round((d.revenue + Number(r.total)) * 100) / 100;
    }
  }

  let events = [];
  if (ids.events.length) {
    const [evRows, tickets, sold] = await Promise.all([
      db.from('app_events').select('id, title, starts_at, status, total_seats, available_seats').in('id', ids.events)
        .order('starts_at', { ascending: false }).limit(100),
      db.from('app_event_tickets').select('event_id, total_seats, available_seats').in('event_id', ids.events).eq('is_active', true),
      db.from('app_bookings').select('event_id, quantity, total, payment_status').in('event_id', ids.events)
        .eq('kind', 'event').neq('status', 'cancelled').limit(20000),
    ]);
    const t = check(tickets), s = check(sold);
    events = check(evRows).map((e) => {
      const mine = t.filter((x) => x.event_id === e.id);
      // Seats left: the ticket types' seats when they have them, else the event's.
      const counted = mine.filter((x) => x.total_seats !== null);
      const totalSeats = mine.length ? (counted.length ? counted.reduce((a, x) => a + x.total_seats, 0) : null) : e.total_seats;
      const seatsLeft = mine.length ? (counted.length ? counted.reduce((a, x) => a + (x.available_seats ?? 0), 0) : null) : e.available_seats;
      const bookings = s.filter((b) => b.event_id === e.id);
      return {
        id: e.id,
        title: e.title,
        startsAt: e.starts_at,
        status: e.status ?? 'published',
        ticketsSold: bookings.reduce((a, b) => a + (b.quantity || 1), 0),
        revenue: Math.round(bookings.filter((b) => b.payment_status === 'paid').reduce((a, b) => a + Number(b.total), 0) * 100) / 100,
        totalSeats,
        seatsLeft,
      };
    });
  }
  res.json({ success: true, days, daily, events });
}));

// Numbers for the dashboard header (today = India time).
router.get('/dashboard', handle(async (req, res) => {
  const ids = await ownedIds(req.vendor.id);
  const filter = ownerFilter(ids);
  const ist = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
  const startOfDay = new Date(Date.UTC(ist.getUTCFullYear(), ist.getUTCMonth(), ist.getUTCDate()) - 5.5 * 60 * 60 * 1000).toISOString();

  let today = [], activeCount = 0;
  if (filter) {
    today = check(await db.from('app_bookings').select('status, total').or(filter).gte('created_at', startOfDay));
    const { count, error } = await db.from('app_bookings').select('id', { count: 'exact', head: true })
      .or(filter).in('status', STATUS_GROUPS.active);
    check({ data: null, error });
    activeCount = count || 0;
  }
  const productCount = ids.shops.length
    ? (await db.from('app_products').select('id', { count: 'exact', head: true }).in('shop_id', ids.shops)).count || 0
    : 0;
  const live = async (table) => {
    const { count } = await db.from(table).select('id', { count: 'exact', head: true }).eq('vendor_id', req.vendor.id).eq('is_active', true);
    return count || 0;
  };
  const [shops, services, events] = await Promise.all([live('app_shops'), live('app_services'), live('app_events')]);

  res.json({
    success: true,
    dashboard: {
      ordersToday: today.filter((o) => o.status !== 'cancelled').length,
      earnedToday: Math.round(today.filter((o) => o.status !== 'cancelled').reduce((s, o) => s + Number(o.total), 0) * 100) / 100,
      activeOrders: activeCount,
      products: productCount,
      shops, services, events,
    },
  });
}));

export default router;
