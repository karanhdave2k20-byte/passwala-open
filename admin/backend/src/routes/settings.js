// Owner-only settings: who gets the login code and alerts, and the WhatsApp
// API used by all three servers (customer, vendor and admin).
import express from 'express';
import { check, fail, handle } from '../lib/http.js';
import { loginCodeActive, readSetting, securitySettings, writeSetting } from '../lib/settings.js';
import { env } from '../config/env.js';
import { confirmPassword, requireOwner } from '../middleware/auth.js';
import { alertOwner } from '../services/alerts.js';
import { audit } from '../services/audit.js';
import {
  WHATSAPP_PROVIDERS, clearWhatsappCache, sendWhatsAppMessage, sendWithSettings, whatsappConfig,
} from '../services/whatsapp.js';
import { db } from '../config/supabase.js';

const router = express.Router();
router.use('/settings', requireOwner);

const MAX_PHONES = 5;
const isSecret = (key) => /KEY|TOKEN|SID|AUTH/.test(key);
const hint = (value) => (value.length > 4 ? `••••${value.slice(-4)}` : '••••');

function phoneList(raw, label) {
  if (!Array.isArray(raw)) fail(400, `${label}: send a list of numbers.`);
  const out = [];
  for (const item of raw) {
    const p = String(item ?? '').replace(/\D/g, '').replace(/^91(?=\d{10}$)/, '');
    if (!/^[6-9]\d{9}$/.test(p)) fail(400, `${label}: "${item}" is not a valid 10 digit mobile number.`);
    if (!out.includes(p)) out.push(p);
  }
  if (out.length > MAX_PHONES) fail(400, `${label}: at most ${MAX_PHONES} numbers.`);
  return out;
}

async function whatsappView() {
  const saved = (await readSetting('whatsapp')).value;
  const current = await whatsappConfig();
  const envProvider = (process.env.WHATSAPP_PROVIDER || 'mock').toLowerCase().trim();
  const fields = {};
  for (const keys of Object.values(WHATSAPP_PROVIDERS)) {
    for (const key of keys) {
      const value = saved?.keys?.[key] || '';
      fields[key] = {
        saved: Boolean(value),
        // Secrets never go back to the browser in full.
        value: value && !isSecret(key) ? value : '',
        hint: value && isSecret(key) ? hint(value) : '',
        secret: isSecret(key),
        inServerSettings: Boolean(process.env[key]),
      };
    }
  }
  return {
    provider: current.provider,
    source: current.source, // 'admin' = saved here, 'env' = Render settings
    savedProvider: saved?.provider ?? null,
    envProvider,
    providers: WHATSAPP_PROVIDERS,
    fields,
  };
}

router.get('/settings', handle(async (req, res) => {
  const security = await securitySettings();
  const whatsapp = await whatsappView();
  res.json({
    success: true,
    ready: security.ready,
    security: {
      otpPhones: security.otpPhones,
      alertPhones: security.alertPhones,
      codeActive: loginCodeActive(security, whatsapp.provider, env.isProduction),
    },
    whatsapp,
    payments: await paymentsView(),
    autoApprove: await autoView(),
  });
}));

// ------------------------------------------------------------ Passwala Pay (own UPI)
const UPI_ID_RE = /^[a-z0-9._-]{2,64}@[a-z][a-z0-9]{1,30}$/i;

async function paymentsView() {
  const s = await readSetting('payments');
  const saved = s.value?.upiId ? s.value : null;
  return {
    upiId: saved?.upiId ?? '', upiName: saved?.upiName ?? 'Passwala',
    updatedAt: saved ? s.updatedAt : null, updatedBy: saved ? s.updatedBy : null,
  };
}

// Every customer payment goes to this UPI ID, so a change needs the owner's password.
router.put('/settings/payments', handle(async (req, res) => {
  const upiId = String(req.body?.upiId ?? '').trim().toLowerCase();
  const upiName = String(req.body?.upiName ?? '').replace(/\s+/g, ' ').trim() || 'Passwala';
  if (!UPI_ID_RE.test(upiId)) fail(400, 'Enter a valid UPI ID, for example yourname@okaxis.');
  if (upiName.length > 50) fail(400, 'The name can have at most 50 letters.');
  await confirmPassword(req, req.body?.password);
  const before = await paymentsView();
  await writeSetting('payments', { upiId, upiName }, req.admin.email);
  await audit(req, 'update_upi_id', 'settings', 'payments', { from: before.upiId || null, to: upiId, name: upiId });
  alertOwner(`Passwala Admin: ${req.admin.email} changed the UPI ID that gets all payments to ${upiId}. Not you? Change it back now.`);
  res.json({ success: true, payments: await paymentsView() });
}));

// Accept a payment as soon as the customer sends the UTR (see the customer
// backend, payments/auto-approve.js, which has the same defaults).
async function autoView() {
  const s = await readSetting('auto_approve');
  const column = await db.from('app_payments').select('review').limit(1);
  return { on: true, maxAmount: 2000, ...(s.value || {}), ready: !column.error };
}

router.put('/settings/auto-approve', handle(async (req, res) => {
  const { on } = req.body || {};
  const maxAmount = Number(req.body?.maxAmount);
  if (typeof on !== 'boolean') fail(400, 'Say if auto approve is on.');
  if (!(maxAmount >= 1 && maxAmount <= 50000)) fail(400, 'The largest amount must be between ₹1 and ₹50,000.');
  await confirmPassword(req, req.body?.password);
  await writeSetting('auto_approve', { on, maxAmount }, req.admin.email);
  await audit(req, 'update_auto_approve', 'settings', 'auto_approve', { on, maxAmount });
  res.json({ success: true, autoApprove: await autoView() });
}));

router.put('/settings/security', handle(async (req, res) => {
  const otpPhones = phoneList(req.body?.otpPhones, 'Login code numbers');
  const alertPhones = phoneList(req.body?.alertPhones, 'Alert numbers');
  await confirmPassword(req, req.body?.password);
  const before = await securitySettings();
  await writeSetting('admin_security', { otpPhones, alertPhones }, req.admin.email);
  await audit(req, 'update_login_security', 'settings', 'admin_security', { otpPhones: otpPhones.length, alertPhones: alertPhones.length });
  // The old numbers are told too, so a stolen session cannot do this quietly.
  alertOwner(`Passwala Admin: ${req.admin.email} changed the login code or alert numbers. Not you? Change the password now.`, [...before.otpPhones, ...before.alertPhones]);
  res.json({ success: true, security: { otpPhones, alertPhones } });
}));

/**
 * The server sends login codes to these addresses: only a real https site is
 * allowed (never this machine or a private network).
 */
function safeApiUrl(keys) {
  for (const [key, value] of Object.entries(keys)) {
    if (!key.endsWith('_URL') || !value) continue;
    let u;
    try { u = new URL(value); } catch { fail(400, 'The API URL is not a valid web address.'); }
    const host = u.hostname.toLowerCase();
    const privateHost = !host.includes('.') || host.endsWith('.local') || host.endsWith('.internal')
      || /^(127\.|10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2\d|3[01])\.|0\.|\[)/i.test(host);
    if (env.isProduction && (u.protocol !== 'https:' || privateHost)) fail(400, 'The API URL must be a public https address.');
  }
}

/** Keys for one provider from the request, keeping saved ones left blank. */
function mergeKeys(provider, given, savedKeys) {
  const keys = {};
  for (const key of WHATSAPP_PROVIDERS[provider]) {
    const v = given?.[key];
    if (typeof v === 'string' && v.trim()) {
      if (v.trim().length > 500) fail(400, `${key} is too long.`);
      keys[key] = v.trim();
    } else if (savedKeys?.[key]) {
      keys[key] = savedKeys[key];
    }
  }
  return keys;
}

router.put('/settings/whatsapp', handle(async (req, res) => {
  const provider = String(req.body?.provider ?? '').toLowerCase();
  if (!WHATSAPP_PROVIDERS[provider]) fail(400, 'Choose a WhatsApp provider.');
  const saved = (await readSetting('whatsapp')).value;
  const keys = mergeKeys(provider, req.body?.keys, saved?.provider === provider ? saved.keys : null);
  const missing = WHATSAPP_PROVIDERS[provider].filter((k) => !keys[k] && !process.env[k]);
  if (missing.length) fail(400, `Fill in ${missing.join(', ')}.`);
  safeApiUrl(keys);
  await confirmPassword(req, req.body?.password);
  await writeSetting('whatsapp', { provider, keys }, req.admin.email);
  clearWhatsappCache();
  await audit(req, 'update_whatsapp_api', 'settings', 'whatsapp', { provider });
  res.json({ success: true, whatsapp: await whatsappView() });
}));

// Back to the server (Render) settings.
router.delete('/settings/whatsapp', handle(async (req, res) => {
  await confirmPassword(req, req.body?.password);
  check(await db.from('app_settings').delete().eq('key', 'whatsapp'));
  clearWhatsappCache();
  await audit(req, 'reset_whatsapp_api', 'settings', 'whatsapp');
  res.json({ success: true, whatsapp: await whatsappView() });
}));

// Sends a test message, with the saved settings or with the ones on screen.
router.post('/settings/whatsapp/test', handle(async (req, res) => {
  const [phone] = phoneList([req.body?.phone], 'Test number');
  if (!phone) fail(400, 'Enter a mobile number for the test.');
  const text = `Passwala test message: the WhatsApp API works (${new Date().toLocaleString('en-IN', { timeZone: 'Asia/Kolkata', timeStyle: 'short', dateStyle: 'medium' })}).`;
  const provider = req.body?.provider ? String(req.body.provider).toLowerCase() : null;
  let sent;
  try {
    if (provider) {
      if (!WHATSAPP_PROVIDERS[provider]) fail(400, 'Choose a WhatsApp provider.');
      const saved = (await readSetting('whatsapp')).value;
      const keys = mergeKeys(provider, req.body?.keys, saved?.provider === provider ? saved.keys : null);
      safeApiUrl(keys);
      sent = await sendWithSettings(provider, keys, phone, text);
    } else {
      sent = await sendWhatsAppMessage(phone, text);
    }
  } catch (err) {
    if (err.status) throw err;
    fail(502, `Not sent: ${String(err.message).slice(0, 240)}`);
  }
  if (sent.provider === 'mock' && process.env.NODE_ENV === 'production') {
    fail(400, 'Mock sends nothing. Choose a real provider.');
  }
  res.json({ success: true, provider: sent.provider });
}));

export default router;
