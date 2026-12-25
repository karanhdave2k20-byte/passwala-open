// Every order, service booking and event ticket, with status changes.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { listed, pageOf } from '../lib/query.js';
import { cleanText, requireUuid, searchTerm } from '../lib/validate.js';
import { audit } from '../services/audit.js';
import { notify } from '../services/notify.js';
import { gateState, indiaTime } from '../lib/gate.js';

const router = express.Router();

const LIST = 'id, reference, kind, status, quantity, total, payment_method, payment_status, scheduled_at, created_at, checked_in_at, '
  + 'customer:app_users(id, full_name, phone), shop:app_shops(id, name), service:app_services(id, name), event:app_events(id, title, starts_at)';
const DETAIL = 'id, reference, kind, status, quantity, scheduled_at, notes, subtotal, delivery_fee, discount, total, '
  + 'payment_method, payment_status, cancelled_at, created_at, updated_at, checked_in_at, ticket_name, '
  + 'items:app_booking_items(product_name, unit_price, quantity, line_total), '
  + 'customer:app_users(id, full_name, phone, email), '
  + 'address:app_addresses(label, full_name, mobile_number, full_address, landmark, city, postal_code), '
  + 'shop:app_shops(id, name, phone, vendor:app_vendors(id, business_name, phone)), '
  + 'service:app_services(id, name, provider_name, provider_phone, vendor:app_vendors(id, business_name, phone)), '
  + 'event:app_events(id, title, starts_at, venue, city, vendor:app_vendors(id, business_name, phone))';
const STATUSES = ['pending', 'confirmed', 'in_progress', 'completed', 'cancelled'];

router.get('/bookings', handle(async (req, res) => {
  const p = pageOf(req);
  let q = db.from('app_bookings').select(LIST, { count: 'exact' }).order('created_at', { ascending: false });
  const s = String(req.query.status || '');
  if (s === 'open') q = q.in('status', ['pending', 'confirmed', 'in_progress']);
  else if (STATUSES.includes(s)) q = q.eq('status', s);
  if (['shop_order', 'service', 'event'].includes(req.query.kind)) q = q.eq('kind', req.query.kind);
  const term = searchTerm(req.query.q).replace(/\s/g, '').toUpperCase();
  if (term) q = q.ilike('reference', `*${term}*`);
  if (/^\d{4}-\d{2}-\d{2}$/.test(req.query.from || '')) q = q.gte('created_at', `${req.query.from}T00:00:00+05:30`);
  if (/^\d{4}-\d{2}-\d{2}$/.test(req.query.to || '')) q = q.lte('created_at', `${req.query.to}T23:59:59+05:30`);
  const out = await listed(q, p);
  res.json({ success: true, bookings: out.rows, total: out.total, page: out.page, limit: out.limit });
}));

router.get('/bookings/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Booking');
  const booking = check(await db.from('app_bookings').select(DETAIL).eq('id', id).maybeSingle());
  if (!booking) fail(404, 'Booking not found.');
  res.json({ success: true, booking });
}));

// Which status an admin may move a booking to, from which statuses.
const MOVES = {
  confirmed: ['pending'],
  in_progress: ['pending', 'confirmed'],
  completed: ['confirmed', 'in_progress'],
  cancelled: ['pending', 'confirmed', 'in_progress'],
};
const TEXT = {
  confirmed: (ref) => ['Booking confirmed', `${ref} is confirmed.`],
  in_progress: (ref, kind) => [kind === 'shop_order' ? 'Order on the way' : 'Booking in progress', `${ref} is in progress.`],
  completed: (ref, kind) => [kind === 'shop_order' ? 'Order delivered' : 'Booking completed', `${ref} is complete. Thank you!`],
  cancelled: (ref, kind, reason) => ['Booking cancelled',
    `Passwala cancelled ${ref}.${reason ? ` Reason: ${reason}` : ''} Any wallet payment is refunded.`],
};

/** Gives back seats, stock and any online payment of a cancelled booking.
 *  True when money was refunded. */
export async function undoBooking(booking) {
  if (booking.kind === 'event' && booking.event_id) {
    if (booking.ticket_id) await db.rpc('app_release_ticket_seats', { p_ticket_id: booking.ticket_id, p_qty: booking.quantity });
    else await db.rpc('app_release_event_seats', { p_event_id: booking.event_id, p_qty: booking.quantity });
  }
  if (booking.kind === 'shop_order') await db.rpc('app_return_product_stock', { p_booking_id: booking.id });
  const refund = await db.rpc('app_refund_booking', {
    p_booking_id: booking.id, p_description: `Refund for ${booking.reference} (cancelled by Passwala)`,
  });
  if (refund.error) console.error('admin-cancel refund failed for', booking.reference, refund.error.message);
  return refund.data === 'REFUNDED';
}

router.patch('/bookings/:id/status', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Booking');
  const status = String(req.body?.status || '');
  if (!MOVES[status]) fail(400, 'Status must be confirmed, in_progress, completed or cancelled.');
  const reason = cleanText(req.body?.reason, 200);
  const current = check(await db.from('app_bookings').select('*').eq('id', id).maybeSingle());
  if (!current) fail(404, 'Booking not found.');

  const patch = { status };
  if (status === 'cancelled') patch.cancelled_at = new Date().toISOString();
  if (status === 'completed' && current.payment_method === 'cash' && current.payment_status === 'pending') {
    patch.payment_status = 'paid';
  }
  // Conditional update: only one request can make each move.
  const updated = check(await db.from('app_bookings').update(patch)
    .eq('id', id).in('status', MOVES[status]).select('*').maybeSingle());
  if (!updated) fail(409, `This booking is ${current.status.replace('_', ' ')} and cannot be moved to ${status.replace('_', ' ')}.`);

  const refunded = status === 'cancelled' && await undoBooking(updated);
  const [title, body] = TEXT[status](updated.reference, updated.kind, reason);
  await notify(updated.user_id, title, body,
    updated.kind === 'shop_order' ? 'orders' : updated.kind === 'service' ? 'services' : 'events',
    { bookingId: updated.id });
  await audit(req, `booking_${status}`, 'booking', id, { reference: updated.reference, from: current.status, reason, refunded });

  const booking = check(await db.from('app_bookings').select(DETAIL).eq('id', id).single());
  res.json({ success: true, booking, refunded });
}));

// Everyone with a ticket for one event, and who already came in.
router.get('/events/:id/guests', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Event');
  const rows = check(await db.from('app_bookings')
    .select('id, reference, status, quantity, total, ticket_name, scheduled_at, checked_in_at, created_at, customer:app_users(id, full_name, phone)')
    .eq('event_id', id).order('created_at', { ascending: false }).limit(1000));
  const valid = rows.filter((r) => r.status !== 'cancelled');
  const people = (list) => list.reduce((n, r) => n + r.quantity, 0);
  res.json({
    success: true,
    guests: rows,
    totals: {
      tickets: people(valid),
      entered: people(valid.filter((r) => r.checked_in_at)),
      amount: valid.reduce((n, r) => n + Number(r.total), 0),
    },
  });
}));

// Mark a ticket as entered from the panel (same rules as the scan at the gate).
router.post('/bookings/:id/check-in', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Booking');
  const row = check(await db.from('app_bookings').select('*').eq('id', id).eq('kind', 'event').maybeSingle());
  if (!row) fail(404, 'Ticket not found.');
  if (row.status === 'cancelled') fail(409, 'This ticket was cancelled.');
  if (row.checked_in_at) fail(409, `This ticket was already used on ${indiaTime(row.checked_in_at)}.`);
  const gate = await gateState(row);
  if (gate.state === 'early') fail(409, `Entry opens on ${indiaTime(gate.opens)}, 1 hour before the event.`);
  if (gate.state === 'over') fail(409, `This event was on ${indiaTime(gate.start)}. It is over.`);
  const done = check(await db.from('app_bookings').update({ checked_in_at: new Date().toISOString(), status: 'completed' })
    .eq('id', id).is('checked_in_at', null).neq('status', 'cancelled').select('checked_in_at').maybeSingle());
  if (!done) fail(409, 'This ticket was already used.');
  await notify(row.user_id, 'Entry confirmed', `Your ticket ${row.reference} was checked at the entry.`, 'events', { bookingId: id });
  await audit(req, 'ticket_check_in', 'booking', id, { reference: row.reference });
  res.json({ success: true, checkedInAt: done.checked_in_at });
}));

export default router;
