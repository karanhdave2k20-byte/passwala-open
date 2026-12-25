// The vendor's own shops, products, services and events. They live in the
// same tables the customer app reads (app_shops, app_products, app_services,
// app_events), so an active listing shows up in the customer app at once.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { cleanText, requireUuid } from '../lib/validate.js';
import { notify } from '../services/notify.js';
import {
  bool, categoryId, clock, coordinate, dateTime, ifSent, imageUrl, int, phone, price, sent, tags, text,
} from '../lib/fields.js';
import { requireApproved } from '../middleware/auth.js';

const MAX_SHOPS = 10;
const MAX_PRODUCTS_PER_SHOP = 1000;
const MAX_SERVICES = 50;
const MAX_EVENTS = 100;

const router = express.Router();
router.use(['/categories', '/shops', '/products', '/services', '/events'], requireApproved);

router.get('/categories', handle(async (req, res) => {
  let query = db.from('app_categories').select('id, kind, name, icon').eq('is_active', true)
    .order('kind').order('sort_order');
  if (['shop', 'service', 'event'].includes(req.query.kind)) query = query.eq('kind', req.query.kind);
  res.json({ success: true, categories: check(await query) });
}));

async function countOwned(table, vendorId) {
  const { count, error } = await db.from(table).select('id', { count: 'exact', head: true })
    .eq('vendor_id', vendorId).eq('is_active', true);
  check({ data: null, error });
  return count || 0;
}

async function owned(table, id, vendorId, label) {
  requireUuid(id, label);
  const row = check(await db.from(table).select('*').eq('id', id).eq('vendor_id', vendorId).maybeSingle());
  if (!row) fail(404, `${label} not found.`);
  return row;
}

// ===================================================================== shops
const SHOP_SELECT = '*, category:app_categories(id, name, icon)';

async function readShop(b, isNew, vendor) {
  const row = sent({
    name: ifSent(b, 'name', (v) => text(v, 'Shop name', { min: 2, max: 80, required: true })),
    description: ifSent(b, 'description', (v) => text(v, 'Description', { max: 1000 })),
    category_id: ifSent(b, 'categoryId', (v) => v), // checked below (async)
    phone: ifSent(b, 'phone', (v) => phone(v, 'Shop phone')),
    address: ifSent(b, 'address', (v) => text(v, 'Address', { min: 5, max: 300, required: true })),
    city: ifSent(b, 'city', (v) => text(v, 'City', { min: 2, max: 60, required: true })),
    latitude: ifSent(b, 'latitude', (v) => coordinate(v, 'Latitude', 90)),
    longitude: ifSent(b, 'longitude', (v) => coordinate(v, 'Longitude', 180)),
    image_url: ifSent(b, 'imageUrl', (v) => imageUrl(v, 'Shop photo')),
    opens_at: ifSent(b, 'opensAt', (v) => clock(v, 'Opening time')),
    closes_at: ifSent(b, 'closesAt', (v) => clock(v, 'Closing time')),
    delivery_fee: ifSent(b, 'deliveryFee', (v) => price(v, 'Delivery fee', { max: 1000 }) ?? 0),
    is_active: bool(b.isActive, 'isActive'),
  });
  if (row.category_id !== undefined) row.category_id = await categoryId(row.category_id, 'shop', { required: isNew });
  if (isNew) {
    if (row.category_id === undefined) row.category_id = await categoryId(undefined, 'shop', { required: true });
    for (const [k, label] of [['name', 'Shop name'], ['address', 'Address'], ['city', 'City']]) {
      if (!row[k]) fail(400, `${label} is required.`);
    }
    row.phone ??= vendor.phone;
  }
  // The map pin needs both numbers (or both cleared).
  if (Object.hasOwn(b, 'latitude') !== Object.hasOwn(b, 'longitude') || (row.latitude == null) !== (row.longitude == null)) {
    fail(400, 'Send both latitude and longitude for the map pin.');
  }
  return row;
}

router.get('/shops', handle(async (req, res) => {
  const rows = check(await db.from('app_shops').select(SHOP_SELECT).eq('vendor_id', req.vendor.id)
    .order('created_at', { ascending: false }));
  res.json({ success: true, shops: rows });
}));

router.post('/shops', handle(async (req, res) => {
  if (await countOwned('app_shops', req.vendor.id) >= MAX_SHOPS) fail(400, `You can have up to ${MAX_SHOPS} shops.`);
  const row = await readShop(req.body || {}, true, req.vendor);
  const shop = check(await db.from('app_shops').insert({ ...row, vendor_id: req.vendor.id, is_active: row.is_active ?? true })
    .select(SHOP_SELECT).single());
  res.status(201).json({ success: true, shop });
}));

router.get('/shops/:id', handle(async (req, res) => {
  await owned('app_shops', req.params.id, req.vendor.id, 'Shop');
  const shop = check(await db.from('app_shops').select(SHOP_SELECT).eq('id', req.params.id).single());
  const products = check(await db.from('app_products').select('*').eq('shop_id', shop.id).order('name'));
  res.json({ success: true, shop, products });
}));

router.patch('/shops/:id', handle(async (req, res) => {
  await owned('app_shops', req.params.id, req.vendor.id, 'Shop');
  const patch = await readShop(req.body || {}, false, req.vendor);
  if (!Object.keys(patch).length) fail(400, 'Nothing to update.');
  const shop = check(await db.from('app_shops').update(patch).eq('id', req.params.id).select(SHOP_SELECT).single());
  res.json({ success: true, shop });
}));

// Closing a shop hides it from customers; old orders stay readable.
router.delete('/shops/:id', handle(async (req, res) => {
  await owned('app_shops', req.params.id, req.vendor.id, 'Shop');
  check(await db.from('app_shops').update({ is_active: false }).eq('id', req.params.id));
  res.json({ success: true });
}));

// ================================================================== products
function readProduct(b, isNew) {
  const row = sent({
    name: ifSent(b, 'name', (v) => text(v, 'Product name', { min: 2, max: 100, required: true })),
    description: ifSent(b, 'description', (v) => text(v, 'Description', { max: 1000 })),
    unit: ifSent(b, 'unit', (v) => text(v, 'Unit', { max: 30 })),
    price: ifSent(b, 'price', (v) => price(v, 'Price', { required: true })),
    mrp: ifSent(b, 'mrp', (v) => price(v, 'MRP')),
    image_url: ifSent(b, 'imageUrl', (v) => imageUrl(v, 'Product photo')),
    in_stock: bool(b.inStock, 'inStock'),
    // Stock count (empty = not counted), reorder level, category and brand
    stock_qty: ifSent(b, 'stockQty', (v) => int(v, 'Stock', { min: 0, max: 1_000_000 })),
    reorder_level: ifSent(b, 'reorderLevel', (v) => int(v, 'Reorder level', { min: 0, max: 1_000_000 })),
    category: ifSent(b, 'category', (v) => text(v, 'Product category', { max: 60 })),
    brand: ifSent(b, 'brand', (v) => text(v, 'Brand', { max: 60 })),
  });
  // A counted product with no stock left is out of stock.
  if (row.stock_qty === 0) row.in_stock = false;
  if (isNew) {
    if (!row.name) fail(400, 'Product name is required.');
    if (row.price == null) fail(400, 'Price is required.');
  }
  return row;
}

function checkMrp(priceValue, mrpValue) {
  if (mrpValue != null && priceValue != null && Number(mrpValue) < Number(priceValue)) {
    fail(400, 'MRP cannot be less than the selling price.');
  }
}

router.get('/shops/:id/products', handle(async (req, res) => {
  const shop = await owned('app_shops', req.params.id, req.vendor.id, 'Shop');
  const products = check(await db.from('app_products').select('*').eq('shop_id', shop.id).order('name'));
  res.json({ success: true, products });
}));

router.post('/shops/:id/products', handle(async (req, res) => {
  const shop = await owned('app_shops', req.params.id, req.vendor.id, 'Shop');
  const row = readProduct(req.body || {}, true);
  checkMrp(row.price, row.mrp);
  const { count, error } = await db.from('app_products').select('id', { count: 'exact', head: true }).eq('shop_id', shop.id);
  check({ data: null, error });
  if ((count || 0) >= MAX_PRODUCTS_PER_SHOP) fail(400, `A shop can have up to ${MAX_PRODUCTS_PER_SHOP} products.`);
  const product = check(await db.from('app_products').insert({ ...row, shop_id: shop.id, in_stock: row.in_stock ?? true })
    .select('*').single());
  res.status(201).json({ success: true, product });
}));

async function ownProduct(id, vendorId) {
  requireUuid(id, 'Product');
  const row = check(await db.from('app_products').select('*, shop:app_shops!inner(id, vendor_id)')
    .eq('id', id).eq('shop.vendor_id', vendorId).maybeSingle());
  if (!row) fail(404, 'Product not found.');
  return row;
}

router.patch('/products/:id', handle(async (req, res) => {
  const current = await ownProduct(req.params.id, req.vendor.id);
  const patch = readProduct(req.body || {}, false);
  if (!Object.keys(patch).length) fail(400, 'Nothing to update.');
  checkMrp(patch.price ?? current.price, Object.hasOwn(patch, 'mrp') ? patch.mrp : current.mrp);
  const product = check(await db.from('app_products').update(patch).eq('id', current.id).select('*').single());
  res.json({ success: true, product });
}));

// Old orders keep the product's name and price (copied into the order).
router.delete('/products/:id', handle(async (req, res) => {
  const current = await ownProduct(req.params.id, req.vendor.id);
  check(await db.from('app_products').delete().eq('id', current.id));
  res.json({ success: true });
}));

// ================================================================== services
const CATEGORY = 'category:app_categories(id, name, icon)';

function oneOf(v, label, allowed) {
  if (!allowed.includes(v)) fail(400, `${label} must be one of: ${allowed.join(', ')}.`);
  return v;
}

const WEEK = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
/** {"mon": ["09:00", "18:00"], ...} — a missing day is closed; null clears. */
function workingHours(v) {
  if (v === null) return null;
  if (typeof v !== 'object' || Array.isArray(v)) fail(400, 'Working hours must be a list of days.');
  const out = {};
  for (const [day, span] of Object.entries(v)) {
    if (!WEEK.includes(day)) fail(400, `Unknown day "${day}".`);
    if (span === null) continue;
    if (!Array.isArray(span) || span.length !== 2) fail(400, `Give an opening and closing time for ${day}.`);
    const [open, close] = span.map((t) => clock(t, `Time on ${day}`)?.slice(0, 5));
    if (!open || !close || open >= close) fail(400, `On ${day} the closing time must be after the opening time.`);
    out[day] = [open, close];
  }
  return Object.keys(out).length ? out : null;
}

async function readService(b, isNew, vendor) {
  const row = sent({
    name: ifSent(b, 'name', (v) => text(v, 'Service name', { min: 2, max: 100, required: true })),
    description: ifSent(b, 'description', (v) => text(v, 'Description', { max: 1000 })),
    category_id: ifSent(b, 'categoryId', (v) => v),
    base_price: ifSent(b, 'basePrice', (v) => price(v, 'Price', { required: true })),
    duration_min: ifSent(b, 'durationMin', (v) => int(v, 'Duration (minutes)', { min: 5, max: 24 * 60 })),
    city: ifSent(b, 'city', (v) => text(v, 'City', { min: 2, max: 60, required: true })),
    image_url: ifSent(b, 'imageUrl', (v) => imageUrl(v, 'Service photo')),
    is_active: bool(b.isActive, 'isActive'),
    // Where, when and how it is priced (shown to customers)
    address: ifSent(b, 'address', (v) => text(v, 'Address', { min: 5, max: 300 })),
    latitude: ifSent(b, 'latitude', (v) => coordinate(v, 'Latitude', 90)),
    longitude: ifSent(b, 'longitude', (v) => coordinate(v, 'Longitude', 180)),
    working_hours: ifSent(b, 'workingHours', workingHours),
    pricing_type: ifSent(b, 'pricingType', (v) => oneOf(v, 'Pricing type', ['fixed', 'starting_from', 'hourly', 'quote'])),
    price_max: ifSent(b, 'priceMax', (v) => price(v, 'Highest price')),
    service_location: ifSent(b, 'serviceLocation', (v) => oneOf(v, 'Where the service happens', ['customer', 'provider', 'both'])),
    inclusions: ifSent(b, 'inclusions', (v) => text(v, 'Included', { max: 1000 })),
    exclusions: ifSent(b, 'exclusions', (v) => text(v, 'Not included', { max: 1000 })),
  });
  if (Object.hasOwn(b, 'latitude') !== Object.hasOwn(b, 'longitude')) fail(400, 'Send both latitude and longitude for the map pin.');
  if (row.price_max != null && row.base_price != null && row.price_max < row.base_price) {
    fail(400, 'The highest price cannot be below the starting price.');
  }
  if (row.category_id !== undefined) row.category_id = await categoryId(row.category_id, 'service', { required: isNew });
  if (isNew) {
    if (row.category_id === undefined) row.category_id = await categoryId(undefined, 'service', { required: true });
    if (!row.name) fail(400, 'Service name is required.');
    if (row.base_price == null) fail(400, 'Price is required.');
    if (!row.city) fail(400, 'City is required.');
    row.provider_name = vendor.business_name;
    row.provider_phone = vendor.phone;
  }
  return row;
}

router.get('/services', handle(async (req, res) => {
  const rows = check(await db.from('app_services').select(`*, ${CATEGORY}`).eq('vendor_id', req.vendor.id)
    .order('created_at', { ascending: false }));
  res.json({ success: true, services: rows });
}));

router.post('/services', handle(async (req, res) => {
  if (await countOwned('app_services', req.vendor.id) >= MAX_SERVICES) fail(400, `You can have up to ${MAX_SERVICES} services.`);
  const row = await readService(req.body || {}, true, req.vendor);
  const service = check(await db.from('app_services').insert({ ...row, vendor_id: req.vendor.id, is_active: row.is_active ?? true })
    .select(`*, ${CATEGORY}`).single());
  res.status(201).json({ success: true, service });
}));

router.patch('/services/:id', handle(async (req, res) => {
  const current = await owned('app_services', req.params.id, req.vendor.id, 'Service');
  const patch = await readService(req.body || {}, false, req.vendor);
  if (!Object.keys(patch).length) fail(400, 'Nothing to update.');
  const low = Number(patch.base_price ?? current.base_price);
  const high = Object.hasOwn(patch, 'price_max') ? patch.price_max : current.price_max;
  if (high != null && Number(high) < low) fail(400, 'The highest price cannot be below the starting price.');
  const service = check(await db.from('app_services').update(patch).eq('id', req.params.id).select(`*, ${CATEGORY}`).single());
  res.json({ success: true, service });
}));

router.delete('/services/:id', handle(async (req, res) => {
  await owned('app_services', req.params.id, req.vendor.id, 'Service');
  check(await db.from('app_services').update({ is_active: false }).eq('id', req.params.id));
  res.json({ success: true });
}));

// ==================================================================== events
async function readEvent(b, isNew, vendor, current) {
  const row = sent({
    title: ifSent(b, 'title', (v) => text(v, 'Event name', { min: 3, max: 120, required: true })),
    description: ifSent(b, 'description', (v) => text(v, 'Description', { max: 2000 })),
    category_id: ifSent(b, 'categoryId', (v) => v),
    cover_image_url: ifSent(b, 'coverImageUrl', (v) => imageUrl(v, 'Event photo')),
    venue: ifSent(b, 'venue', (v) => text(v, 'Venue', { min: 3, max: 200, required: true })),
    city: ifSent(b, 'city', (v) => text(v, 'City', { min: 2, max: 60, required: true })),
    starts_at: ifSent(b, 'startsAt', (v) => dateTime(v, 'Start time', { required: true })),
    ends_at: ifSent(b, 'endsAt', (v) => dateTime(v, 'End time')),
    price: ifSent(b, 'price', (v) => price(v, 'Ticket price') ?? 0),
    tags: ifSent(b, 'tags', tags),
    event_type: ifSent(b, 'eventType', eventType),
    organizer_name: ifSent(b, 'organizerName', (v) => text(v, 'Organizer name', { min: 2, max: 120 })),
    organizer_contact: ifSent(b, 'organizerContact', (v) => text(v, 'Organizer contact', { min: 5, max: 120 })),
    // Booking window and event information (Phase 3 columns)
    booking_opens_at: ifSent(b, 'bookingOpensAt', (v) => dateTime(v, 'Booking opens')),
    booking_closes_at: ifSent(b, 'bookingClosesAt', (v) => dateTime(v, 'Booking closes')),
    terms: ifSent(b, 'terms', (v) => text(v, 'Terms', { max: 4000 })),
    cancellation_policy: ifSent(b, 'cancellationPolicy', (v) => text(v, 'Cancellation policy', { max: 2000 })),
    instructions: ifSent(b, 'instructions', (v) => text(v, 'Instructions', { max: 2000 })),
    age_guidance: ifSent(b, 'ageGuidance', (v) => text(v, 'Age guidance', { max: 120 })),
    venue_address: ifSent(b, 'venueAddress', (v) => text(v, 'Venue address', { max: 300 })),
    latitude: ifSent(b, 'latitude', (v) => coordinate(v, 'Latitude', 90)),
    longitude: ifSent(b, 'longitude', (v) => coordinate(v, 'Longitude', 180)),
    // Tours
    start_location: ifSent(b, 'startLocation', (v) => text(v, 'Starting point', { min: 2, max: 200 })),
    destination: ifSent(b, 'destination', (v) => text(v, 'Destination', { min: 2, max: 200 })),
    returns_at: ifSent(b, 'returnsAt', (v) => dateTime(v, 'Return time')),
    itinerary: ifSent(b, 'itinerary', (v) => text(v, 'Itinerary', { max: 4000 })),
    inclusions: ifSent(b, 'inclusions', (v) => text(v, 'Included', { max: 1000 })),
    exclusions: ifSent(b, 'exclusions', (v) => text(v, 'Not included', { max: 1000 })),
    // draft | published. Cancelling has its own route (it cancels tickets too).
    status: ifSent(b, 'status', eventStatus),
  });
  // Old apps send isActive: true = published, false = draft.
  const isActive = bool(b.isActive, 'isActive');
  if (row.status === undefined && isActive !== undefined) row.status = isActive ? 'published' : 'draft';
  if (isNew) row.status ??= 'published';
  if (row.status !== undefined) row.is_active = row.status === 'published';

  if (Object.hasOwn(b, 'latitude') !== Object.hasOwn(b, 'longitude') || (row.latitude == null) !== (row.longitude == null)) {
    fail(400, 'Send both latitude and longitude for the map pin.');
  }
  const pick = (k) => (Object.hasOwn(row, k) ? row[k] : current?.[k]);
  const opens = pick('booking_opens_at');
  const closes = pick('booking_closes_at');
  if (opens && closes && new Date(opens) >= new Date(closes)) fail(400, 'Booking must open before it closes.');
  if (row.booking_closes_at && new Date(row.booking_closes_at) <= new Date()) fail(400, 'Booking close time must be in the future.');
  const returns = pick('returns_at');
  const startsAt = pick('starts_at');
  if (returns && startsAt && new Date(returns) <= new Date(startsAt)) fail(400, 'Return must be after the departure.');
  if (row.category_id !== undefined) row.category_id = await categoryId(row.category_id, 'event', { required: isNew });
  if (isNew) {
    if (row.category_id === undefined) row.category_id = await categoryId(undefined, 'event', { required: true });
    for (const [k, label] of [['title', 'Event name'], ['venue', 'Venue'], ['city', 'City'], ['starts_at', 'Start time']]) {
      if (!row[k]) fail(400, `${label} is required.`);
    }
    // Defaults to the business; the organiser may give another name/contact.
    row.organizer_name ??= vendor.business_name;
    row.organizer_contact ??= vendor.phone;
  }
  const starts = row.starts_at ?? current?.starts_at;
  const ends = Object.hasOwn(row, 'ends_at') ? row.ends_at : current?.ends_at;
  if (row.starts_at && new Date(row.starts_at).getTime() < Date.now() + 60 * 60 * 1000) {
    fail(400, 'Event must start at least 1 hour from now.');
  }
  if (row.starts_at && new Date(row.starts_at).getTime() > Date.now() + 365 * 24 * 60 * 60 * 1000) {
    fail(400, 'Event can be at most 1 year ahead.');
  }
  if (ends && starts && new Date(ends) <= new Date(starts)) fail(400, 'End time must be after the start time.');
  return row;
}

const seatsField = (b) => (Object.hasOwn(b, 'totalSeats')
  ? (b.totalSeats === null || b.totalSeats === '' ? null : int(b.totalSeats, 'Total seats', { min: 1, max: 100_000 }))
  : undefined);

const EVENT_TYPES = ['single', 'multi_day', 'tour'];
function eventStatus(v) {
  if (!['draft', 'published'].includes(v)) fail(400, 'Status must be draft or published.');
  return v;
}

const PUBLISH_NEEDS = [
  ['description', 'description'], ['cover_image_url', 'photo'], ['instructions', 'instructions'],
  ['age_guidance', 'age guidance'], ['terms', 'terms'], ['cancellation_policy', 'cancellation policy'],
];
const TOUR_NEEDS = [['destination', 'destination'], ['itinerary', 'itinerary'], ['inclusions', 'what is included'], ['exclusions', 'what is not included']];

/** An event goes live only with all its details (and its dates). */
async function checkPublishable(event) {
  const missing = [...PUBLISH_NEEDS, ...(event.event_type === 'tour' ? TOUR_NEEDS : [])]
    .filter(([k]) => !String(event[k] ?? '').trim()).map(([, label]) => label);
  if (missing.length) fail(400, `Add these details before publishing: ${missing.join(', ')}.`);
  if (!['multi_day', 'tour'].includes(event.event_type)) return;
  const { count, error } = await db.from('app_event_dates').select('id', { count: 'exact', head: true }).eq('event_id', event.id);
  check({ data: null, error });
  if (!count) fail(409, event.event_type === 'tour' ? 'Add the departures before publishing.' : 'Add the dates before publishing.');
}

/** Cancels the event and every open ticket booking for it; wallet payments are
 *  refunded and each customer is told. Returns how many bookings were cancelled. */
async function cancelEvent(event, vendor, reason) {
  check(await db.from('app_events').update({
    status: 'cancelled', is_active: false, cancelled_at: new Date().toISOString(),
  }).eq('id', event.id));
  const cancelled = check(await db.from('app_bookings')
    .update({ status: 'cancelled', cancelled_at: new Date().toISOString() })
    .eq('event_id', event.id).in('status', ['pending', 'confirmed']).select('id, reference, user_id'));
  for (const b of cancelled) {
    const refund = await db.rpc('app_refund_booking', {
      p_booking_id: b.id, p_description: `Refund for ${b.reference} (event cancelled)`,
    });
    if (refund.error) console.error('event-cancel refund failed for', b.reference, refund.error.message);
    await notify(b.user_id, 'Event cancelled',
      `${vendor.business_name} cancelled "${event.title}". Your ticket ${b.reference} is cancelled and any`
        + ` Passwala Pay payment is refunded.${reason ? ` Reason: ${reason}` : ''}`,
      'events', { bookingId: b.id });
  }
  return cancelled.length;
}
function eventType(v) {
  if (!EVENT_TYPES.includes(v)) fail(400, 'Event type must be single, multi_day or tour.');
  return v;
}

// Up to 10 ticket types per date (or for the whole event).
const MAX_TICKETS = 120;
const MAX_DATES = 60;

router.get('/events', handle(async (req, res) => {
  const rows = check(await db.from('app_events').select(`*, ${CATEGORY}`).eq('vendor_id', req.vendor.id)
    .order('starts_at', { ascending: false }));
  const ids = rows.map((r) => r.id);
  const tickets = ids.length ? check(await db.from('app_event_tickets').select('*').in('event_id', ids).eq('is_active', true).order('sort_order')) : [];
  const dates = ids.length ? check(await db.from('app_event_dates').select('*').in('event_id', ids).order('starts_at')) : [];
  res.json({
    success: true,
    events: rows.map((e) => ({
      ...e,
      tickets: tickets.filter((t) => t.event_id === e.id),
      dates: dates.filter((d) => d.event_id === e.id),
    })),
  });
}));

// Replaces the ticket types of an event. Each one has its own price and seats.
// Rows with an id are updated; rows left out are switched off (not deleted), so
// old bookings keep their ticket name. Seats already sold stay sold.
router.put('/events/:id/tickets', handle(async (req, res) => {
  const event = await owned('app_events', req.params.id, req.vendor.id, 'Event');
  const list = req.body?.tickets;
  if (!Array.isArray(list) || list.length < 1 || list.length > MAX_TICKETS) {
    fail(400, `Add between 1 and ${MAX_TICKETS} ticket types.`);
  }
  const existing = check(await db.from('app_event_tickets').select('*').eq('event_id', event.id));
  const byId = new Map(existing.map((t) => [t.id, t]));
  const dateIds = new Set(check(await db.from('app_event_dates').select('id').eq('event_id', event.id)).map((d) => d.id));
  const seen = new Set();
  const rows = list.map((raw, i) => {
    const name = text(raw?.name, 'Ticket name', { min: 1, max: 60, required: true });
    // Seats per date: a ticket may belong to one date of the event, or be a
    // pass valid for all dates. The same name may repeat on different dates.
    const validFor = raw.validFor === undefined ? 'date' : oneOf(raw.validFor, 'Valid for', ['date', 'all']);
    const eventDateId = raw.eventDateId == null ? null : requireUuid(raw.eventDateId, 'Date');
    if (eventDateId && !dateIds.has(eventDateId)) fail(400, 'That date does not belong to this event.');
    if (eventDateId && validFor === 'all') fail(400, `${name}: a pass for all dates cannot belong to one date.`);
    const key = `${name.toLowerCase()}|${eventDateId || ''}`;
    if (seen.has(key)) fail(400, `Two ticket types are named "${name}"${eventDateId ? ' on the same date' : ''}.`);
    seen.add(key);
    const id = raw.id == null ? null : requireUuid(raw.id, 'Ticket');
    if (id && !byId.has(id)) fail(400, 'Ticket type not found for this event.');
    const totalSeats = raw.totalSeats === null || raw.totalSeats === '' || raw.totalSeats === undefined
      ? null : int(raw.totalSeats, `Seats for ${name}`, { min: 0, max: 100_000 });
    return {
      id, name,
      price: price(raw.price, `Price for ${name}`, { required: true }),
      total_seats: totalSeats,
      sort_order: i,
      event_date_id: eventDateId,
      valid_for: validFor,
    };
  });

  for (const row of rows) {
    const old = row.id ? byId.get(row.id) : null;
    let available = row.total_seats;
    // Seats sold so far = old total - old available (0 when nothing was tracked).
    const sold = old && old.total_seats !== null && old.available_seats !== null ? old.total_seats - old.available_seats : 0;
    if (row.total_seats !== null) {
      if (sold > row.total_seats) fail(409, `${row.name}: more tickets are already sold than ${row.total_seats} seats.`);
      available = row.total_seats - sold;
    }
    // A ticket type with sales keeps its date (moving it would move sold seats).
    if (old && sold > 0 && (old.event_date_id || null) !== row.event_date_id) {
      fail(409, `${row.name}: tickets are already sold, so its date cannot change.`);
    }
    const data = {
      name: row.name, price: row.price, total_seats: row.total_seats, available_seats: available, sort_order: row.sort_order,
      is_active: true, event_date_id: row.event_date_id, valid_for: row.valid_for,
    };
    if (old) check(await db.from('app_event_tickets').update(data).eq('id', old.id));
    else check(await db.from('app_event_tickets').insert({ ...data, event_id: event.id }));
  }
  const keptIds = new Set(rows.map((r) => r.id).filter(Boolean));
  for (const t of existing) {
    if (!keptIds.has(t.id)) check(await db.from('app_event_tickets').update({ is_active: false }).eq('id', t.id));
  }

  // The event's "from" price is the cheapest ticket.
  const cheapest = Math.min(...rows.map((r) => r.price));
  check(await db.from('app_events').update({ price: cheapest }).eq('id', event.id));

  const saved = check(await db.from('app_event_tickets').select('*').eq('event_id', event.id).order('sort_order'));
  res.json({ success: true, tickets: saved });
}));

// Replaces the dates of a multi-day or tour event. Dates with bookings cannot
// be removed, so old bookings keep their date.
router.put('/events/:id/dates', handle(async (req, res) => {
  const event = await owned('app_events', req.params.id, req.vendor.id, 'Event');
  const list = req.body?.dates;
  if (!Array.isArray(list) || list.length > MAX_DATES) {
    fail(400, `Add up to ${MAX_DATES} dates.`);
  }
  const existing = check(await db.from('app_event_dates').select('*').eq('event_id', event.id));
  const byId = new Map(existing.map((d) => [d.id, d]));
  const rows = list.map((raw, i) => {
    const startsAt = dateTime(raw?.startsAt, 'Date and time', { required: true });
    const endsAt = dateTime(raw.endsAt, 'End time');
    if (endsAt && new Date(endsAt) <= new Date(startsAt)) fail(400, 'End time must be after the start time.');
    if (new Date(startsAt).getTime() < Date.now() + 60 * 60 * 1000) fail(400, 'Each date must be at least 1 hour from now.');
    const id = raw.id == null ? null : requireUuid(raw.id, 'Date');
    if (id && !byId.has(id)) fail(400, 'Date not found for this event.');
    return {
      id,
      starts_at: startsAt,
      ends_at: endsAt,
      venue: text(raw.venue, 'Venue', { min: 2, max: 200 }),
      city: text(raw.city, 'City', { min: 2, max: 60 }),
      sort_order: i,
    };
  });
  rows.sort((a, b) => new Date(a.starts_at) - new Date(b.starts_at));

  const keptIds = new Set(rows.map((r) => r.id).filter(Boolean));
  for (const d of existing) {
    if (keptIds.has(d.id)) continue;
    const { count, error } = await db.from('app_bookings').select('id', { count: 'exact', head: true }).eq('event_date_id', d.id);
    check({ data: null, error });
    if (count) fail(409, 'A date that already has bookings cannot be removed.');
    check(await db.from('app_event_dates').delete().eq('id', d.id));
  }
  for (const row of rows) {
    const { id, ...data } = row;
    if (id) check(await db.from('app_event_dates').update(data).eq('id', id));
    else check(await db.from('app_event_dates').insert({ ...data, event_id: event.id }));
  }

  // The event's own start/end show the first and last date in lists.
  if (rows.length) {
    const last = rows[rows.length - 1];
    check(await db.from('app_events').update({
      starts_at: rows[0].starts_at,
      ends_at: last.ends_at ?? last.starts_at,
      venue: rows[0].venue ?? event.venue,
      city: rows[0].city ?? event.city,
    }).eq('id', event.id));
  }

  const saved = check(await db.from('app_event_dates').select('*').eq('event_id', event.id).order('starts_at'));
  res.json({ success: true, dates: saved });
}));

router.post('/events', handle(async (req, res) => {
  if (await countOwned('app_events', req.vendor.id) >= MAX_EVENTS) fail(400, `You can have up to ${MAX_EVENTS} events.`);
  const b = req.body || {};
  const row = await readEvent(b, true, req.vendor);
  const seats = seatsField(b) ?? null; // null = no seat limit
  // A multi-day event or tour starts as a draft until its dates are added.
  if (row.status === 'published' && ['multi_day', 'tour'].includes(row.event_type)) {
    fail(409, 'Save it as a draft, add its dates, then publish.');
  }
  const event = check(await db.from('app_events').insert({
    ...row, vendor_id: req.vendor.id, total_seats: seats, available_seats: seats,
  }).select(`*, ${CATEGORY}`).single());
  res.status(201).json({ success: true, event });
}));

router.patch('/events/:id', handle(async (req, res) => {
  const current = await owned('app_events', req.params.id, req.vendor.id, 'Event');
  const b = req.body || {};
  const patch = await readEvent(b, false, req.vendor, current);
  const seats = seatsField(b);
  if (!Object.keys(patch).length && seats === undefined) fail(400, 'Nothing to update.');
  if (current.status === 'cancelled' && patch.status) fail(409, 'A cancelled event cannot be published again.');
  if (patch.status === 'published' && current.status !== 'published') {
    await checkPublishable({ ...current, ...patch });
  }
  if (seats !== undefined) {
    const { data: status, error } = await db.rpc('app_vendor_set_event_seats', { p_event_id: current.id, p_total: seats });
    check({ error });
    if (status === 'SOLD_MORE') fail(409, 'More tickets are already sold than this seat count.');
  }
  if (Object.keys(patch).length) check(await db.from('app_events').update(patch).eq('id', current.id));
  const event = check(await db.from('app_events').select(`*, ${CATEGORY}`).eq('id', current.id).single());
  res.json({ success: true, event });
}));

// Cancel an event: hidden from customers, every open ticket is cancelled and
// any Passwala Pay payment refunded. Removing an event does the same, so no
// customer is left holding a ticket for an event that no longer exists.
router.post('/events/:id/cancel', handle(async (req, res) => {
  const event = await owned('app_events', req.params.id, req.vendor.id, 'Event');
  if (event.status === 'cancelled') fail(409, 'This event is already cancelled.');
  const cancelledBookings = await cancelEvent(event, req.vendor, cleanText(req.body?.reason, 200));
  const saved = check(await db.from('app_events').select(`*, ${CATEGORY}`).eq('id', event.id).single());
  res.json({ success: true, event: saved, cancelledBookings });
}));

router.delete('/events/:id', handle(async (req, res) => {
  const event = await owned('app_events', req.params.id, req.vendor.id, 'Event');
  const cancelledBookings = event.status === 'cancelled' ? 0 : await cancelEvent(event, req.vendor, null);
  res.json({ success: true, cancelledBookings });
}));

export default router;
