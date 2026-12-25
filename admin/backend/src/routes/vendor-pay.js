// Pay vendors: customers' online money reaches Passwala's UPI ID, and at the
// end of the day Passwala sends each business what it earned. This lists what
// every business is owed and records a transfer the admin made.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle } from '../lib/http.js';
import { startOfIndianDay } from '../lib/query.js';
import { cleanText, requireUuid } from '../lib/validate.js';
import { audit } from '../services/audit.js';
import crypto from 'crypto';

const router = express.Router();
const UPI_RE = /^[a-z0-9._-]{2,64}@[a-z][a-z0-9]{1,30}$/i;
const round = (n) => Math.round(n * 100) / 100;
const sum = (rows, key = 'amount') => round(rows.reduce((s, r) => s + Number(r[key] || 0), 0));
const vendorOf = (b) => (b.shop || b.service || b.event)?.vendor_id;

/** ?date=YYYY-MM-DD (India) as [start, end) ISO times; today by default. */
function dayOf(raw) {
  const start = /^\d{4}-\d{2}-\d{2}$/.test(raw || '') ? new Date(`${raw}T00:00:00+05:30`) : new Date(startOfIndianDay());
  if (Number.isNaN(start.getTime())) fail(400, 'Choose a valid date.');
  return [start.toISOString(), new Date(start.getTime() + 24 * 3600 * 1000).toISOString()];
}

router.get('/vendor-pay', handle(async (req, res) => {
  const [from, to] = dayOf(req.query.date);
  const [vendors, sales, received, paid, waiting] = await Promise.all([
    db.from('app_vendors').select('id, business_name, full_name, phone, vendor_type, wallet_balance, bank_upi').gt('wallet_balance', 0).limit(1000),
    db.from('app_vendor_wallet_transactions').select('vendor_id, amount').eq('type', 'sale').gte('created_at', from).lt('created_at', to).limit(5000),
    db.from('app_payments').select('*').eq('status', 'succeeded').gte('settled_at', from).lt('settled_at', to).limit(5000),
    db.from('app_vendor_payouts').select('vendor_id, amount').eq('status', 'paid').gte('processed_at', from).lt('processed_at', to).limit(5000),
    // Paid online, but the event or service is not finished yet.
    db.from('app_bookings').select('total, discount, coupon_code, shop:app_shops(vendor_id), service:app_services(vendor_id), event:app_events(vendor_id)')
      .eq('payment_method', 'wallet').eq('payment_status', 'paid').in('status', ['pending', 'confirmed', 'in_progress']).limit(5000),
  ].map((q) => q.then(check)));

  const rows = new Map(vendors.map((v) => [v.id, v]));
  const missing = [...new Set([...sales.map((s) => s.vendor_id), ...paid.map((s) => s.vendor_id), ...waiting.map(vendorOf)])].filter((id) => id && !rows.has(id));
  if (missing.length) {
    for (const v of check(await db.from('app_vendors').select('id, business_name, full_name, phone, vendor_type, wallet_balance, bank_upi').in('id', missing))) rows.set(v.id, v);
  }
  // The UPI ID money was last sent to (or asked for) is offered again.
  const ids = [...rows.keys()];
  const last = new Map();
  if (ids.length) {
    for (const p of check(await db.from('app_vendor_payouts').select('vendor_id, upi_id, created_at').in('vendor_id', ids)
      .order('created_at', { ascending: false }).limit(1000))) if (!last.has(p.vendor_id)) last.set(p.vendor_id, p.upi_id);
  }
  const list = [...rows.values()].map((v) => ({
    id: v.id, business_name: v.business_name, full_name: v.full_name, phone: v.phone, vendor_type: v.vendor_type,
    upi_id: last.get(v.id) || v.bank_upi || '',
    to_pay: Number(v.wallet_balance),
    earned: sum(sales.filter((s) => s.vendor_id === v.id)),
    paid: sum(paid.filter((s) => s.vendor_id === v.id)),
    later: round(waiting.filter((b) => vendorOf(b) === v.id).reduce((s, b) => s + Number(b.total) + (b.coupon_code ? Number(b.discount) : 0), 0)),
  })).sort((a, b) => b.to_pay - a.to_pay || b.earned - a.earned);
  res.json({
    success: true,
    vendors: list,
    totals: {
      received: sum(received), unchecked: sum(received.filter((p) => p.review === 'auto')),
      toPay: sum(list, 'to_pay'), later: sum(list, 'later'), paid: sum(paid),
    },
  });
}));

// Where the money of one business comes from: every booking behind the numbers.
router.get('/vendor-pay/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Business');
  const [from, to] = dayOf(req.query.date);
  const BOOKING = 'id, reference, kind, status, quantity, total, discount, coupon_code, payment_method, scheduled_at, created_at, '
    + 'customer:app_users(full_name, phone), shop:app_shops(name, vendor_id), service:app_services(name, vendor_id), event:app_events(title, vendor_id)';
  const [vendor, sales, paid, waiting] = await Promise.all([
    db.from('app_vendors').select('id, business_name, full_name, phone, vendor_type, wallet_balance, bank_upi').eq('id', id).maybeSingle(),
    db.from('app_vendor_wallet_transactions').select('amount, created_at, booking_id').eq('vendor_id', id).eq('type', 'sale')
      .gte('created_at', from).lt('created_at', to).order('created_at', { ascending: false }).limit(500),
    db.from('app_vendor_payouts').select('reference, amount, upi_id, utr, status, created_at, processed_at').eq('vendor_id', id)
      .order('created_at', { ascending: false }).limit(20),
    db.from('app_bookings').select(BOOKING).eq('payment_method', 'wallet').eq('payment_status', 'paid')
      .in('status', ['pending', 'confirmed', 'in_progress']).limit(5000),
  ].map((q) => q.then(check)));
  if (!vendor) fail(404, 'Business not found.');
  const ids = sales.map((s) => s.booking_id).filter(Boolean);
  const booked = new Map(ids.length
    ? check(await db.from('app_bookings').select(BOOKING).in('id', ids)).map((b) => [b.id, b]) : []);
  const line = (b, amount, at) => ({
    id: b?.id ?? null, reference: b?.reference ?? null, kind: b?.kind ?? null, quantity: b?.quantity ?? 1,
    title: b?.event?.title || b?.service?.name || b?.shop?.name || 'Booking',
    customer: b?.customer?.full_name || b?.customer?.phone || 'Customer',
    // What the customer paid Passwala, and the coupon part Passwala adds itself.
    customer_paid: b?.payment_method === 'wallet' ? Number(b.total) : 0,
    coupon: b?.coupon_code ? Number(b.discount) : 0,
    amount: round(Number(amount)), at,
  });
  const { bank_upi: bankUpi, wallet_balance: balance, ...pub } = vendor;
  res.json({
    success: true,
    vendor: { ...pub, to_pay: Number(balance), upi_id: paid[0]?.upi_id || bankUpi || '' },
    earned: sales.map((s) => line(booked.get(s.booking_id), s.amount, s.created_at)),
    later: waiting.filter((b) => vendorOf(b) === id)
      .map((b) => line(b, Number(b.total) + (b.coupon_code ? Number(b.discount) : 0), b.scheduled_at || b.created_at)),
    payouts: paid.map((p) => ({ ...p, amount: Number(p.amount) })),
  });
}));

const reference = () => `PO-${Array.from(crypto.randomBytes(6), (b) => 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[b % 32]).join('')}`;

// The admin sent [amount] to the business from their own UPI app.
router.post('/vendor-pay/:id', handle(async (req, res) => {
  const id = requireUuid(req.params.id, 'Business');
  const amount = Number(req.body?.amount);
  if (!(amount > 0) || Math.abs(amount * 100 - Math.round(amount * 100)) > 1e-6) fail(400, 'Enter the amount you sent.');
  const upi = String(req.body?.upiId ?? '').trim().toLowerCase();
  if (!UPI_RE.test(upi)) fail(400, 'Enter the UPI ID you paid, for example name@okaxis.');
  const utr = String(req.body?.utr ?? '').replace(/\s+/g, '');
  if (!/^\d{12}$/.test(utr)) fail(400, 'Enter the 12 digit UTR of the transfer you made.');
  const used = check(await db.from('app_vendor_payouts').select('id').eq('utr', utr).limit(1));
  if (used.length) fail(409, 'This UTR was already used for another payout.');

  const ref = reference();
  const made = await db.rpc('app_vendor_request_payout', { p_vendor: id, p_amount: amount, p_upi: upi, p_reference: ref, p_min: 0 });
  if (made.error) {
    const m = made.error.message || '';
    if (m.includes('INSUFFICIENT_BALANCE')) fail(400, 'This is more than the business is owed.');
    if (m.includes('TOO_MANY_OPEN')) fail(409, 'This business has 3 withdrawals waiting below. Pay or reject those first.');
    if (m.includes('VENDOR_NOT_FOUND')) fail(404, 'Business not found.');
    check(made);
  }
  check(await db.rpc('app_vendor_resolve_payout', {
    p_payout: made.data, p_status: 'paid', p_utr: utr, p_note: cleanText(req.body?.note, 200),
  }));
  await audit(req, 'payout_paid', 'payout', made.data, { reference: ref, amount, upi, utr });
  const v = check(await db.from('app_vendors').select('wallet_balance').eq('id', id).single());
  res.status(201).json({ success: true, reference: ref, balance: Number(v.wallet_balance) });
}));

export default router;
