// Vendor login and sign-up with WhatsApp OTP, email + password, logout.
//
// Create account:  POST /auth/send-otp {phone, purpose:"register"}
//                  POST /auth/verify-otp {phone, otp, registration:{...}}
// Login:           POST /auth/send-otp {phone}            (purpose "login")
//                  POST /auth/verify-otp {phone, otp}
import express from 'express';
import { db } from '../config/supabase.js';
import { env } from '../config/env.js';
import { check, fail, handle, HttpError } from '../lib/http.js';
import { cleanPhone, cleanText } from '../lib/validate.js';
import {
  aadhaar, businessName, optionalEmail, optionalGst, optionalLicence, isMissingColumn, personName, vendorAddress, vendorType, vehicleType, vehicleNumber, drivingLicence, bankDetails,
} from '../lib/ids.js';
import { createToken, hashOtp, TOKEN_TTL_SECONDS } from '../lib/token.js';
import { verifyPassword } from '../lib/password.js';
import { publicVendor } from '../lib/vendors.js';
import { otpSendLimiter, otpVerifyLimiter } from '../middleware/rateLimits.js';
import { requireVendor } from '../middleware/auth.js';
import { sendOtp } from '../services/whatsapp.js';
import { failSend, newOtpCode, otpIssueLimits, otpCheckLimits, isTestPhone } from '../lib/otp.js';
import { alertAdminsOfSubmission } from '../services/admin-alerts.js';
import { sealAccount } from '../lib/bank-crypto.js';
import { accountDeleted, purgeExpired, recoverAccount, signupWhileDeleted } from '../lib/deletion.js';

const OTP_TTL_SECONDS = 5 * 60;
const PASSWORD_MAX_ATTEMPTS = 3;
const PASSWORD_LOCK_MINUTES = 24 * 60; // one day

const router = express.Router();


const findByPhone = async (phone) => {
  await purgeExpired(); // a number is free again 24 hours after its account was deleted
  return check(await db.from('app_vendors').select('*').eq('phone', phone).is('owner_id', null).maybeSingle());
};

/** Checks every sign-up field; returns the row to insert (without phone). */
async function readRegistration(raw) {
  const r = raw && typeof raw === 'object' ? raw : fail(400, 'Fill in your details to create an account.');
  const type = vendorType(r.vendorType);
  const name = personName(r.fullName ?? r.ownerName);
  const row = {
    full_name: name,
    // A rider has no shop: the rider's own name is the account name.
    business_name: type === 'rider' ? name : businessName(r.businessName),
    vendor_type: type,
    email: optionalEmail(r.email),
    gst_number: type === 'rider' ? null : optionalGst(r.gstNumber),
    licence_number: type === 'rider' ? drivingLicence(r.licenceNumber) : optionalLicence(r.licenceNumber),
    aadhaar_last4: aadhaar(r.aadhaarNumber).slice(-4), // the full number is never stored
    ...vendorAddress(r.address ?? r),
  };
  if (type === 'rider') {
    row.vehicle_type = vehicleType(r.vehicleType);
    row.vehicle_number = vehicleNumber(r.vehicleNumber);
    const bank = bankDetails(r.bank);
    Object.assign(row, {
      bank_holder: bank.holder, bank_name: bank.bankName, bank_account_enc: sealAccount(bank.account),
      bank_account_last4: bank.account.slice(-4), bank_ifsc: bank.ifsc, bank_upi: bank.upi,
    });
    // A rider gives every detail now, so the account goes straight to Passwala
    // for checking (admin approves it, or it opens after the waiting time).
    row.submitted_at = new Date().toISOString();
  }
  if (r.acceptedTerms !== true) fail(400, 'Please accept the terms to create an account.');
  if (row.email) {
    const taken = check(await db.from('app_vendors').select('id').eq('email', row.email).is('owner_id', null).maybeSingle());
    if (taken) fail(409, 'This email is already used by another business account.');
  }
  return row;
}

// One phone per business account at a time (same rule as the customer app).
// Logging in with a correct OTP / password on a new phone logs the other phones
// out: the owner is proven, and an old phone may be gone (app deleted, lost).
async function claimDevice(req, vendor) {
  const id = cleanText(req.get('x-device-id'), 80);
  const deviceId = id && /^[A-Za-z0-9_-]+$/.test(id) ? id : null; // safe to use in a filter
  if (!deviceId) return null; // older app builds send no id
  if (isTestPhone(vendor.phone)) return deviceId; // no one-phone rule for this number
  check(await db.from('app_vendor_sessions').update({ revoked_at: new Date().toISOString() })
    .eq('vendor_id', vendor.id).is('revoked_at', null)
    .or(`device_id.is.null,device_id.neq.${deviceId}`));
  return deviceId;
}

async function startSession(req, vendor) {
  const deviceId = await claimDevice(req, vendor);
  const session = check(await db.from('app_vendor_sessions').insert({
    vendor_id: vendor.id,
    device: cleanText(req.get('user-agent'), 200),
    device_id: deviceId,
    expires_at: new Date(Date.now() + TOKEN_TTL_SECONDS * 1000).toISOString(),
  }).select('id').single());
  return createToken(vendor.id, session.id);
}

router.post('/auth/send-otp', otpSendLimiter, handle(async (req, res) => {
  const phone = cleanPhone(req.body?.phone);
  if (!phone) fail(400, 'Enter a valid 10 digit mobile number.');
  const purpose = req.body?.purpose === 'register' ? 'register' : 'login';

  // Say it now, before an OTP is spent on a flow that cannot finish.
  const existing = await findByPhone(phone);
  if (purpose === 'login' && !existing) fail(404, 'No business account uses this number. Please create an account first.');
  // The kind picked on the first screen (shop, service, event, rider): say now
  // when this number has no such account, instead of after the OTP.
  const wanted = ['shop', 'service', 'event', 'rider'].includes(req.body?.vendorType) ? req.body.vendorType : null;
  if (purpose === 'login' && existing && wanted && existing.vendor_type !== wanted) {
    const others = check(await db.from('app_vendors').select('vendor_type').eq('owner_id', existing.id));
    if (!others.some((o) => o.vendor_type === wanted)) {
      const name = { shop: 'Shop', service: 'Services', event: 'Events', rider: 'Rider' };
      fail(404, `No ${name[wanted]} account uses this number. It has a ${name[existing.vendor_type] ?? 'business'} account. Go back and pick ${name[existing.vendor_type] ?? 'it'}, or create a ${name[wanted]} account.`);
    }
  }
  if (purpose === 'register' && existing?.deleted_at) throw signupWhileDeleted(existing);
  if (purpose === 'register' && existing) fail(409, 'This number already has a business account. Please log in.');
  if (existing && existing.status !== 'active') fail(403, 'This business account is suspended. Please contact Passwala support.');
  // Sign-up details are checked before the OTP goes out, so a typo does not waste it.
  if (purpose === 'register' && req.body?.registration) await readRegistration(req.body.registration);

  const code = await newOtpCode(phone);
  const { data: status, error } = await db.rpc('app_vendor_otp_issue', {
    p_phone: phone, p_hash: hashOtp(phone, code), p_ttl_seconds: OTP_TTL_SECONDS,
    ...otpIssueLimits(phone),
  });
  check({ error });
  if (status === 'WAIT') fail(429, 'Please wait a minute before asking for a new OTP.');
  if (status === 'HOURLY_LIMIT') fail(429, 'Too many OTPs for this number. Please try again after an hour.');
  if (status === 'LOCKED') fail(429, `Too many wrong OTPs. Please try again after 24 hours.`);

  let result;
  try {
    result = await sendOtp(phone, code);
  } catch (err) {
    console.error('vendor send-otp provider error:', err.message);
    await db.from('app_vendor_otp_codes').update({ code_hash: null, last_sent_at: new Date(0).toISOString() }).eq('phone', phone);
    failSend(phone, err);
  }

  const payload = { success: true, provider: result.provider, expiresInSeconds: OTP_TTL_SECONDS };
  if (result.provider === 'mock' && !env.isProduction) payload.otp = code; // local testing only
  res.json(payload);
}));

router.post('/auth/verify-otp', otpVerifyLimiter, handle(async (req, res) => {
  const phone = cleanPhone(req.body?.phone);
  const code = String(req.body?.otp ?? '').trim();
  if (!phone || !/^\d{6}$/.test(code)) fail(400, 'Enter the 6 digit OTP.');

  const registering = req.body?.registration != null;
  let vendor = await findByPhone(phone);
  if (registering && vendor?.deleted_at) throw signupWhileDeleted(vendor);
  if (registering && vendor) fail(409, 'This number already has a business account. Please log in.');
  if (!registering && !vendor) fail(404, 'No business account uses this number. Please create an account first.');
  if (vendor && vendor.status !== 'active') fail(403, 'This business account is suspended. Please contact Passwala support.');
  // Deleted less than 24 hours ago: the app asks "Recover?" and sends the same
  // OTP again with recover: true.
  if (vendor?.deleted_at && req.body?.recover !== true) throw accountDeleted(vendor);
  // Checked before the OTP is used up, so a mistake in the form keeps the OTP valid.
  const newRow = registering ? await readRegistration(req.body.registration) : null;

  const { data: status, error } = await db.rpc('app_vendor_otp_check', {
    p_phone: phone, p_hash: hashOtp(phone, code),
    ...otpCheckLimits(phone),
  });
  check({ error });
  if (status === 'NO_CODE') fail(400, 'No OTP found. Please request a new one.');
  if (status === 'EXPIRED') fail(400, 'OTP expired. Please request a new one.');
  if (status === 'LOCKED') fail(429, `Too many wrong OTPs. Please try again after 24 hours.`);
  if (status !== 'OK') fail(400, 'Incorrect OTP. Please try again.');

  if (newRow) {
    const row = { ...newRow, phone, last_login_at: new Date().toISOString() };
    let { data, error: insertError } = await db.from('app_vendors').insert(row).select('*').single();
    if (isMissingColumn(insertError)) {
      // The address columns are not in this database yet (vendor_database.sql
      // not re-run): create the account without the address.
      const { address_line: _a, city: _c, state: _s, pincode: _p, ...rest } = row;
      ({ data, error: insertError } = await db.from('app_vendors').insert(rest).select('*').single());
    }
    if (isMissingColumn(insertError) || insertError?.code === '23514') {
      if (row.vendor_type === 'rider') fail(503, 'Rider accounts are not available yet. Please try again later.');
    }
    if (insertError?.code === '23505') fail(409, 'This number or email already has a business account. Please log in.');
    vendor = check({ data, error: insertError });
    if (vendor.vendor_type === 'rider') alertAdminsOfSubmission(vendor);
  } else {
    if (vendor.deleted_at) vendor = await recoverAccount(vendor);
    vendor = check(await db.from('app_vendors').update({ last_login_at: new Date().toISOString() })
      .eq('id', vendor.id).select('*').single());
  }

  res.json({ success: true, isNewVendor: Boolean(newRow), token: await startSession(req, vendor), vendor: publicVendor(vendor) });
}));

// Email + password: only for an account that has verified its email and set a password.
router.post('/auth/login-email', otpVerifyLimiter, handle(async (req, res) => {
  const email = cleanText(req.body?.email, 120)?.toLowerCase();
  const password = typeof req.body?.password === 'string' ? req.body.password : '';
  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) fail(400, 'Enter a valid email address.');
  if (!password) fail(400, 'Enter your password.');

  await purgeExpired();
  let vendor = check(await db.from('app_vendors').select('*').eq('email', email).is('owner_id', null).maybeSingle());
  if (!vendor) fail(404, 'No business account uses this email. Log in with your mobile number.');
  if (vendor.status !== 'active') fail(403, 'This business account is suspended. Please contact Passwala support.');
  if (!vendor.email_verified_at) fail(400, 'This email is not verified yet. Log in with your mobile number and verify it in Account.');
  if (!vendor.password_hash) fail(400, 'No password set yet. Log in with your mobile number, then set one in Account.');
  if (!isTestPhone(vendor.phone) && vendor.password_locked_until && new Date(vendor.password_locked_until) > new Date()) {
    fail(429, `Too many wrong passwords. Try again after 24 hours, or log in with your mobile number.`);
  }

  const ok = await verifyPassword(password.slice(0, 72), vendor.password_hash);
  const { data: status, error } = await db.rpc('app_vendor_password_attempt', {
    p_vendor_id: vendor.id, p_ok: ok, p_max_attempts: isTestPhone(vendor.phone) ? 100000 : PASSWORD_MAX_ATTEMPTS, p_lock_minutes: isTestPhone(vendor.phone) ? 0 : PASSWORD_LOCK_MINUTES,
  });
  check({ error });
  if (status === 'LOCKED') {
    fail(429, `Too many wrong passwords. Try again after 24 hours, or log in with your mobile number.`);
  }
  if (status !== 'OK') fail(401, 'Incorrect password.');
  if (vendor.deleted_at) {
    if (req.body?.recover !== true) throw accountDeleted(vendor);
    vendor = await recoverAccount(vendor);
  }

  res.json({ success: true, isNewVendor: false, token: await startSession(req, vendor), vendor: publicVendor(vendor) });
}));

router.post('/auth/logout', requireVendor, handle(async (req, res) => {
  check(await db.from('app_vendor_sessions').update({ revoked_at: new Date().toISOString() }).eq('id', req.sessionId));
  res.json({ success: true });
}));

router.post('/auth/logout-all', requireVendor, handle(async (req, res) => {
  check(await db.from('app_vendor_sessions').update({ revoked_at: new Date().toISOString() })
    .eq('vendor_id', req.vendor.id).is('revoked_at', null));
  res.json({ success: true });
}));

export default router;
