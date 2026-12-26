// Auto approve (admin panel -> Settings): a UPI payment is accepted as soon as
// the customer sends the UTR, so a ticket does not wait for the admin. The UTR
// cannot be proven here, so what may go through is limited, and every such
// payment is marked "auto" until an admin has seen it in the bank.
import { db } from '../config/supabase.js';
import { check } from '../lib/http.js';

export const AUTO_DEFAULT = { on: true, maxAmount: 2000 };
const PER_DAY = 3; // per customer

const missing = (error) => ['42703', 'PGRST204'].includes(error?.code);

/** { on, maxAmount } as saved by the owner. Any problem reading it = off. */
export async function autoSettings() {
  const { data, error } = await db.from('app_settings').select('value').eq('key', 'auto_approve').maybeSingle();
  if (error) return { on: false, maxAmount: 0 };
  return { ...AUTO_DEFAULT, ...(data?.value || {}) };
}

/** May this customer's payment of [amount] be accepted without a bank check? */
export async function canAutoApprove(userId, amount) {
  const s = await autoSettings();
  if (!s.on || Number(amount) > Number(s.maxAmount)) return false;
  const { data, error } = await db.from('app_payments').select('review, settled_at')
    .eq('user_id', userId).in('review', ['auto', 'checked', 'not_received']);
  if (missing(error)) return false; // database not updated yet
  const rows = check({ data, error });
  if (rows.some((p) => p.review === 'not_received')) return false; // cheated before
  const since = Date.now() - 24 * 3600 * 1000;
  // Payments already seen in the bank do not count.
  return rows.filter((p) => p.review === 'auto' && new Date(p.settled_at).getTime() > since).length < PER_DAY;
}

/** Marks an open payment as auto approved. False when it is not open any more. */
export async function markAuto(paymentId) {
  return Boolean(check(await db.from('app_payments').update({ review: 'auto' })
    .eq('id', paymentId).eq('status', 'processing').is('review', null).select('id').maybeSingle()));
}

/** The bank SMS came after the auto approval: it is checked now. */
export async function bankConfirmsAuto(amount, utr) {
  if (!utr) return null;
  const { data, error } = await db.from('app_payments').update({ review: 'checked' })
    .eq('review', 'auto').eq('utr', utr).eq('amount', amount).select('id').maybeSingle();
  return error ? null : data?.id ?? null;
}
