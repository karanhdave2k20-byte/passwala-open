// Coupons the customer can use, and the check behind the "Apply" button.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { couponCode, couponDiscount, couponsMissing } from '../lib/coupons.js';
import { money } from '../lib/validate.js';
import { requireUser } from '../middleware/auth.js';

const router = express.Router();
const KINDS = ['shop_order', 'service', 'event'];

// Codes the admin chose to show in the app. Private codes are never listed.
router.get('/coupons', requireUser, handle(async (req, res) => {
  const kind = KINDS.includes(req.query.kind) ? req.query.kind : null;
  let q = db.from('app_coupons')
    .select('id, code, description, discount_type, value, max_discount, min_order, applies_to, per_user_limit, starts_at, ends_at')
    .eq('is_active', true).eq('show_in_app', true).order('created_at', { ascending: false }).limit(30);
  if (kind) q = q.in('applies_to', ['all', kind]);
  const result = await q;
  if (couponsMissing(result.error)) return res.json({ success: true, coupons: [] });
  const now = Date.now();
  const live = check(result).filter((c) => new Date(c.starts_at).getTime() <= now && (!c.ends_at || new Date(c.ends_at).getTime() > now));
  const mine = live.length ? check(await db.from('app_bookings').select('coupon_id').eq('user_id', req.user.id)
    .neq('status', 'cancelled').in('coupon_id', live.map((c) => c.id))) : [];
  const usedUp = (c) => mine.filter((b) => b.coupon_id === c.id).length >= c.per_user_limit;
  res.json({ success: true, coupons: live.filter((c) => !usedUp(c)).slice(0, 10) });
}));

// The amount is only used to show the saving; the booking works it out again
// from the real prices.
router.post('/coupons/check', requireUser, handle(async (req, res) => {
  const code = couponCode(req.body?.code);
  if (!code) fail(400, 'Type a coupon code.');
  const { kind } = req.body;
  if (!KINDS.includes(kind)) fail(400, 'kind must be shop_order, service or event.');
  const amount = money(req.body?.amount);
  if (!(amount > 0 && amount < 1e7)) fail(400, 'There is nothing to pay, so no coupon is needed.');
  const discount = await couponDiscount(code, req.user.id, kind, amount);
  res.json({ success: true, code, discount, total: money(amount - discount) });
}));

export default router;
