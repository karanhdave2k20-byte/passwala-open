// Money customers say they paid to the Passwala UPI ID. An admin looks for the
// exact amount (every payment has its own paise) or the UTR in the bank, then approves (wallet is credited once) or rejects.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { listed, pageOf, searchFilter } from '../lib/query.js';
import { cleanText, requireUuid } from '../lib/validate.js';
import { audit } from '../services/audit.js';
import { notify } from '../services/notify.js';
import { undoBooking } from './bookings.js';

const router = express.Router();

const PAYMENT_COLS = 'id, reference, amount, status, connector, utr, utr_submitted_at, failure_reason, settled_at, created_at, '
  + 'user:app_users(id, full_name, phone, email)';

router.get('/payments', handle(async (req, res) => {
  const p = pageOf(req);
  // "review" (auto approve) comes from database/2026-12-25_auto_approve.sql.
  const probe = await db.from('app_payments').select('review').limit(1);
  const hasReview = !probe.error;
  let q = db.from('app_payments').select(hasReview ? `review, ${PAYMENT_COLS}` : PAYMENT_COLS, { count: 'exact' }).eq('connector', 'upi')
    .order('created_at', { ascending: false });
  const s = String(req.query.status || '');
  if (s === 'auto') {
    if (!hasReview) return res.json({ success: true, payments: [], total: 0, page: 1, limit: p.limit });
    q = q.eq('review', 'auto');
  } else if (s === 'waiting') q = q.eq('status', 'processing');
  else if (s === 'unconfirmed') q = q.in('status', ['created', 'expired', 'cancelled']);
  else if (['created', 'processing', 'succeeded', 'failed', 'cancelled', 'expired'].includes(s)) q = q.eq('status', s);
  const f = searchFilter(req.query.q, ['reference', 'utr']);
  if (f) q = q.or(f);
  const out = await listed(q, p);
  res.json({ success: true, payments: out.rows, total: out.total, page: out.page, limit: out.limit });
}));

router.post('/payments/:id/approve', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Payment');
  const row = check(await db.from('app_payments').select('*')
    .eq('id', id).eq('connector', 'upi').maybeSingle());
  if (!row) fail(404, 'Payment not found.');
  if (row.status === 'succeeded') fail(409, 'This payment is already approved.');
  // The admin must retype the amount they saw in the bank, so a wrong row is not approved by habit.
  if (Number(req.body?.amount) !== Number(row.amount)) fail(400, `Type the amount you received (₹${row.amount}) to approve.`);
  // The UTR from the bank is optional; it is kept so it cannot be used twice.
  const typed = String(req.body?.utr ?? '').replace(/\s+/g, '');
  if (typed && !/^\d{12}$/.test(typed)) fail(400, 'The UTR has 12 digits. Leave it empty if you do not have it.');
  if (typed && row.utr && typed !== row.utr) fail(409, `The customer sent another UTR: ${row.utr}.`);
  if (typed && !row.utr) {
    const saved = await db.from('app_payments').update({ utr: typed }).eq('id', id);
    if (saved.error?.code === '23505') fail(409, 'This UTR was already used for another payment.');
    check({ data: null, error: saved.error });
    row.utr = typed;
  }
  const { data, error } = await db.rpc('app_payment_settle', { p_payment_id: id, p_connector_payment_id: row.utr });
  check({ data, error });
  if (data === 'CREDITED') {
    await notify(row.user_id, row.intent_status === 'pending' ? 'Payment received' : 'Money added',
      row.intent_status === 'pending' ? `We received your ₹${row.amount}. Thank you!` : `₹${row.amount} was added to your Passwala Pay balance.`,
      'wallet', { paymentId: id });
  }
  await audit(req, 'approve_payment', 'payment', id, { reference: row.reference, amount: row.amount, utr: row.utr });
  res.json({ success: true, credited: data === 'CREDITED' });
}));

router.post('/payments/:id/reject', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Payment');
  const reason = cleanText(req.body?.reason, 200) || 'Payment could not be verified';
  const row = check(await db.from('app_payments').update({ status: 'failed', failure_reason: reason })
    .eq('id', id).eq('connector', 'upi').in('status', ['created', 'processing'])
    .select('id, reference, amount, user_id, utr').maybeSingle());
  if (!row) fail(409, 'This payment cannot be rejected (already approved or closed).');
  await notify(row.user_id, 'Payment not verified',
    `We could not verify your ₹${row.amount} payment (${row.reference}). ${reason}. If money was deducted, contact support.`,
    'wallet', { paymentId: id });
  await audit(req, 'reject_payment', 'payment', id, { reference: row.reference, amount: row.amount, utr: row.utr, reason });
  res.json({ success: true });
}));

// Auto approved, and now seen in the bank.
router.post('/payments/:id/checked', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Payment');
  const row = check(await db.from('app_payments').update({ review: 'checked' }).eq('id', id).eq('review', 'auto')
    .select('reference, amount, utr').maybeSingle());
  if (!row) fail(409, 'This payment is not waiting for a bank check.');
  await audit(req, 'payment_checked', 'payment', id, row);
  res.json({ success: true });
}));

// Auto approved, but the money never came: open bookings made with it are
// cancelled and the amount is taken back out of the customer's balance.
router.post('/payments/:id/not-received', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Payment');
  const row = check(await db.from('app_payments').update({ review: 'not_received' }).eq('id', id).eq('review', 'auto')
    .select('*').maybeSingle());
  if (!row) fail(409, 'This payment is not waiting for a bank check.');
  const made = row.intent_result?.bookingIds || [row.intent_result?.bookingId].filter(Boolean);
  let cancelled = 0;
  for (const b of made) {
    const gone = check(await db.from('app_bookings').update({ status: 'cancelled', cancelled_at: new Date().toISOString() })
      .eq('id', b).in('status', ['pending', 'confirmed', 'in_progress']).select('*').maybeSingle());
    if (gone) { await undoBooking(gone); cancelled += 1; }
  }
  const user = check(await db.from('app_users').select('wallet_balance').eq('id', row.user_id).single());
  const back = Math.min(Number(user.wallet_balance), Number(row.amount));
  if (back > 0) {
    check(await db.rpc('app_apply_wallet_change', {
      p_user_id: row.user_id, p_amount: -back, p_type: 'debit', p_description: `Payment not received (${row.reference})`, p_booking_id: null,
    }));
  }
  await notify(row.user_id, 'Payment not received',
    `Your ₹${row.amount} payment (${row.reference}) did not reach our bank${cancelled ? ', so the booking is cancelled' : ''}. If you paid, contact support with your UTR.`,
    'wallet', { paymentId: id });
  const missing = Math.round((Number(row.amount) - back) * 100) / 100;
  await audit(req, 'payment_not_received', 'payment', id, { reference: row.reference, amount: row.amount, utr: row.utr, takenBack: back, missing });
  res.json({ success: true, cancelled, takenBack: back, missing });
}));

export default router;
