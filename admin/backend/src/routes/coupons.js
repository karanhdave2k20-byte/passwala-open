// Coupon codes for the customer app. Passwala pays the discount, so only the
// owner can make or change them.
import crypto from 'crypto';
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { cleanText, money, requireUuid } from '../lib/validate.js';
import { requireOwner } from '../middleware/auth.js';
import { audit } from '../services/audit.js';

const router = express.Router();
const COUPON = 'id, code, description, discount_type, value, max_discount, min_order, applies_to, total_limit, per_user_limit, show_in_app, starts_at, ends_at, is_active, created_at';
const APPLIES = ['all', 'shop_order', 'service', 'event'];

function checkTable(result) {
  if (['PGRST205', '42P01', '42703', 'PGRST204'].includes(result.error?.code)) {
    fail(503, 'Coupons are not set up yet. Run database/2026-12-24_coupons.sql in your database.');
  }
  if (result.error?.code === '23505') fail(409, 'This code already exists. Choose another.');
  return check(result);
}

/** Easy to read out: no 0/O or 1/I. */
export function randomCode() {
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let out = 'PASS';
  for (const b of crypto.randomBytes(6)) out += letters[b % letters.length];
  return out;
}

function number(v, label, { min = 0, max = 100000, whole = false, empty } = {}) {
  if (v === undefined || v === null || v === '') {
    if (empty !== undefined) return empty;
    fail(400, `Enter ${label}.`);
  }
  const n = whole ? Number(v) : money(v);
  if (!Number.isFinite(n) || n < min || n > max || (whole && !Number.isInteger(n))) fail(400, `${label[0].toUpperCase()}${label.slice(1)} must be between ${min} and ${max}.`);
  return n;
}

/** A day (YYYY-MM-DD) in India time; the end day is included. */
function day(v, end) {
  if (v === undefined || v === null || v === '') return null;
  if (!/^\d{4}-\d{2}-\d{2}$/.test(v)) fail(400, 'Choose a real date.');
  const d = new Date(`${v}T${end ? '23:59:59' : '00:00:00'}+05:30`);
  if (Number.isNaN(d.getTime()) || new Date(d.getTime() + 5.5 * 3600000).toISOString().slice(0, 10) !== v) fail(400, 'Choose a real date.');
  return d.toISOString();
}

function couponRow(b) {
  const type = b.discountType === 'percent' ? 'percent' : b.discountType === 'flat' ? 'flat' : fail(400, 'Choose rupees or percent.');
  if (!APPLIES.includes(b.appliesTo ?? 'all')) fail(400, 'Choose where the coupon works.');
  const row = {
    description: cleanText(b.description, 120) || '',
    discount_type: type,
    value: number(b.value, 'the discount', { min: 1, max: type === 'percent' ? 100 : 100000 }),
    max_discount: type === 'percent' ? number(b.maxDiscount, 'the most it can take off', { min: 1, empty: null }) : null,
    min_order: number(b.minOrder, 'the smallest order', { empty: 0 }),
    applies_to: b.appliesTo ?? 'all',
    total_limit: number(b.totalLimit, 'the total uses', { min: 1, max: 1000000, whole: true, empty: null }),
    per_user_limit: number(b.perUserLimit, 'uses per customer', { min: 1, max: 1000, whole: true, empty: 1 }),
    show_in_app: b.showInApp !== false,
    ends_at: day(b.endsOn, true),
  };
  const starts = day(b.startsOn, false);
  if (starts) row.starts_at = starts;
  if (row.ends_at && new Date(row.ends_at) <= new Date(starts ?? Date.now())) fail(400, 'The last day must be today or later, and after the first day.');
  return row;
}

router.get('/coupons', handle(async (req, res) => {
  const rows = checkTable(await db.from('app_coupons').select(COUPON).order('created_at', { ascending: false }).limit(200));
  const uses = rows.length ? checkTable(await db.from('app_bookings').select('coupon_id, discount').neq('status', 'cancelled')
    .in('coupon_id', rows.map((c) => c.id)).limit(20000)) : [];
  const by = new Map();
  for (const u of uses) {
    const x = by.get(u.coupon_id) ?? { used: 0, given: 0 };
    x.used += 1; x.given = money(x.given + Number(u.discount));
    by.set(u.coupon_id, x);
  }
  res.json({ success: true, coupons: rows.map((c) => ({ ...c, ...(by.get(c.id) ?? { used: 0, given: 0 }) })) });
}));

router.post('/coupons', requireOwner, handle(async (req, res) => {
  const b = req.body ?? {};
  const typed = String(b.code ?? '').replace(/\s+/g, '').toUpperCase();
  if (typed && !/^[A-Z0-9]{4,20}$/.test(typed)) fail(400, 'A code has 4 to 20 letters and numbers.');
  const row = couponRow(b);
  const saved = checkTable(await db.from('app_coupons').insert({ code: typed || randomCode(), ...row }).select(COUPON).single());
  await audit(req, 'add_coupon', 'coupon', saved.id, { code: saved.code, type: saved.discount_type, value: saved.value });
  res.status(201).json({ success: true, coupon: { ...saved, used: 0, given: 0 } });
}));

// Only on/off can change: a code already shared keeps the value people saw.
router.patch('/coupons/:id', requireOwner, handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Coupon');
  const patch = {};
  if (typeof req.body?.isActive === 'boolean') patch.is_active = req.body.isActive;
  if (typeof req.body?.showInApp === 'boolean') patch.show_in_app = req.body.showInApp;
  if (!Object.keys(patch).length) fail(400, 'Nothing to change.');
  const row = checkTable(await db.from('app_coupons').update(patch).eq('id', id).select(COUPON).maybeSingle());
  if (!row) fail(404, 'Coupon not found.');
  await audit(req, 'update_coupon', 'coupon', id, { code: row.code, ...patch });
  res.json({ success: true, coupon: row });
}));

router.delete('/coupons/:id', requireOwner, handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Coupon');
  const used = checkTable(await db.from('app_bookings').select('id').eq('coupon_id', id).limit(1));
  if (used.length) fail(409, 'This coupon has been used, so it stays in the records. Turn it off instead.');
  const row = checkTable(await db.from('app_coupons').delete().eq('id', id).select('id, code').maybeSingle());
  if (!row) fail(404, 'Coupon not found.');
  await audit(req, 'delete_coupon', 'coupon', id, row);
  res.json({ success: true });
}));

export default router;
