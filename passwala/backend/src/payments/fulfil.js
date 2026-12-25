// Finishes what a UPI payment was for. The money first reaches the customer's
// wallet (app_payment_settle); then, by itself, the event ticket is booked or
// the completed service is paid. When that is not possible any more (sold out,
// already paid), the money simply stays in the wallet and the customer is told.
import { db } from '../config/supabase.js';
import { check, fail, HttpError } from '../lib/http.js';
import { cleanText, isUuid, money, requireUuid } from '../lib/validate.js';
import { couponCode, couponDiscount } from '../lib/coupons.js';
import { createBooking, ownAddress, payBooking, priceEvent, priceShopOrder } from '../routes/bookings.js';
import { notify } from '../services/notify.js';

const missing = (error) => error?.code === 'PGRST204' || error?.code === '42703';

async function afterCoupon(user, body, row) {
  const code = couponCode(body.couponCode);
  return money(row.total - (code ? await couponDiscount(code, user.id, row.kind, row.subtotal) : 0));
}

/** Checks, before any money is paid, what the payment is for (null = just add
 *  money) and what it costs right now. */
export async function readIntent(user, raw) {
  if (raw == null) return null;
  if (raw.type === 'event') {
    const b = raw.booking && typeof raw.booking === 'object' ? raw.booking : {};
    const body = {
      kind: 'event', paymentMethod: 'wallet', eventId: requireUuid(b.eventId, 'Event'),
      quantity: parseInt(b.quantity ?? 1, 10), notes: cleanText(b.notes, 500),
    };
    for (const k of ['ticketId', 'eventDateId']) if (isUuid(b[k])) body[k] = b[k];
    if (b.couponCode) body.couponCode = cleanText(b.couponCode, 20);
    const { row } = await priceEvent(body); // still on sale?
    return { intent: { type: 'event', booking: body }, need: await afterCoupon(user, body, row) };
  }
  if (raw.type === 'service') {
    const id = requireUuid(raw.bookingId, 'Booking');
    const b = check(await db.from('app_bookings').select('kind, status, payment_status, total')
      .eq('id', id).eq('user_id', user.id).maybeSingle());
    if (!b) fail(404, 'Booking not found.');
    if (b.kind !== 'service' || b.status !== 'completed' || b.payment_status !== 'pending' || !(b.total > 0)) {
      fail(409, 'This booking is already paid or cannot be paid now.');
    }
    const open = check(await db.from('app_payments').select('*').eq('user_id', user.id).eq('status', 'processing'));
    if (open.some((p) => p.intent?.bookingId === id)) fail(409, 'Your payment for this service is already being checked.');
    return { intent: { type: 'service', bookingId: id }, need: Number(b.total) };
  }
  if (raw.type === 'shop') {
    // One order per shop in the cart, all paid with this one payment.
    const list = Array.isArray(raw.orders) ? raw.orders : [];
    if (!list.length || list.length > 10) fail(400, 'Your cart is empty.');
    const orders = [];
    let need = 0;
    for (const o of list) {
      const body = {
        kind: 'shop_order', paymentMethod: 'wallet', shopId: requireUuid(o?.shopId, 'Shop'),
        addressId: await ownAddress(user.id, o.addressId, true),
        items: (Array.isArray(o.items) ? o.items : []).slice(0, 51)
          .map((i) => ({ productId: i?.productId, quantity: parseInt(i?.quantity, 10) })),
        notes: cleanText(o.notes, 500),
      };
      if (o.couponCode) body.couponCode = cleanText(o.couponCode, 20);
      need += await afterCoupon(user, body, (await priceShopOrder(body)).row); // still sold, in stock?
      orders.push(body);
    }
    return { intent: { type: 'shop', orders }, need: money(need) };
  }
  return fail(400, 'Unknown payment purpose.');
}

const freshUser = async (id) => check(await db.from('app_users').select('*').eq('id', id).single());
const reason = (err) => (err instanceof HttpError && err.status !== 500 ? err.message : 'Something went wrong.');

/** Places the orders of a paid cart. A shop that fails does not stop the others. */
async function placeOrders(p) {
  const out = { bookingIds: [], failed: [] };
  for (const order of p.intent.orders) {
    try {
      out.bookingIds.push((await createBooking(await freshUser(p.user_id), order)).id);
    } catch (err) {
      out.failed.push({ shopId: order.shopId, error: reason(err) });
    }
  }
  if (!out.bookingIds.length) fail(409, out.failed[0].error);
  out.bookingId = out.bookingIds[0];
  if (out.failed.length) {
    out.error = `Some items were not ordered: ${out.failed[0].error}`;
    await notify(p.user_id, 'Some items were not ordered',
      `${out.failed[0].error} The rest of your money is safe in your Passwala Pay balance.`, 'wallet', { paymentId: p.id });
  }
  return out;
}

async function run(p) {
  if (p.intent.type === 'shop') return placeOrders(p);
  const user = await freshUser(p.user_id);
  if (p.intent.type === 'service') {
    await payBooking(user.id, p.intent.bookingId);
    return { bookingId: p.intent.bookingId };
  }
  // Paid again and booked in the meantime: do not buy the same ticket twice.
  const made = check(await db.from('app_bookings').select('id').eq('user_id', user.id)
    .eq('event_id', p.intent.booking.eventId).neq('status', 'cancelled').gt('created_at', p.created_at).limit(1));
  if (made.length) fail(409, 'You already booked this event.');
  return { bookingId: (await createBooking(user, p.intent.booking)).id };
}

/** Finishes one paid payment. Safe to call many times: only one call does the work. */
export async function fulfil(paymentId) {
  const { data: p, error } = await db.from('app_payments').update({ intent_status: 'running' })
    .eq('id', paymentId).eq('status', 'succeeded').eq('intent_status', 'pending').select('*').maybeSingle();
  if (missing(error)) return;
  check({ data: p, error });
  if (!p) return;
  let patch;
  try {
    patch = { intent_status: 'done', intent_result: await run(p) };
  } catch (err) {
    if (!(err instanceof HttpError) || err.status === 500) console.error('payment follow-up failed:', p.reference, err.cause?.message || err.message);
    const why = reason(err);
    patch = { intent_status: 'failed', intent_result: { error: why } };
    await notify(p.user_id, { event: 'Ticket not booked', shop: 'Order not placed' }[p.intent.type] || 'Service not paid',
      `${why} Your ₹${p.amount} is safe in your Passwala Pay balance.`, 'wallet', { paymentId: p.id });
  }
  check(await db.from('app_payments').update(patch).eq('id', p.id));
}

/** Payments approved in the admin panel are finished here. Never throws. */
export async function fulfilWaiting() {
  try {
    const { data, error } = await db.from('app_payments').select('id').eq('status', 'succeeded').eq('intent_status', 'pending').limit(50);
    if (missing(error)) return;
    for (const p of check({ data, error })) await fulfil(p.id);
    // The server stopped in the middle: never try twice, the money is in the wallet.
    await db.from('app_payments').update({ intent_status: 'failed', intent_result: { error: 'Please try again from your Passwala Pay balance.' } })
      .eq('intent_status', 'running').lt('updated_at', new Date(Date.now() - 5 * 60 * 1000).toISOString());
  } catch (err) {
    console.error('payment follow-up:', err.cause?.message || err.message);
  }
}

export function startFulfilTimer() {
  fulfilWaiting();
  setInterval(fulfilWaiting, 30 * 1000).unref();
}
