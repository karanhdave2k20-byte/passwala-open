// Rider accounts: a rider signs up in the vendor app as vendor_type "rider"
// (auth.js) and uses only these routes. Shops, products, orders, team, wallet
// and extra businesses are closed to riders (middleware/auth.js, accounts.js).
//
// Rides are booked by customers (passwala/backend routes/rides.js) into
// app_rides. A rider that is online sees the open requests for their vehicle,
// takes one, and moves it on: arrived → started (needs the customer's 4 digit
// code) → completed. Payment is directly between customer and rider.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { approvalOf } from '../lib/approval.js';
import { cleanText, requireUuid } from '../lib/validate.js';
import { bankDetails } from '../lib/ids.js';
import { sealAccount } from '../lib/bank-crypto.js';
import { publicVendor } from '../lib/vendors.js';
import { requireVendor } from '../middleware/auth.js';
import { upiSettings } from '../lib/upi-settings.js';

/** Where a rider pays Passwala, or null when no UPI ID is set. */
async function payTo() {
  const { upiId, name } = await upiSettings();
  return upiId ? { upiId, name } : null;
}

const router = express.Router();

const onlyRiders = (req, res, next) => {
  if (req.vendor.vendor_type !== 'rider') {
    return res.status(403).json({ success: false, error: 'This is only for rider accounts.' });
  }
  next();
};

router.use('/rider', requireVendor, onlyRiders);

const MY_ACTIVE = ['accepted', 'arrived', 'started'];
const MAX_REQUEST_AGE_MIN = 10;
const NEAR_KM = 25;

function straightKm(lat1, lng1, lat2, lng2) {
  const rad = (d) => (d * Math.PI) / 180;
  const a = Math.sin(rad(lat2 - lat1) / 2) ** 2
    + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lng2 - lng1) / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(a));
}

/** What the rider sees. The customer's number is shown only after the rider took the ride. */
function view(r, from) {
  const mine = Boolean(r.rider_id);
  return {
    id: r.id,
    reference: r.reference,
    status: r.status,
    vehicleType: r.vehicle_type,
    pickup: { address: r.pickup_address, lat: r.pickup_lat, lng: r.pickup_lng },
    drop: { address: r.drop_address, lat: r.drop_lat, lng: r.drop_lng },
    distanceKm: Number(r.distance_km),
    fare: Number(r.fare),
    fareNote: r.fare_note,
    pickupDistanceKm: from ? Math.round(straightKm(from.lat, from.lng, r.pickup_lat, r.pickup_lng) * 10) / 10 : null,
    passenger: mine ? { name: r.for_other ? r.passenger_name : null, phone: r.for_other ? r.passenger_phone : null, forOther: r.for_other } : null,
    createdAt: r.created_at,
    completedAt: r.completed_at,
  };
}

async function customerPhone(userId) {
  const u = check(await db.from('app_users').select('full_name, phone').eq('id', userId).maybeSingle());
  return u || {};
}

async function myActive(riderId) {
  const rows = check(await db.from('app_rides').select('*').eq('rider_id', riderId).in('status', MY_ACTIVE)
    .order('accepted_at', { ascending: false }).limit(1));
  return rows[0] || null;
}

/** The ride with the customer's name and number (the rider needs them to meet). */
async function withCustomer(r) {
  const out = view(r);
  const u = await customerPhone(r.user_id);
  if (!out.passenger) out.passenger = { name: null, phone: null, forOther: false };
  out.customer = { name: u.full_name || null, phone: u.phone || null };
  return out;
}

const istDayStart = () => {
  const ist = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
  ist.setUTCHours(0, 0, 0, 0);
  return new Date(ist.getTime() - 5.5 * 60 * 60 * 1000).toISOString();
};

const PLAN_COLS = 'id, name, description, price, duration_days, commission_percent, perks, sort_order';

/** The plan the rider has now (active, not expired) and any plan waiting for the admin. */
async function currentPlan(riderId) {
  const rows = check(await db.from('app_rider_subscriptions').select(`id, status, requested_at, activated_at, expires_at, plan:app_rider_plans(${PLAN_COLS})`)
    .eq('rider_id', riderId).in('status', ['requested', 'active']).order('requested_at', { ascending: false }).limit(10));
  const now = Date.now();
  const active = rows.find((r) => r.status === 'active' && r.expires_at && new Date(r.expires_at).getTime() > now);
  const waiting = rows.find((r) => r.status === 'requested');
  return { active: active || null, waiting: waiting || null };
}

const IST_MS = 5.5 * 60 * 60 * 1000;
/** "2026-12-20": the Indian calendar day of a moment. */
const istDay = (ts) => new Date(new Date(ts).getTime() + IST_MS).toISOString().slice(0, 10);

/** The last [n] Indian calendar days, today first. */
function lastDays(n) {
  const out = [];
  for (let i = 0; i < n; i += 1) out.push(istDay(Date.now() - i * 24 * 60 * 60 * 1000));
  return out;
}

const money2 = (n) => Math.round(Number(n) * 100) / 100;

/** The Passwala share (percent) that applies to this rider now: the plan they have, else the free plan. */
async function sharePercent(riderId) {
  const cur = await currentPlan(riderId);
  if (cur.active?.plan) return Number(cur.active.plan.commission_percent) || 0;
  const free = check(await db.from('app_rider_plans').select('commission_percent').eq('is_active', true).eq('price', 0)
    .order('sort_order').limit(1));
  return free[0] ? Number(free[0].commission_percent) || 0 : 0;
}

/**
 * What the rider owes Passwala: shares of finished rides minus payments the admin recorded.
 * Never throws: if the database was not updated yet the rider just sees zero.
 */
async function duesOf(riderId, sinceIso) {
  const zero = { owed: 0, today: 0, paid: 0, shares: 0, ready: false };
  try {
    const rides = await db.from('app_rides').select('commission_amount, completed_at').eq('rider_id', riderId).eq('status', 'completed').not('commission_amount', 'is', null);
    const pays = await db.from('app_rider_due_payments').select('amount').eq('rider_id', riderId);
    if (rides.error || pays.error) return zero;
    const shares = money2(rides.data.reduce((a, r) => a + Number(r.commission_amount), 0));
    const paid = money2(pays.data.reduce((a, r) => a + Number(r.amount), 0));
    const today = money2(rides.data.filter((r) => r.completed_at >= sinceIso).reduce((a, r) => a + Number(r.commission_amount), 0));
    return { owed: Math.max(0, money2(shares - paid)), today, paid, shares, ready: true };
  } catch {
    return zero;
  }
}

router.get('/rider/me', handle(async (req, res) => {
  const done = check(await db.from('app_rides').select('fare, completed_at, rating').eq('rider_id', req.vendor.id).eq('status', 'completed'));
  const dropped = check(await db.from('app_rides').select('cancelled_at').eq('rider_id', req.vendor.id).eq('status', 'cancelled')
    .gte('cancelled_at', new Date(Date.now() - 31 * 24 * 60 * 60 * 1000).toISOString()));
  const rated = done.filter((r) => r.rating);
  const since = istDayStart();
  const today = done.filter((r) => r.completed_at >= since);
  const sum = (rows) => Math.round(rows.reduce((a, r) => a + Number(r.fare), 0) * 100) / 100;

  // Day by day (Indian time): trips, money and rides the rider cancelled.
  const days = lastDays(31).map((date) => {
    const rows = done.filter((r) => r.completed_at && istDay(r.completed_at) === date);
    return {
      date,
      trips: rows.length,
      earnings: sum(rows),
      cancelled: dropped.filter((r) => r.cancelled_at && istDay(r.cancelled_at) === date).length,
    };
  });
  const total = (list) => ({
    trips: list.reduce((a, d) => a + d.trips, 0),
    earnings: Math.round(list.reduce((a, d) => a + d.earnings, 0) * 100) / 100,
    cancelled: list.reduce((a, d) => a + d.cancelled, 0),
  });

  res.json({
    success: true,
    vendor: publicVendor(req.vendor),
    stats: {
      todayTrips: today.length, todayEarnings: sum(today), totalTrips: done.length, totalEarnings: sum(done),
      todayCancelled: days[0].cancelled,
      week: total(days.slice(0, 7)),
      month: total(days),
      days: days.slice(0, 7),
      rating: rated.length ? Math.round((rated.reduce((a, r) => a + r.rating, 0) / rated.length) * 10) / 10 : null,
      ratingCount: rated.length,
    },
    plan: await currentPlan(req.vendor.id),
    dues: {
      ...(await duesOf(req.vendor.id, since)),
      // Where the rider pays Passwala's share (admin panel, Settings).
      payTo: await payTo(),
    },
    dispatchLive: true,
  });
}));

// Body { online: true|false }. Only an approved rider can go online.
router.post('/rider/online', handle(async (req, res) => {
  if (typeof req.body?.online !== 'boolean') fail(400, 'Say whether you are online.');
  if (req.body.online && approvalOf(req.vendor).state !== 'approved') {
    fail(403, 'You can go online after Passwala approves your rider account.');
  }
  if (!req.body.online && await myActive(req.vendor.id)) fail(409, 'Finish your current ride before going offline.');
  const data = check(await db.from('app_vendors').update({ rider_online: req.body.online })
    .eq('id', req.vendor.id).select('*').single());
  res.json({ success: true, vendor: publicVendor(data) });
}));

// Open requests for this rider's vehicle, nearest first. ?lat=&lng= is the rider's position.
router.get('/rider/requests', handle(async (req, res) => {
  if (!req.vendor.rider_online || await myActive(req.vendor.id)) return res.json({ success: true, requests: [] });
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  const from = Number.isFinite(lat) && Number.isFinite(lng) && lat && lng ? { lat, lng } : null;
  const cutoff = new Date(Date.now() - MAX_REQUEST_AGE_MIN * 60 * 1000).toISOString();
  const rows = check(await db.from('app_rides').select('*').eq('status', 'requested').is('rider_id', null)
    .eq('vehicle_type', req.vendor.vehicle_type).gt('created_at', cutoff).order('created_at', { ascending: false }).limit(50));
  let list = rows.map((r) => view(r, from));
  if (from) list = list.filter((r) => r.pickupDistanceKm <= NEAR_KM).sort((a, b) => a.pickupDistanceKm - b.pickupDistanceKm);
  res.json({ success: true, requests: list.slice(0, 20) });
}));

router.post('/rider/rides/:id/accept', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Ride');
  if (!req.vendor.rider_online) fail(403, 'Go online to take rides.');
  if (approvalOf(req.vendor).state !== 'approved') fail(403, 'Your rider account is not approved yet.');
  if (await myActive(req.vendor.id)) fail(409, 'Finish your current ride first.');
  // One update decides who gets it: only a ride still open and without a rider.
  const data = check(await db.from('app_rides').update({
    rider_id: req.vendor.id, status: 'accepted', accepted_at: new Date().toISOString(),
  }).eq('id', id).eq('status', 'requested').is('rider_id', null).eq('vehicle_type', req.vendor.vehicle_type).select('*').maybeSingle());
  if (!data) fail(409, 'This ride was taken by someone else or cancelled.');
  await db.from('app_notifications').insert({
    user_id: data.user_id, title: 'Your rider is on the way',
    body: `${req.vendor.full_name} (${(req.vendor.vehicle_number || '').toUpperCase()}) accepted ride ${data.reference}.`, category: 'ride', data: { rideId: data.id },
  });
  res.json({ success: true, ride: await withCustomer(data) });
}));

router.get('/rider/active', handle(async (req, res) => {
  const r = await myActive(req.vendor.id);
  res.json({ success: true, ride: r ? await withCustomer(r) : null });
}));

const NEXT = { arrived: 'accepted', started: 'arrived', completed: 'started' };

// Body { status: "arrived" | "started" | "completed", otp }. "started" needs the customer's 4 digit code.
router.post('/rider/rides/:id/status', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Ride');
  const next = String(req.body?.status || '');
  if (!NEXT[next]) fail(400, 'Status must be arrived, started or completed.');
  const r = check(await db.from('app_rides').select('*').eq('id', id).eq('rider_id', req.vendor.id).maybeSingle());
  if (!r) fail(404, 'Ride not found.');
  if (r.status !== NEXT[next]) fail(409, `This ride is "${r.status}", so it cannot be marked ${next}.`);
  if (next === 'started' && String(req.body?.otp ?? '').trim() !== r.start_otp) fail(400, 'The code is wrong. Ask the customer for the 4 digit code.');
  const now = new Date().toISOString();
  const patch = { status: next, [`${next}_at`]: now };
  const data = check(await db.from('app_rides').update(patch).eq('id', id).eq('status', NEXT[next]).select('*').maybeSingle());
  if (!data) fail(409, 'This ride just changed. Please refresh.');
  if (next === 'completed') {
    // Passwala's share of this ride. Kept separate so a database that was not
    // updated yet can never stop a ride from finishing.
    try {
      const percent = await sharePercent(req.vendor.id);
      const share = await db.from('app_rides').update({ commission_percent: percent, commission_amount: money2((Number(data.fare) * percent) / 100) }).eq('id', id);
      if (share.error) console.warn('ride share not saved:', share.error.message);
    } catch (e) {
      console.warn('ride share not saved:', e.message);
    }
    await db.from('app_notifications').insert({
      user_id: data.user_id, title: 'Ride completed', body: `Ride ${data.reference} is done. Fare ₹${data.fare}. Please pay your rider.`, category: 'ride', data: { rideId: data.id },
    });
  }
  res.json({ success: true, ride: await withCustomer(data) });
}));

// The rider gives the ride back: it goes to the other riders again.
router.post('/rider/rides/:id/cancel', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Ride');
  const data = check(await db.from('app_rides').update({ status: 'requested', rider_id: null, accepted_at: null, arrived_at: null, cancel_reason: cleanText(req.body?.reason, 120) })
    .eq('id', id).eq('rider_id', req.vendor.id).in('status', ['accepted', 'arrived']).select('*').maybeSingle());
  if (!data) fail(409, 'You can only leave a ride before the trip starts.');
  res.json({ success: true });
}));

router.get('/rider/trips', handle(async (req, res) => {
  const rows = check(await db.from('app_rides').select('*').eq('rider_id', req.vendor.id).in('status', ['completed', 'cancelled'])
    .order('created_at', { ascending: false }).limit(50));
  res.json({ success: true, trips: rows.map((r) => view(r)), dispatchLive: true });
}));

// ---------------------------------------------------------------- plans and bank
router.get('/rider/plans', handle(async (req, res) => {
  const plans = check(await db.from('app_rider_plans').select(PLAN_COLS).eq('is_active', true).order('sort_order').order('price'));
  res.json({
    success: true, plans, current: await currentPlan(req.vendor.id),
    payTo: await payTo(),
  });
}));

// Body { planId, utr? }. The rider pays Passwala by UPI outside the app; the admin activates the plan.
router.post('/rider/plan', handle(async (req, res) => {
  const planId = requireUuid(req.body?.planId, 'Plan');
  const plan = check(await db.from('app_rider_plans').select(PLAN_COLS).eq('id', planId).eq('is_active', true).maybeSingle());
  if (!plan) fail(404, 'This plan is not available.');
  const cur = await currentPlan(req.vendor.id);
  if (cur.waiting) fail(409, 'Your last plan request is still waiting for Passwala. Please wait for it.');
  const utr = cleanText(req.body?.utr, 30);
  if (utr && !/^[A-Za-z0-9]{6,30}$/.test(utr)) fail(400, 'The payment reference can have only letters and digits.');
  const row = check(await db.from('app_rider_subscriptions').insert({ rider_id: req.vendor.id, plan_id: planId, utr }).select('id').single());
  res.status(201).json({ success: true, id: row.id, current: await currentPlan(req.vendor.id) });
}));

// Change the bank details. The full account number is needed again; it is never sent back.
router.patch('/rider/bank', handle(async (req, res) => {
  const bank = bankDetails(req.body);
  const data = check(await db.from('app_vendors').update({
    bank_holder: bank.holder, bank_name: bank.bankName, bank_account_enc: sealAccount(bank.account),
    bank_account_last4: bank.account.slice(-4), bank_ifsc: bank.ifsc, bank_upi: bank.upi,
  }).eq('id', req.vendor.id).select('*').single());
  res.json({ success: true, vendor: publicVendor(data) });
}));

export default router;

