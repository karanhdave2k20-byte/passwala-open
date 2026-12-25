// Delete data for good: customers, businesses, shops, products, services and
// events. Only the owner can do it, it needs { "confirm": true }, and it is
// refused while money or live orders would be left hanging. Everything that
// belonged to the item goes too, so the customer and vendor apps stop showing it.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { requireUuid } from '../lib/validate.js';
import { requireOwner } from '../middleware/auth.js';
import { audit } from '../services/audit.js';

const router = express.Router();

const LIVE_BOOKING = ['pending', 'confirmed', 'in_progress'];
const LIVE_RIDE = ['requested', 'accepted', 'arrived', 'started'];
const rupees = (n) => `₹${Number(n || 0).toLocaleString('en-IN')}`;

function confirmed(req) {
  if (req.body?.confirm !== true) fail(400, 'Please confirm that you want to delete this for good.');
}

/** Orders / bookings of these items that are still open. */
async function liveBookings(column, ids) {
  if (!ids.length) return 0;
  const rows = check(await db.from('app_bookings').select('id').in(column, ids).in('status', LIVE_BOOKING).limit(1000));
  return rows.length;
}

/** Finished or cancelled orders / bookings of these items (history). */
async function pastBookings(column, ids) {
  if (!ids.length) return [];
  return check(await db.from('app_bookings').select('id').in(column, ids).not('status', 'in', `(${LIVE_BOOKING.join(',')})`).limit(5000)).map((x) => x.id);
}

/**
 * The database does not let a past order lose its shop, service or event. So
 * past orders / bookings of what is deleted must go with it, and the admin is
 * asked first (a second confirmation that sends force: true).
 */
function needsForce(req, res, what, count) {
  if (req.body?.force === true || count === 0) return false;
  res.status(409).json({
    success: false, needsForce: true, count,
    error: `${what} has ${count} past order${count === 1 ? '' : 's'} or booking${count === 1 ? '' : 's'}. Deleting it also deletes them from the customers' history.`,
  });
  return true;
}

async function dropBookings(ids) {
  for (let i = 0; i < ids.length; i += 500) check(await db.from('app_bookings').delete().in('id', ids.slice(i, i + 500)));
}

/** Saves and reviews that point at an item that is going away. */
async function forget(type, ids) {
  if (!ids.length) return;
  check(await db.from('app_saved_items').delete().eq('item_type', type).in('item_id', ids));
  check(await db.from('app_reviews').delete().eq('target_type', type).in('target_id', ids));
}

/** Deletes shops (with their products), services or events by id. */
async function dropListings(kind, ids) {
  if (!ids.length) return 0;
  if (kind === 'shop') {
    const products = check(await db.from('app_products').select('id').in('shop_id', ids));
    await forget('product', products.map((p) => p.id));
  }
  await forget(kind, ids);
  const table = { shop: 'app_shops', service: 'app_services', event: 'app_events' }[kind];
  check(await db.from(table).delete().in('id', ids));
  return ids.length;
}

const LISTING = {
  shops: { kind: 'shop', table: 'app_shops', column: 'shop_id', label: 'Shop', name: 'name' },
  services: { kind: 'service', table: 'app_services', column: 'service_id', label: 'Service', name: 'name' },
  events: { kind: 'event', table: 'app_events', column: 'event_id', label: 'Event', name: 'title' },
};

for (const [path, k] of Object.entries(LISTING)) {
  router.delete(`/${path}/:id`, requireOwner, handle(async (req, res) => {
    confirmed(req);
    const id = requireUuid(req.params.id, k.label);
    const row = check(await db.from(k.table).select(`id, ${k.name}`).eq('id', id).maybeSingle());
    if (!row) fail(404, `${k.label} not found.`);
    const live = await liveBookings(k.column, [id]);
    if (live) fail(409, `This ${k.label.toLowerCase()} has ${live} open order${live === 1 ? '' : 's'} or booking${live === 1 ? '' : 's'}. Finish or cancel them first, or hide it instead.`);
    const past = await pastBookings(k.column, [id]);
    if (needsForce(req, res, `This ${k.label.toLowerCase()}`, past.length)) return;
    await dropBookings(past);
    await dropListings(k.kind, [id]);
    await audit(req, `delete_${k.kind}`, k.kind, id, { name: row[k.name], bookingsDeleted: past.length });
    res.json({ success: true, bookingsDeleted: past.length });
  }));
}

router.delete('/products/:id', requireOwner, handle(async (req, res) => {
  confirmed(req);
  const id = requireUuid(req.params.id, 'Product');
  const row = check(await db.from('app_products').select('id, name').eq('id', id).maybeSingle());
  if (!row) fail(404, 'Product not found.');
  await forget('product', [id]);
  check(await db.from('app_products').delete().eq('id', id));
  await audit(req, 'delete_product', 'product', id, { name: row.name });
  res.json({ success: true });
}));

// ------------------------------------------------------------------ a customer
router.delete('/users/:id', requireOwner, handle(async (req, res) => {
  confirmed(req);
  const id = requireUuid(req.params.id, 'Customer');
  const user = check(await db.from('app_users').select('id, full_name, phone, wallet_balance').eq('id', id).maybeSingle());
  if (!user) fail(404, 'Customer not found.');
  if (Number(user.wallet_balance) > 0) fail(409, `This customer still has ${rupees(user.wallet_balance)} in the wallet. Return it first.`);
  const live = await liveBookings('user_id', [id]);
  if (live) fail(409, `This customer has ${live} open order${live === 1 ? '' : 's'} or booking${live === 1 ? '' : 's'}. Finish or cancel them first.`);
  const rides = check(await db.from('app_rides').select('id').eq('user_id', id).in('status', LIVE_RIDE).limit(1));
  if (rides.length) fail(409, 'This customer has a ride on now.');
  // Sessions, addresses, bookings, wallet history, rides and notifications go with the account.
  check(await db.from('app_users').delete().eq('id', id));
  await audit(req, 'delete_user', 'user', id, { name: user.full_name, phone: user.phone });
  res.json({ success: true });
}));

// ------------------------------------------------------------------ a business
router.delete('/vendors/:id', requireOwner, handle(async (req, res) => {
  confirmed(req);
  const id = requireUuid(req.params.id, 'Business');
  const vendor = check(await db.from('app_vendors').select('id, business_name, full_name, phone, vendor_type, wallet_balance').eq('id', id).maybeSingle());
  if (!vendor) fail(404, 'Business not found.');
  // The business and any extra businesses opened under it.
  const kids = check(await db.from('app_vendors').select('id, wallet_balance').eq('owner_id', id));
  const ids = [id, ...kids.map((x) => x.id)];
  const owed = Number(vendor.wallet_balance || 0) + kids.reduce((a, x) => a + Number(x.wallet_balance || 0), 0);
  if (owed > 0) fail(409, `This business still has ${rupees(owed)} to be paid out. Pay or reject its withdrawals first.`);
  const payouts = check(await db.from('app_vendor_payouts').select('id').in('vendor_id', ids).eq('status', 'requested').limit(1));
  if (payouts.length) fail(409, 'This business has a withdrawal waiting. Pay or reject it first.');
  const rides = check(await db.from('app_rides').select('id').in('rider_id', ids).in('status', LIVE_RIDE).limit(1));
  if (rides.length) fail(409, 'This rider has a ride on now.');

  const shops = check(await db.from('app_shops').select('id').in('vendor_id', ids)).map((x) => x.id);
  const services = check(await db.from('app_services').select('id').in('vendor_id', ids)).map((x) => x.id);
  const events = check(await db.from('app_events').select('id').in('vendor_id', ids)).map((x) => x.id);
  const live = (await liveBookings('shop_id', shops)) + (await liveBookings('service_id', services)) + (await liveBookings('event_id', events));
  if (live) fail(409, `This business has ${live} open order${live === 1 ? '' : 's'} or booking${live === 1 ? '' : 's'}. Finish or cancel them first.`);

  const past = [
    ...(await pastBookings('shop_id', shops)),
    ...(await pastBookings('service_id', services)),
    ...(await pastBookings('event_id', events)),
  ];
  if (needsForce(req, res, 'This business', past.length)) return;
  await dropBookings(past);

  // The listings are NOT removed by the database when a business goes (they
  // would stay in the customer app), so they are removed here.
  await dropListings('shop', shops);
  await dropListings('service', services);
  await dropListings('event', events);
  check(await db.from('app_vendors').delete().eq('id', id));
  await audit(req, 'delete_vendor', 'vendor', id, {
    business: vendor.business_name, type: vendor.vendor_type, shops: shops.length, services: services.length, events: events.length, bookingsDeleted: past.length,
  });
  res.json({ success: true, removed: { shops: shops.length, services: services.length, events: events.length, bookings: past.length } });
}));

export default router;
