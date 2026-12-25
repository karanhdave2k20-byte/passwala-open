// Rides: the owner sets the ride prices here (per vehicle, plus evening and
// night rules). Customers and riders always get the prices saved here.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { listed, pageOf, searchFilter } from '../lib/query.js';
import { DEFAULT_PRICING, getPricing, normalizePricing } from '../lib/ride-pricing.js';
import { cleanText, requireUuid } from '../lib/validate.js';
import { requireOwner } from '../middleware/auth.js';
import { audit } from '../services/audit.js';
import { bankEncryptionOn, openAccount } from '../lib/bank-crypto.js';

const router = express.Router();

router.get('/rides/pricing', handle(async (req, res) => {
  const saved = check(await db.from('app_ride_settings').select('updated_at').eq('key', 'pricing').maybeSingle());
  res.json({ success: true, pricing: await getPricing(), defaults: DEFAULT_PRICING, saved: Boolean(saved), updatedAt: saved?.updated_at || null });
}));

router.put('/rides/pricing', requireOwner, handle(async (req, res) => {
  const pricing = normalizePricing(req.body?.pricing);
  check(await db.from('app_ride_settings').upsert({ key: 'pricing', value: pricing, updated_at: new Date().toISOString() }, { onConflict: 'key' }));
  await audit(req, 'ride_pricing_saved', 'ride_pricing', 'pricing', { vehicles: pricing.vehicles, enabled: pricing.enabled });
  res.json({ success: true, pricing });
}));

const RIDE = 'id, reference, status, vehicle_type, pickup_address, drop_address, distance_km, fare, fare_note, for_other, passenger_name, '
  + 'passenger_phone, rider_id, created_at, completed_at, cancelled_by, cancel_reason, user:app_users(id, full_name, phone)';

router.get('/rides', handle(async (req, res) => {
  const p = pageOf(req);
  let q = db.from('app_rides').select(RIDE, { count: 'exact' }).order('created_at', { ascending: false });
  const s = String(req.query.status || '');
  if (['requested', 'accepted', 'arrived', 'started', 'completed', 'cancelled'].includes(s)) q = q.eq('status', s);
  const f = searchFilter(req.query.q, ['reference', 'pickup_address', 'drop_address']);
  if (f) q = q.or(f);
  const out = await listed(q, p);
  const ids = [...new Set(out.rows.map((r) => r.rider_id).filter(Boolean))];
  const riders = new Map();
  if (ids.length) {
    for (const v of check(await db.from('app_vendors').select('id, full_name, phone, vehicle_type, vehicle_number').in('id', ids))) riders.set(v.id, v);
  }
  res.json({ success: true, rides: out.rows.map((r) => ({ ...r, rider: riders.get(r.rider_id) || null })), total: out.total, page: out.page, limit: out.limit });
}));

// Closes a stuck ride.
router.post('/rides/:id/cancel', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Ride');
  const data = check(await db.from('app_rides').update({
    status: 'cancelled', cancelled_by: 'admin', cancel_reason: cleanText(req.body?.reason, 120) || 'Closed by Passwala', cancelled_at: new Date().toISOString(),
  }).eq('id', id).in('status', ['requested', 'accepted', 'arrived', 'started']).select('id, reference').maybeSingle());
  if (!data) fail(409, 'This ride is already closed.');
  await audit(req, 'ride_cancelled', 'ride', id, { reference: data.reference });
  res.json({ success: true });
}));

// ---------------------------------------------------------------- rider plans
const PLAN_ALL = 'id, name, description, price, duration_days, commission_percent, perks, sort_order, is_active, created_at';

function planBody(b, { partial = false } = {}) {
  const out = {};
  const need = (k) => !partial || b[k] !== undefined;
  if (need('name')) {
    const name = String(b.name ?? '').trim().replace(/\s+/g, ' ');
    if (name.length < 2 || name.length > 40) fail(400, 'Plan name must be 2 to 40 characters.');
    out.name = name;
  }
  if (b.description !== undefined) out.description = cleanText(b.description, 160);
  const num = (k, label, min, max, int = false) => {
    if (!need(k)) return;
    const n = Number(b[k]);
    if (!Number.isFinite(n) || n < min || n > max || (int && !Number.isInteger(n))) fail(400, `${label} must be between ${min} and ${max}.`);
    return Math.round(n * 100) / 100;
  };
  const price = num('price', 'Price', 0, 100000); if (price !== undefined) out.price = price;
  const days = num('durationDays', 'Days', 1, 365, true); if (days !== undefined) out.duration_days = days;
  const pct = num('commissionPercent', 'Passwala share (%)', 0, 100); if (pct !== undefined) out.commission_percent = pct;
  if (b.sortOrder !== undefined) { const order = num('sortOrder', 'Order', 0, 99, true); if (order !== undefined) out.sort_order = order; }
  if (b.perks !== undefined) {
    if (!Array.isArray(b.perks) || b.perks.length > 6) fail(400, 'At most 6 points for a plan.');
    out.perks = b.perks.map((p) => String(p ?? '').trim().slice(0, 40)).filter(Boolean);
  }
  if (b.isActive !== undefined) out.is_active = b.isActive === true;
  return out;
}

router.get('/rider-plans', handle(async (req, res) => {
  const plans = check(await db.from('app_rider_plans').select(PLAN_ALL).order('sort_order').order('price'));
  res.json({ success: true, plans });
}));

router.post('/rider-plans', requireOwner, handle(async (req, res) => {
  const count = check(await db.from('app_rider_plans').select('id').eq('is_active', true)).length;
  const body = planBody(req.body || {});
  if (body.is_active !== false && count >= 8) fail(400, 'At most 8 plans can be on at the same time.');
  const { data, error } = await db.from('app_rider_plans').insert(body).select(PLAN_ALL).single();
  if (error?.code === '23505') fail(409, 'A plan with this name already exists.');
  check({ data, error });
  await audit(req, 'rider_plan_created', 'rider_plan', data.id, { name: data.name, price: data.price });
  res.status(201).json({ success: true, plan: data });
}));

router.patch('/rider-plans/:id', requireOwner, handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Plan');
  const patch = planBody(req.body || {}, { partial: true });
  if (!Object.keys(patch).length) fail(400, 'Nothing to change.');
  const { data, error } = await db.from('app_rider_plans').update({ ...patch, updated_at: new Date().toISOString() }).eq('id', id).select(PLAN_ALL).maybeSingle();
  if (error?.code === '23505') fail(409, 'A plan with this name already exists.');
  check({ data, error });
  if (!data) fail(404, 'Plan not found.');
  await audit(req, 'rider_plan_changed', 'rider_plan', id, patch);
  res.json({ success: true, plan: data });
}));

router.delete('/rider-plans/:id', requireOwner, handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Plan');
  const used = check(await db.from('app_rider_subscriptions').select('id').eq('plan_id', id).limit(1));
  if (used.length) fail(409, 'Riders have used this plan. Turn it off instead of deleting it.');
  check(await db.from('app_rider_plans').delete().eq('id', id));
  await audit(req, 'rider_plan_deleted', 'rider_plan', id, {});
  res.json({ success: true });
}));

const SUB = 'id, status, utr, note, requested_at, activated_at, expires_at, '
  + 'rider:app_vendors(id, full_name, phone, vehicle_type, vehicle_number), plan:app_rider_plans(id, name, price, duration_days)';

router.get('/rider-plans/requests', handle(async (req, res) => {
  const p = pageOf(req);
  let q = db.from('app_rider_subscriptions').select(SUB, { count: 'exact' }).order('requested_at', { ascending: false });
  const s = String(req.query.status || '');
  if (['requested', 'active', 'expired', 'rejected'].includes(s)) q = q.eq('status', s);
  const out = await listed(q, p);
  res.json({ success: true, requests: out.rows, total: out.total, page: out.page, limit: out.limit });
}));

// The rider paid Passwala outside the app: start the plan.
router.post('/rider-plans/requests/:id/activate', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Request');
  const sub = check(await db.from('app_rider_subscriptions').select('id, rider_id, status, plan:app_rider_plans(duration_days, name)').eq('id', id).maybeSingle());
  if (!sub) fail(404, 'Request not found.');
  if (sub.status !== 'requested') fail(409, 'This request is already answered.');
  const now = new Date();
  const expires = new Date(now.getTime() + sub.plan.duration_days * 24 * 3600 * 1000);
  // A new plan replaces the one running now.
  check(await db.from('app_rider_subscriptions').update({ status: 'expired' }).eq('rider_id', sub.rider_id).eq('status', 'active'));
  const data = check(await db.from('app_rider_subscriptions').update({
    status: 'active', activated_at: now.toISOString(), expires_at: expires.toISOString(), note: cleanText(req.body?.note, 120),
  }).eq('id', id).eq('status', 'requested').select('id').maybeSingle());
  if (!data) fail(409, 'This request is already answered.');
  await audit(req, 'rider_plan_activated', 'rider_subscription', id, { plan: sub.plan.name });
  res.json({ success: true });
}));

router.post('/rider-plans/requests/:id/reject', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Request');
  const data = check(await db.from('app_rider_subscriptions').update({ status: 'rejected', note: cleanText(req.body?.note, 120) })
    .eq('id', id).eq('status', 'requested').select('id').maybeSingle());
  if (!data) fail(409, 'This request is already answered.');
  await audit(req, 'rider_plan_rejected', 'rider_subscription', id, {});
  res.json({ success: true });
}));

// ---------------------------------------------------------------- what riders owe Passwala
// Passwala's share of every finished ride is saved on the ride. The rider pays
// it at the end of the day; the admin records each payment here.
const money2 = (n) => Math.round(Number(n) * 100) / 100;

async function dueRows() {
  const rides = check(await db.from('app_rides').select('rider_id, commission_amount, completed_at').eq('status', 'completed').not('commission_amount', 'is', null));
  const pays = check(await db.from('app_rider_due_payments').select('rider_id, amount, created_at'));
  const by = new Map();
  const row = (id) => {
    if (!by.has(id)) by.set(id, { riderId: id, shares: 0, paid: 0, trips: 0, lastPaidAt: null });
    return by.get(id);
  };
  for (const r of rides) { const x = row(r.rider_id); x.shares += Number(r.commission_amount); x.trips += 1; }
  for (const p of pays) { const x = row(p.rider_id); x.paid += Number(p.amount); if (!x.lastPaidAt || p.created_at > x.lastPaidAt) x.lastPaidAt = p.created_at; }
  return [...by.values()].map((x) => ({ ...x, shares: money2(x.shares), paid: money2(x.paid), owed: Math.max(0, money2(x.shares - x.paid)) }));
}

router.get('/rider-dues', handle(async (req, res) => {
  const rows = (await dueRows()).filter((x) => x.owed > 0 || x.paid > 0);
  const ids = rows.map((x) => x.riderId);
  const names = new Map();
  if (ids.length) {
    const vs = check(await db.from('app_vendors').select('id, full_name, phone, vehicle_type, vehicle_number').in('id', ids));
    vs.forEach((v) => names.set(v.id, v));
  }
  const out = rows.map((x) => ({ ...x, rider: names.get(x.riderId) || null })).sort((a, b) => b.owed - a.owed);
  res.json({ success: true, dues: out, totalOwed: money2(out.reduce((a, x) => a + x.owed, 0)) });
}));

// Body { amount, note? }. The rider paid Passwala (UPI, cash...) and the admin saw it.
router.post('/rider-dues/:id/payments', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Rider');
  const amount = money2(req.body?.amount);
  if (!(amount > 0) || amount > 1000000) fail(400, 'Enter the amount the rider paid.');
  const owed = (await dueRows()).find((x) => x.riderId === id)?.owed || 0;
  if (amount > owed) fail(409, `This rider owes only ₹${owed}.`);
  const data = check(await db.from('app_rider_due_payments').insert({ rider_id: id, amount, note: cleanText(req.body?.note, 120), recorded_by: req.admin?.id || null }).select('id').single());
  await audit(req, 'rider_due_paid', 'rider', id, { amount });
  res.status(201).json({ success: true, id: data.id, owed: money2(owed - amount) });
}));

// A rider's bank details, to send the money. Owner only, and every look is logged.
router.get('/riders/:id/bank', requireOwner, handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Rider');
  const v = check(await db.from('app_vendors').select('id, full_name, vendor_type, bank_holder, bank_name, bank_account_enc, bank_account_last4, bank_ifsc, bank_upi').eq('id', id).maybeSingle());
  if (!v || v.vendor_type !== 'rider') fail(404, 'Rider not found.');
  await audit(req, 'rider_bank_viewed', 'rider', id, {});
  const account = openAccount(v.bank_account_enc);
  res.json({
    success: true,
    encrypted: bankEncryptionOn(),
    bank: v.bank_account_last4 ? {
      holder: v.bank_holder, bankName: v.bank_name, ifsc: v.bank_ifsc, upiId: v.bank_upi,
      accountNumber: account, accountLast4: v.bank_account_last4, readable: account !== null,
    } : null,
  });
}));

export default router;
