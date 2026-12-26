// Ride booking. The customer asks for a rider (for themselves or for someone
// else); riders in the vendor app see the request and take it (vendor/backend
// routes/rider.js). Fares come from the prices the admin panel saved.
//
//   GET  /rides/quote        prices for the three vehicles
//   POST /rides              book
//   GET  /rides/active       the ride in progress (or null)
//   GET  /rides              history
//   GET  /rides/:id          one ride (poll this while waiting)
//   POST /rides/:id/cancel
//   GET  /places/search?q=   place search;  GET /places/reverse?lat&lng
import crypto from 'crypto';
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { cleanPhone, cleanText, newReference, requireUuid } from '../lib/validate.js';
import { VEHICLES, activeRule, fareFor, getPricing, roadKm } from '../lib/ride-pricing.js';
import { searchPlaces, reversePlace } from '../services/places.js';
import { requireUser } from '../middleware/auth.js';
import { placesLimiter } from '../middleware/rateLimits.js';

const router = express.Router();
router.use(['/rides', '/places'], requireUser);
router.use('/places', placesLimiter);

const ACTIVE = ['requested', 'accepted', 'arrived', 'started'];
const WAIT_MINUTES = 10; // a request nobody takes is closed after this

const point = (raw, name) => {
  const lat = Number(raw?.lat);
  const lng = Number(raw?.lng);
  if (!(lat >= 6 && lat <= 38) || !(lng >= 68 && lng <= 98)) fail(400, `${name}: choose a place in India.`);
  const address = cleanText(raw?.address, 200);
  if (!address) fail(400, `${name}: the address is missing.`);
  return { lat, lng, address };
};

async function riderCard(id) {
  if (!id) return null;
  const v = check(await db.from('app_vendors').select('id, full_name, phone, vehicle_type, vehicle_number, photo_url, bank_upi').eq('id', id).maybeSingle());
  if (!v) return null;
  return { name: v.full_name, phone: v.phone, vehicleType: v.vehicle_type, vehicleNumber: v.vehicle_number, photoUrl: v.photo_url || null, upiId: v.bank_upi || null };
}

async function view(r) {
  const showOtp = r.status === 'accepted' || r.status === 'arrived';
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
    forOther: r.for_other,
    passenger: r.for_other ? { name: r.passenger_name, phone: r.passenger_phone } : null,
    otp: showOtp ? r.start_otp : null,
    rider: await riderCard(r.rider_id),
    rating: r.rating ?? null,
    cancelledBy: r.cancelled_by,
    cancelReason: r.cancel_reason,
    createdAt: r.created_at,
    acceptedAt: r.accepted_at,
    completedAt: r.completed_at,
    paymentNote: 'Pay the rider directly (cash or UPI).',
  };
}

/** Closes a request nobody took in time. */
async function expireIfStale(r) {
  if (r.status !== 'requested') return r;
  if (Date.now() - new Date(r.created_at).getTime() < WAIT_MINUTES * 60 * 1000) return r;
  const { data } = await db.from('app_rides').update({
    status: 'cancelled', cancelled_by: 'system', cancel_reason: 'No rider was available. Please try again.', cancelled_at: new Date().toISOString(),
  }).eq('id', r.id).eq('status', 'requested').select('*').maybeSingle();
  return data || r;
}

router.get('/rides/quote', handle(async (req, res) => {
  const pricing = await getPricing();
  if (!pricing.enabled) fail(503, 'Ride booking is paused right now. Please try again later.');
  const a = point({ lat: req.query.pickupLat, lng: req.query.pickupLng, address: 'x' }, 'Pickup');
  const b = point({ lat: req.query.dropLat, lng: req.query.dropLng, address: 'x' }, 'Drop');
  const km = roadKm(pricing, a, b);
  if (km > pricing.maxKm) fail(400, `Rides can be up to ${pricing.maxKm} km.`);
  if (km < 0.1) fail(400, 'Pickup and drop are the same place.');
  const rule = activeRule(pricing);
  res.json({
    success: true,
    distanceKm: km,
    surge: rule ? { label: rule.label, multiplier: rule.multiplier } : null,
    quotes: VEHICLES.map((v) => ({ vehicleType: v, ...fareFor(pricing, v, km) })),
  });
}));

router.post('/rides', handle(async (req, res) => {
  const pricing = await getPricing();
  if (!pricing.enabled) fail(503, 'Ride booking is paused right now. Please try again later.');
  const b = req.body || {};
  const vehicle = String(b.vehicleType || '');
  if (!VEHICLES.includes(vehicle)) fail(400, 'Choose a bike, auto or car.');
  const pickup = point(b.pickup, 'Pickup');
  const drop = point(b.drop, 'Drop');
  const km = roadKm(pricing, pickup, drop);
  if (km > pricing.maxKm) fail(400, `Rides can be up to ${pricing.maxKm} km.`);
  if (km < 0.1) fail(400, 'Pickup and drop are the same place.');

  let passenger = { name: null, phone: null };
  const forOther = b.forOther === true;
  if (forOther) {
    const name = cleanText(b.passenger?.name, 60);
    const phone = cleanPhone(b.passenger?.phone);
    if (!name || name.length < 2) fail(400, 'Enter the name of the person who will ride.');
    if (!phone) fail(400, 'Enter a valid 10 digit mobile number for the person who will ride.');
    passenger = { name, phone };
  }

  const open = check(await db.from('app_rides').select('id, status, created_at').eq('user_id', req.user.id).in('status', ACTIVE));
  for (const r of open) {
    const fresh = await expireIfStale(r);
    if (ACTIVE.includes(fresh.status)) fail(409, 'You already have a ride in progress. Finish or cancel it first.');
  }

  const { fare, note } = fareFor(pricing, vehicle, km);
  const row = check(await db.from('app_rides').insert({
    reference: newReference('RD'),
    user_id: req.user.id,
    vehicle_type: vehicle,
    pickup_address: pickup.address, pickup_lat: pickup.lat, pickup_lng: pickup.lng,
    drop_address: drop.address, drop_lat: drop.lat, drop_lng: drop.lng,
    distance_km: km, fare, fare_note: note,
    for_other: forOther, passenger_name: passenger.name, passenger_phone: passenger.phone,
    start_otp: String(crypto.randomInt(1000, 10000)),
  }).select('*').single());
  res.status(201).json({ success: true, ride: await view(row) });
}));

router.get('/rides/active', handle(async (req, res) => {
  const rows = check(await db.from('app_rides').select('*').eq('user_id', req.user.id).in('status', ACTIVE)
    .order('created_at', { ascending: false }).limit(1));
  const r = rows[0] ? await expireIfStale(rows[0]) : null;
  res.json({ success: true, ride: r && ACTIVE.includes(r.status) ? await view(r) : null });
}));

router.get('/rides', handle(async (req, res) => {
  const rows = check(await db.from('app_rides').select('*').eq('user_id', req.user.id).order('created_at', { ascending: false }).limit(30));
  res.json({ success: true, rides: await Promise.all(rows.map(view)) });
}));

router.get('/rides/:id', handle(async (req, res, next) => {
  if (['quote', 'active'].includes(req.params.id)) return next();
  const id = requireUuid(req.params.id, 'Ride');
  let r = check(await db.from('app_rides').select('*').eq('id', id).eq('user_id', req.user.id).maybeSingle());
  if (!r) fail(404, 'Ride not found.');
  r = await expireIfStale(r);
  res.json({ success: true, ride: await view(r) });
}));

// The customer rates the rider after the trip (once, 1 to 5 stars).
router.post('/rides/:id/rate', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Ride');
  const rating = Number(req.body?.rating);
  if (!Number.isInteger(rating) || rating < 1 || rating > 5) fail(400, 'Choose 1 to 5 stars.');
  const data = check(await db.from('app_rides').update({
    rating, rating_comment: cleanText(req.body?.comment, 300), rated_at: new Date().toISOString(),
  }).eq('id', id).eq('user_id', req.user.id).eq('status', 'completed').is('rating', null).select('*').maybeSingle());
  if (!data) fail(409, 'You can rate a finished ride once.');
  res.json({ success: true, ride: await view(data) });
}));

router.post('/rides/:id/cancel', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Ride');
  const r = check(await db.from('app_rides').select('*').eq('id', id).eq('user_id', req.user.id).maybeSingle());
  if (!r) fail(404, 'Ride not found.');
  if (!['requested', 'accepted', 'arrived'].includes(r.status)) fail(409, r.status === 'started' ? 'The trip has started. Please talk to your rider.' : 'This ride is already closed.');
  const data = check(await db.from('app_rides').update({
    status: 'cancelled', cancelled_by: 'customer', cancel_reason: cleanText(req.body?.reason, 120) || 'Cancelled by customer', cancelled_at: new Date().toISOString(),
  }).eq('id', id).in('status', ['requested', 'accepted', 'arrived']).select('*').maybeSingle());
  if (!data) fail(409, 'This ride just changed. Please refresh.');
  res.json({ success: true, ride: await view(data) });
}));

// ---------------------------------------------------------------- places
router.get('/places/search', handle(async (req, res) => {
  const q = String(req.query.q ?? '').trim().replace(/\s+/g, ' ').slice(0, 100);
  if (q.length < 2) fail(400, 'Type at least 2 letters.');
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  const near = Number.isFinite(lat) && Number.isFinite(lng) && lat && lng ? { lat, lng } : null;
  try {
    res.json({ success: true, places: await searchPlaces(q, near) });
  } catch (e) {
    console.warn('place search failed:', e.message);
    fail(502, 'Place search is not available right now. Tap the map to choose a place.');
  }
}));

router.get('/places/reverse', handle(async (req, res) => {
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  if (!(lat >= 6 && lat <= 38) || !(lng >= 68 && lng <= 98)) fail(400, 'Choose a place in India.');
  try {
    res.json({ success: true, place: await reversePlace(lat, lng) });
  } catch {
    res.json({ success: true, place: { name: 'Pinned location', address: 'Pinned location', lat, lng } });
  }
}));

export default router;
