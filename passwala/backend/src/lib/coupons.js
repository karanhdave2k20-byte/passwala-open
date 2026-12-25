// Coupon codes made in the admin panel (database: app_coupons).
import { db } from '../config/supabase.js';
import { check, fail } from './http.js';

/** The code as it is saved (capital letters, no spaces), or null when none was sent. */
export function couponCode(raw) {
  if (raw === undefined || raw === null || raw === '') return null;
  const code = String(raw).replace(/\s+/g, '').toUpperCase();
  if (!/^[A-Z0-9]{4,20}$/.test(code)) fail(400, 'This coupon code is not valid.');
  return code;
}

/** The table is missing until database/2026-12-24_coupons.sql has been run. */
export const couponsMissing = (error) => ['42P01', '42883', '42703', 'PGRST202', 'PGRST205', 'PGRST204'].includes(error?.code);

/** Turns a database refusal into the message the customer sees. */
export function couponError(error) {
  const m = /COUPON:(.*)/.exec(error?.message || '');
  if (m) fail(400, m[1].trim());
  if (couponsMissing(error)) fail(503, 'Coupons are not available right now.');
  check({ error });
}

/** How many rupees [code] takes off for this customer. */
export async function couponDiscount(code, userId, kind, amount) {
  const { data, error } = await db.rpc('app_coupon_discount', {
    p_code: code, p_user: userId, p_kind: kind, p_amount: amount,
  });
  if (error) couponError(error);
  return Number(data);
}
