// Login with WhatsApp OTP, and logout.
import express from 'express';
import { db } from '../config/supabase.js';
import { check, fail, handle, HttpError } from '../lib/http.js';
import {
  cleanText, isUuid, money, newReference, paging, requireUuid, searchTerm, TARGET_TABLES,
} from '../lib/validate.js';
import { requireUser } from '../middleware/auth.js';
import { env } from '../config/env.js';
import { cleanPhone } from '../lib/validate.js';
import { createToken, hashOtp, TOKEN_TTL_SECONDS } from '../lib/token.js';
import { publicUser } from '../lib/users.js';
import { otpSendLimiter, otpVerifyLimiter } from '../middleware/rateLimits.js';
import { notify } from '../services/notify.js';
import { sendOtp } from '../services/whatsapp.js';
import { failSend, newOtpCode, otpIssueLimits, otpCheckLimits, isTestPhone } from '../lib/otp.js';
import { verifyPassword } from '../lib/password.js';
import { accountDeleted, purgeExpired, recoverAccount, signupWhileDeleted } from '../lib/deletion.js';

const OTP_TTL_SECONDS = 5 * 60;

const router = express.Router();


// purpose 'login': only for a number that has an account (a deleted
// account must be created again with Sign up first). purpose 'signup':
// only for a new number. No purpose (older app versions): either.
function otpPurpose(body) {
  const p = body?.purpose;
  return p === 'login' || p === 'signup' ? p : null;
}
function noAccount(message = 'No Passwala account uses this number. Please create an account first.') {
  const err = new HttpError(404, message);
  err.code = 'NO_ACCOUNT'; return err;
}
function emailExists() {
  const err = new HttpError(409, 'This email is already registered with another account. Please log in, or use a different email.');
  err.code = 'EMAIL_EXISTS'; return err;
}
function accountExists() {
  const err = new HttpError(409, 'An account with this number already exists. Please log in.');
  err.code = 'ACCOUNT_EXISTS'; return err;
}
async function checkPurpose(phone, purpose, email) {
  await purgeExpired(); // a number is free again 24 hours after its account was deleted
  if (!purpose) return;
  const user = check(await db.from('app_users').select('*').eq('phone', phone).maybeSingle());
  if (purpose === 'login' && !user) throw noAccount();
  if (purpose === 'signup' && user) throw user.deleted_at ? signupWhileDeleted(user) : accountExists();
  // Sign up with an email: refuse before any OTP is sent if the email is taken.
  if (purpose === 'signup' && email) {
    const owner = check(await db.from('app_users').select('id').eq('email', email).maybeSingle());
    if (owner) throw emailExists();
  }
}

// Optional email sent with sign up. Stored lower-case, as the rest of the app does.
function signupEmail(body) {
  const raw = cleanText(body?.email, 120);
  if (!raw) return null;
  const email = raw.toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) fail(400, 'Enter a valid email address.');
  return email;
}

router.post('/auth/send-otp', otpSendLimiter, handle(async (req, res) => {
  const phone = cleanPhone(req.body?.phone);
  if (!phone) fail(400, 'Enter a valid 10 digit mobile number.');
  await checkPurpose(phone, otpPurpose(req.body), signupEmail(req.body));

  const code = await newOtpCode(phone);
  const { data: status, error } = await db.rpc('app_otp_issue', {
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
    console.error('APK send-otp provider error:', err.message);
    // Drop the unsent code and let the user retry at once.
    await db.from('app_otp_codes').update({ code_hash: null, last_sent_at: new Date(0).toISOString() }).eq('phone', phone);
    failSend(phone, err);
  }

  const payload = { success: true, provider: result.provider, expiresInSeconds: OTP_TTL_SECONDS };
  // Only for local testing with no WhatsApp provider configured.
  if (result.provider === 'mock' && !env.isProduction) payload.otp = code;
  res.json(payload);
}));

router.post('/auth/verify-otp', otpVerifyLimiter, handle(async (req, res) => {
  const phone = cleanPhone(req.body?.phone);
  const code = String(req.body?.otp ?? '').trim();
  if (!phone || !/^\d{6}$/.test(code)) fail(400, 'Enter the 6 digit OTP.');
  // Before the OTP is used up, so the user can still sign up with it.
  const purpose = otpPurpose(req.body);
  await checkPurpose(phone, purpose);
  // Deleted less than 24 hours ago: the app asks "Recover?" and sends the same
  // OTP again with recover: true.
  const recover = req.body?.recover === true;
  const closed = check(await db.from('app_users').select('*').eq('phone', phone).maybeSingle());
  if (closed?.deleted_at && closed.is_active && !recover) throw accountDeleted(closed);

  const { data: status, error } = await db.rpc('app_otp_check', {
    p_phone: phone, p_hash: hashOtp(phone, code),
    ...otpCheckLimits(phone),
  });
  check({ error });
  if (status === 'NO_CODE') fail(400, 'No OTP found. Please request a new one.');
  if (status === 'EXPIRED') fail(400, 'OTP expired. Please request a new one.');
  if (status === 'LOCKED') fail(429, `Too many wrong OTPs. Please try again after 24 hours.`);
  if (status !== 'OK') fail(400, 'Incorrect OTP. Please try again.');

  let user = check(await db.from('app_users').select('*').eq('phone', phone).maybeSingle());
  const isNewUser = !user;
  if (purpose === 'login' && !user) throw noAccount();
  if (purpose === 'signup' && user) throw accountExists();
  if (user && !user.is_active) fail(403, 'This account has been deactivated.');
  if (user?.deleted_at) {
    if (!recover) throw accountDeleted(user);
    user = await recoverAccount(user);
  }
  const deviceId = user ? await claimDevice(req, user) : deviceIdOf(req);

  const fullName = cleanText(req.body?.fullName, 80);
  if (!user) {
    user = check(await db.from('app_users')
      .insert({ phone, full_name: fullName || `Passwala User ${phone.slice(-4)}`, last_login_at: new Date().toISOString() })
      .select('*').single());
    await notify(user.id, 'Welcome to Passwala', 'Your account is ready. Explore shops, services and events near you.', 'general');
  } else {
    const patch = { last_login_at: new Date().toISOString() };
    if (fullName && /^Passwala User \d{4}$/.test(user.full_name || '')) patch.full_name = fullName;
    user = check(await db.from('app_users').update(patch).eq('id', user.id).select('*').single());
  }

  const session = check(await db.from('app_sessions').insert({
    user_id: user.id,
    device: cleanText(req.get('user-agent'), 200),
    device_id: deviceId,
    expires_at: new Date(Date.now() + TOKEN_TTL_SECONDS * 1000).toISOString(),
  }).select('id').single());

  res.json({ success: true, isNewUser, token: createToken(user.id, session.id), user: publicUser(user) });
}));

// One phone per account at a time. The app sends a stable X-Device-Id.
// Logging in (with a correct OTP or password, which proves it is the owner)
// on a new phone logs every other phone out. Before, the old phone had to log
// out first, which is impossible after the app was deleted or the phone lost:
// and the confirm-and-retry used up the OTP, so the login could never finish.
function deviceIdOf(req) {
  const id = cleanText(req.get('x-device-id'), 80);
  return id && /^[A-Za-z0-9_-]+$/.test(id) ? id : null; // safe to use in a filter
}

async function claimDevice(req, user) {
  const deviceId = deviceIdOf(req);
  if (!deviceId) return null; // older app builds send no id
  if (isTestPhone(user.phone)) return deviceId; // no one-phone rule for this number
  check(await db.from('app_sessions').update({ revoked_at: new Date().toISOString() })
    .eq('user_id', user.id).is('revoked_at', null)
    .or(`device_id.is.null,device_id.neq.${deviceId}`));
  return deviceId;
}

// Log out this device.
const PASSWORD_MAX_ATTEMPTS = 3;
const PASSWORD_LOCK_MINUTES = 24 * 60; // one day

async function startSession(req, user) {
  const deviceId = await claimDevice(req, user);
  const session = check(await db.from('app_sessions').insert({
    user_id: user.id,
    device: cleanText(req.get('user-agent'), 200),
    device_id: deviceId,
    expires_at: new Date(Date.now() + TOKEN_TTL_SECONDS * 1000).toISOString(),
  }).select('id').single());
  return createToken(user.id, session.id);
}

// Email + password. Works only for an existing account that has set a
// password (Profile → Set Password, after logging in with WhatsApp OTP).
router.post('/auth/login-email', otpVerifyLimiter, handle(async (req, res) => {
  const email = cleanText(req.body?.email, 120)?.toLowerCase();
  const password = typeof req.body?.password === 'string' ? req.body.password : '';
  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) fail(400, 'Enter a valid email address.');
  if (!password) fail(400, 'Enter your password.');

  await purgeExpired();
  let user = check(await db.from('app_users').select('*').eq('email', email).maybeSingle());
  if (!user) fail(404, 'No Passwala account uses this email. Please create an account first.');
  if (!user.is_active) fail(403, 'This account has been deactivated.');
  if (!user.email_verified_at) {
    fail(400, 'This email is not verified yet. Log in with WhatsApp OTP and verify it in Profile.');
  }
  if (!user.password_hash) {
    fail(400, 'This account has no password yet. Log in with WhatsApp OTP, then set one in Profile → Set Password.');
  }
  if (!isTestPhone(user.phone) && user.password_locked_until && new Date(user.password_locked_until) > new Date()) {
    fail(429, `Too many wrong passwords. Try again after 24 hours, or log in with WhatsApp OTP.`);
  }

  const ok = await verifyPassword(password.slice(0, 72), user.password_hash);
  const { data: status, error } = await db.rpc('app_password_attempt', {
    p_user_id: user.id, p_ok: ok, p_max_attempts: isTestPhone(user.phone) ? 100000 : PASSWORD_MAX_ATTEMPTS, p_lock_minutes: isTestPhone(user.phone) ? 0 : PASSWORD_LOCK_MINUTES,
  });
  check({ error });
  if (status === 'LOCKED') {
    fail(429, `Too many wrong passwords. Try again after 24 hours, or log in with WhatsApp OTP.`);
  }
  if (status !== 'OK') fail(401, 'Incorrect password.');
  if (user.deleted_at) {
    if (req.body?.recover !== true) throw accountDeleted(user);
    user = await recoverAccount(user);
  }

  res.json({ success: true, isNewUser: false, token: await startSession(req, user), user: publicUser(user) });
}));

// Google login. The app sends the idToken Google gave it; Google itself checks
// the token (signature, expiry) and we make sure it was issued for OUR app and
// that the email is verified. Then: existing account with that email = log in.
// No account: purpose 'login' answers NO_ACCOUNT (a deleted account must be
// created again with Sign up); 'signup', or no purpose (older app versions),
// creates one.
async function verifyGoogleToken(idToken) {
  if (!env.googleClientIds.length) fail(503, 'Google login is not set up yet.');
  let info;
  try {
    const r = await fetch(`https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`);
    if (!r.ok) fail(401, 'Google sign-in failed. Please try again.');
    info = await r.json();
  } catch (e) {
    if (e instanceof HttpError) throw e;
    fail(502, 'Could not reach Google. Please try again.');
  }
  const issOk = info.iss === 'accounts.google.com' || info.iss === 'https://accounts.google.com';
  const verified = info.email_verified === true || info.email_verified === 'true';
  if (!issOk || !env.googleClientIds.includes(info.aud) || !info.email || !verified) {
    fail(401, 'Google sign-in failed. Please try again.');
  }
  return { email: String(info.email).toLowerCase(), name: cleanText(info.name, 80), picture: cleanText(info.picture, 500) };
}

router.post('/auth/google', otpVerifyLimiter, handle(async (req, res) => {
  const idToken = typeof req.body?.idToken === 'string' ? req.body.idToken : '';
  if (!idToken || idToken.length > 4096) fail(400, 'Google sign-in failed. Please try again.');
  const g = await verifyGoogleToken(idToken);

  await purgeExpired();
  let user = check(await db.from('app_users').select('*').eq('email', g.email).maybeSingle());
  const isNewUser = !user;
  // Only the Create Account page ('signup') may make a new account.
  if (!user && otpPurpose(req.body) !== 'signup') {
    throw noAccount('No Passwala account uses this Google email. Please create an account first.');
  }
  if (user && !user.is_active) fail(403, 'This account has been deactivated.');
  if (user?.deleted_at) {
    if (req.body?.recover !== true) throw accountDeleted(user);
    user = await recoverAccount(user);
  }
  const now = new Date().toISOString();
  if (!user) {
    user = check(await db.from('app_users')
      .insert({
        email: g.email,
        email_verified_at: now,
        full_name: g.name || g.email.split('@')[0],
        avatar_url: g.picture || null,
        last_login_at: now,
      })
      .select('*').single());
    await notify(user.id, 'Welcome to Passwala', 'Your account is ready. Explore shops, services and events near you.', 'general');
  } else {
    const patch = { last_login_at: now };
    if (!user.email_verified_at) patch.email_verified_at = now; // Google verified it
    if (!user.avatar_url && g.picture) patch.avatar_url = g.picture;
    user = check(await db.from('app_users').update(patch).eq('id', user.id).select('*').single());
  }

  res.json({ success: true, isNewUser, token: await startSession(req, user), user: publicUser(user) });
}));

router.post('/auth/logout', requireUser, handle(async (req, res) => {
  check(await db.from('app_sessions').update({ revoked_at: new Date().toISOString() }).eq('id', req.sessionId));
  res.json({ success: true });
}));

// Log out every device (for a lost or stolen phone).
router.post('/auth/logout-all', requireUser, handle(async (req, res) => {
  check(await db.from('app_sessions').update({ revoked_at: new Date().toISOString() })
    .eq('user_id', req.user.id).is('revoked_at', null));
  res.json({ success: true });
}));

export default router;
