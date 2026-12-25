// Customers (app_users) and businesses (app_vendors).
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { boolParam, listed, pageOf, searchFilter } from '../lib/query.js';
import { requireUuid } from '../lib/validate.js';
import { requireOwner } from '../middleware/auth.js';
import { audit } from '../services/audit.js';
import { tellApproved } from '../services/alerts.js';
import { AUTO_APPROVE_MINUTES, approvalOf, missingSteps } from '../lib/approval.js';

const router = express.Router();


// ------------------------------------------------------------ frozen accounts
// Three wrong passwords or OTPs freeze a login for a day. These show and lift it.
const LOCK_TABLES = {
  users: { account: 'app_users', otp: 'app_otp_codes', noun: 'Customer', audit: 'unfreeze_user', kind: 'user' },
  vendors: { account: 'app_vendors', otp: 'app_vendor_otp_codes', noun: 'Business', audit: 'unfreeze_vendor', kind: 'vendor' },
};

/** When the login is frozen until (an ISO time), or null. */
async function frozenUntil(t, id, phone) {
  const now = Date.now();
  const times = [];
  const acc = await db.from(t.account).select('password_locked_until').eq('id', id).maybeSingle();
  if (acc.data?.password_locked_until) times.push(acc.data.password_locked_until);
  if (phone) {
    const otp = await db.from(t.otp).select('locked_until').eq('phone', phone).maybeSingle();
    if (otp.data?.locked_until) times.push(otp.data.locked_until);
  }
  const live = times.map((x) => new Date(x)).filter((d) => d.getTime() > now).sort((a, b) => b - a);
  return live.length ? live[0].toISOString() : null;
}

async function unfreeze(t, id, phone) {
  check(await db.from(t.account).update({ password_locked_until: null, password_failed: 0 }).eq('id', id));
  if (phone) {
    check(await db.from(t.otp).update({ locked_until: null, attempts: 0 }).eq('phone', phone));
  }
}

for (const [path, t] of Object.entries(LOCK_TABLES)) {
  router.post(`/${path}/:id/unfreeze`, requireOwner, handle(async (req, res) => {
    const id = requireUuid(req.params.id, t.noun);
    const row = check(await db.from(t.account).select('id, phone').eq('id', id).maybeSingle());
    if (!row) fail(404, `${t.noun} not found.`);
    await unfreeze(t, id, row.phone);
    await audit(req, t.audit, t.kind, id, { phone: row.phone });
    res.json({ success: true, frozenUntil: null });
  }));
}

// ------------------------------------------------------------------ customers
const USER_COLS = 'id, phone, email, full_name, avatar_url, wallet_balance, is_active, last_login_at, created_at';

router.get('/users', handle(async (req, res) => {
  const p = pageOf(req);
  let q = db.from('app_users').select(USER_COLS, { count: 'exact' }).order('created_at', { ascending: false });
  const f = searchFilter(req.query.q, ['full_name', 'phone', 'email']);
  if (f) q = q.or(f);
  const active = boolParam(req.query.active);
  if (active !== undefined) q = q.eq('is_active', active);
  const out = await listed(q, p);
  res.json({ success: true, users: out.rows, total: out.total, page: out.page, limit: out.limit });
}));

router.get('/users/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Customer');
  const user = check(await db.from('app_users').select(USER_COLS).eq('id', id).maybeSingle());
  if (!user) fail(404, 'Customer not found.');
  const [bookings, addresses, wallet, tickets] = await Promise.all([
    db.from('app_bookings').select('id, reference, kind, status, total, created_at, shop:app_shops(name), service:app_services(name), event:app_events(title)')
      .eq('user_id', id).order('created_at', { ascending: false }).limit(20),
    db.from('app_addresses').select('id, label, full_address, city, postal_code, is_default').eq('user_id', id),
    db.from('app_wallet_transactions').select('id, type, amount, balance_after, description, created_at')
      .eq('user_id', id).order('created_at', { ascending: false }).limit(20),
    db.from('app_support_tickets').select('id, reference, subject, status, created_at').eq('user_id', id)
      .order('created_at', { ascending: false }).limit(10),
  ]);
  res.json({
    success: true,
    user,
    frozenUntil: await frozenUntil(LOCK_TABLES.users, id, user.phone),
    bookings: check(bookings),
    addresses: check(addresses),
    wallet: check(wallet),
    tickets: check(tickets),
  });
}));

// Correct a customer's name, phone or email. The phone and email are how they
// log in, so only the owner may do this, and old logins end when they change.
router.put('/users/:id', requireOwner, handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Customer');
  const before = check(await db.from('app_users').select(USER_COLS).eq('id', id).maybeSingle());
  if (!before) fail(404, 'Customer not found.');
  const name = String(req.body?.fullName ?? '').replace(/\s+/g, ' ').trim();
  if (name.length < 2 || name.length > 80) fail(400, 'Enter a name with 2 to 80 letters.');
  const phone = String(req.body?.phone ?? '').replace(/\D/g, '').replace(/^91(?=\d{10}$)/, '');
  if (phone ? !/^[6-9]\d{9}$/.test(phone) : before.phone) fail(400, 'Enter a valid 10 digit mobile number.');
  const email = String(req.body?.email ?? '').trim().toLowerCase();
  if (email && (email.length > 120 || !/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email))) fail(400, 'Enter a valid email address.');
  if (!phone && !email) fail(400, 'A customer needs a phone number or an email.');
  const patch = { full_name: name, phone: phone || null, email: email || null };
  if (patch.email !== before.email) patch.email_verified_at = null; // the new one is not proven yet
  const { data, error } = await db.from('app_users').update(patch).eq('id', id).select(USER_COLS).maybeSingle();
  if (error?.code === '23505') fail(409, 'Another customer already uses this phone number or email.');
  const user = check({ data, error });
  const login = user.phone !== before.phone || user.email !== before.email;
  if (login) await db.from('app_sessions').update({ revoked_at: new Date().toISOString() }).eq('user_id', id).is('revoked_at', null);
  await audit(req, 'edit_user', 'user', id, { from: { name: before.full_name, phone: before.phone, email: before.email }, to: { name, phone: user.phone, email: user.email } });
  res.json({ success: true, user, loggedOut: login });
}));

router.patch('/users/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Customer');
  if (typeof req.body?.isActive !== 'boolean') fail(400, 'Say if the customer is active (isActive: true/false).');
  const user = check(await db.from('app_users').update({ is_active: req.body.isActive }).eq('id', id)
    .select(USER_COLS).maybeSingle());
  if (!user) fail(404, 'Customer not found.');
  if (!req.body.isActive) {
    // Blocked: every phone is logged out at once.
    await db.from('app_sessions').update({ revoked_at: new Date().toISOString() }).eq('user_id', id).is('revoked_at', null);
  }
  await audit(req, req.body.isActive ? 'unblock_user' : 'block_user', 'user', id, { phone: user.phone });
  res.json({ success: true, user });
}));

// ----------------------------------------------------------------- businesses
const VENDOR_COLS = 'id, phone, email, full_name, business_name, vendor_type, gst_number, licence_number, '
  + 'aadhaar_last4, status, email_verified_at, address_line, city, state, pincode, last_login_at, created_at';
// Added by the newer vendor_database.sql; the panel still works without them.
const APPROVAL_COLS = `${VENDOR_COLS}, photo_url, submitted_at, approved_at, approved_by`;
const isMissingColumn = (e) => Boolean(e) && ['42703', 'PGRST204'].includes(e.code);

/**
 * Several businesses under one login: which rows are "added" businesses and of
 * whom. Quietly returns nothing when the database has no owner_id column yet.
 */
async function ownerInfo(ids) {
  if (!ids.length) return new Map();
  const { data, error } = await db.from('app_vendors').select('id, owner_id').in('id', ids);
  if (error || !data) return new Map();
  const ownerIds = [...new Set(data.map((r) => r.owner_id).filter(Boolean))];
  const names = new Map();
  if (ownerIds.length) {
    const { data: owners } = await db.from('app_vendors').select('id, business_name').in('id', ownerIds);
    for (const o of owners || []) names.set(o.id, o.business_name);
  }
  return new Map(data.map((r) => [r.id, r.owner_id ? { owner_id: r.owner_id, owner_business: names.get(r.owner_id) || null } : {}]));
}

/** A business row plus its approval state and profile progress. */
function withApproval(v) {
  const a = approvalOf(v);
  const missing = missingSteps(v);
  return {
    ...v,
    approval: a.state,
    auto_approve_at: a.autoApproveAt || null,
    approved_at: a.approvedAt || v.approved_at || null,
    approved_by: a.approvedBy === 'auto' ? 'auto' : a.approvedBy ? 'admin' : null,
    profile_percent: Math.round(((6 - missing.length) / 6) * 100),
    profile_missing: missing,
  };
}

router.get('/vendors', handle(async (req, res) => {
  const p = pageOf(req);
  const build = (cols) => {
    let q = db.from('app_vendors').select(cols, { count: 'exact' }).order('created_at', { ascending: false });
    const f = searchFilter(req.query.q, ['business_name', 'full_name', 'phone', 'email']);
    if (f) q = q.or(f);
    if (['active', 'suspended'].includes(req.query.status)) q = q.eq('status', req.query.status);
    if (['shop', 'service', 'event', 'rider'].includes(req.query.type)) q = q.eq('vendor_type', req.query.type);
    // Riders are hidden for now (set SHOW_RIDER=true to list them): the accounts stay in the database.
    else if (process.env.SHOW_RIDER !== 'true') q = q.neq('vendor_type', 'rider');
    if (cols === APPROVAL_COLS) {
      const cutoff = new Date(Date.now() - AUTO_APPROVE_MINUTES * 60 * 1000).toISOString();
      if (req.query.status === 'pending') q = q.is('approved_at', null).gt('submitted_at', cutoff);
      if (req.query.status === 'incomplete') q = q.is('approved_at', null).is('submitted_at', null);
    }
    return q;
  };
  let out;
  try { out = await listed(build(APPROVAL_COLS), p); } catch (e) {
    if (!isMissingColumn(e.cause)) throw e;
    out = await listed(build(VENDOR_COLS), p);
  }
  const owners = await ownerInfo(out.rows.map((r) => r.id));
  res.json({
    success: true,
    vendors: out.rows.map((r) => ({ ...withApproval(r), ...(owners.get(r.id) || {}) })),
    total: out.total, page: out.page, limit: out.limit,
  });
}));

async function oneVendor(id) {
  let r = await db.from('app_vendors').select(APPROVAL_COLS).eq('id', id).maybeSingle();
  if (isMissingColumn(r.error)) r = await db.from('app_vendors').select(VENDOR_COLS).eq('id', id).maybeSingle();
  const vendor = check(r);
  if (!vendor) fail(404, 'Business not found.');
  // Aadhaar checked from the UIDAI-signed QR (newer database only).
  const qr = await db.from('app_vendors').select('aadhaar_verified_at, aadhaar_verified_name').eq('id', id).maybeSingle();
  if (!qr.error && qr.data) Object.assign(vendor, qr.data);
  return vendor;
}

router.get('/vendors/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Business');
  const vendor = await oneVendor(id);
  const [shops, services, events] = await Promise.all([
    db.from('app_shops').select('id, name, city, is_active, rating, rating_count, created_at').eq('vendor_id', id),
    db.from('app_services').select('id, name, city, base_price, is_active, created_at').eq('vendor_id', id),
    db.from('app_events').select('id, title, city, starts_at, price, available_seats, total_seats, is_active').eq('vendor_id', id),
  ]);
  // The owner's other businesses (an owner has the login, the rest were added in the app).
  const info = (await ownerInfo([id])).get(id) || {};
  const ownerRootId = info.owner_id || id;
  let others = [];
  const fam = await db.from('app_vendors').select(`${APPROVAL_COLS}`).or(`id.eq.${ownerRootId},owner_id.eq.${ownerRootId}`).neq('id', id);
  if (!fam.error) others = (fam.data || []).map((o) => ({ ...withApproval(o), isMain: o.id === ownerRootId }));
  let rider = null;
  if (vendor.vendor_type === 'rider') {
    const x = await db.from('app_vendors').select('vehicle_type, vehicle_number, rider_online, bank_holder, bank_name, bank_ifsc, bank_account_last4, bank_upi').eq('id', id).maybeSingle();
    if (!x.error) rider = x.data;
  }
  res.json({ success: true, rider, frozenUntil: await frozenUntil(LOCK_TABLES.vendors, id, vendor.phone), vendor: { ...withApproval(vendor), ...info }, shops: check(shops), services: check(services), events: check(events),
    otherBusinesses: others, autoApproveMinutes: AUTO_APPROVE_MINUTES });
}));

// Approve a business that sent its full profile. Without this, it opens by
// itself AUTO_APPROVE_MINUTES after it was sent.
router.post('/vendors/:id/approve', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Business');
  const vendor = await oneVendor(id);
  if (!('submitted_at' in vendor)) fail(503, 'Approvals need the new vendor_database.sql. Run database/vendor_database.sql in your database.');
  const state = approvalOf(vendor).state;
  if (state === 'approved') return res.json({ success: true, vendor: withApproval(vendor), already: true });
  if (state === 'incomplete') fail(400, 'This business has not finished its profile yet.');
  const data = check(await db.from('app_vendors').update({ approved_at: new Date().toISOString(), approved_by: req.admin.id })
    .eq('id', id).is('approved_at', null).select(APPROVAL_COLS).maybeSingle()) || await oneVendor(id);
  await audit(req, 'approve_vendor', 'vendor', id, { business: vendor.business_name });
  tellApproved(vendor);
  res.json({ success: true, vendor: withApproval(data) });
}));
router.patch('/vendors/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Business');
  const status = req.body?.status;
  if (!['active', 'suspended'].includes(status)) fail(400, 'Status must be active or suspended.');
  const vendor = check(await db.from('app_vendors').update({ status }).eq('id', id).select(VENDOR_COLS).maybeSingle());
  if (!vendor) fail(404, 'Business not found.');
  let hidden = 0;
  if (status === 'suspended') {
    await db.from('app_vendor_sessions').update({ revoked_at: new Date().toISOString() }).eq('vendor_id', id).is('revoked_at', null);
    if (req.body?.hideListings !== false) {
      // Customers stop seeing this business at once.
      for (const t of ['app_shops', 'app_services', 'app_events']) {
        const rows = check(await db.from(t).update({ is_active: false }).eq('vendor_id', id).eq('is_active', true).select('id'));
        hidden += rows.length;
      }
    }
  }
  await audit(req, status === 'suspended' ? 'suspend_vendor' : 'activate_vendor', 'vendor', id,
    { business: vendor.business_name, hiddenListings: hidden });
  res.json({ success: true, vendor, hiddenListings: hidden });
}));

export default router;
