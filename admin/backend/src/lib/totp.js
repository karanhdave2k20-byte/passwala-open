// Login codes from an authenticator app (Google Authenticator, Microsoft
// Authenticator...): RFC 6238, 6 digits, 30 seconds. Nothing is sent, so they
// work when WhatsApp is down. The secret is saved encrypted in app_settings.
import crypto from 'crypto';
import { env } from '../config/env.js';
import { db } from '../config/supabase.js';
import { check } from './http.js';
import { readSetting, writeSetting } from './settings.js';

const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
const STEP = 30;
const settingKey = (adminId) => `totp:${adminId}`;
const sealKey = () => crypto.createHmac('sha256', env.jwtSecret).update('admin-totp-secret').digest();

/** 160 random bits as 32 base32 letters. */
export function newSecret() {
  let bits = '';
  for (const b of crypto.randomBytes(20)) bits += b.toString(2).padStart(8, '0');
  return bits.match(/.{5}/g).map((x) => ALPHABET[parseInt(x, 2)]).join('');
}

export function codeAt(secret, step) {
  const bits = [...secret].map((c) => ALPHABET.indexOf(c).toString(2).padStart(5, '0')).join('');
  const key = Buffer.from(bits.match(/.{8}/g).map((x) => parseInt(x, 2)));
  const msg = Buffer.alloc(8);
  msg.writeBigUInt64BE(BigInt(step));
  const mac = crypto.createHmac('sha1', key).update(msg).digest();
  const at = mac[mac.length - 1] & 15;
  return String((mac.readUInt32BE(at) & 0x7fffffff) % 1_000_000).padStart(6, '0');
}

/** The time step [code] belongs to (now, or one step either side), or null. */
export function matchStep(secret, code, afterStep = 0, now = Date.now()) {
  const current = Math.floor(now / 1000 / STEP);
  let found = null;
  for (const step of [current - 1, current, current + 1]) {
    const same = crypto.timingSafeEqual(Buffer.from(codeAt(secret, step)), Buffer.from(String(code).padStart(6, '0').slice(0, 6)));
    if (same && step > afterStep) found = step;
  }
  return found;
}

function seal(text) {
  const iv = crypto.randomBytes(12);
  const c = crypto.createCipheriv('aes-256-gcm', sealKey(), iv);
  const data = Buffer.concat([c.update(text, 'utf8'), c.final()]);
  return [iv, c.getAuthTag(), data].map((b) => b.toString('base64')).join(':');
}

function open(sealed) {
  const [iv, tag, data] = String(sealed).split(':').map((x) => Buffer.from(x, 'base64'));
  const d = crypto.createDecipheriv('aes-256-gcm', sealKey(), iv);
  d.setAuthTag(tag);
  return Buffer.concat([d.update(data), d.final()]).toString('utf8');
}

export async function totpState(adminId) {
  const v = (await readSetting(settingKey(adminId))).value;
  return { on: Boolean(v?.secret), pending: Boolean(v?.pending) };
}

/** Makes a secret that starts to count only after a right code. */
export async function startTotp(admin) {
  const v = (await readSetting(settingKey(admin.id))).value || {};
  const secret = newSecret();
  await writeSetting(settingKey(admin.id), { ...v, pending: seal(secret) }, admin.email);
  return secret;
}

export async function confirmTotp(admin, code) {
  const v = (await readSetting(settingKey(admin.id))).value;
  if (!v?.pending) return false;
  const step = matchStep(open(v.pending), code);
  if (step === null) return false;
  await writeSetting(settingKey(admin.id), { secret: v.pending, lastStep: step }, admin.email);
  return true;
}

/** Checks a login code. Each code works once. */
export async function checkTotp(adminId, code) {
  const v = (await readSetting(settingKey(adminId))).value;
  if (!v?.secret) return false;
  const step = matchStep(open(v.secret), code, v.lastStep || 0);
  if (step === null) return false;
  await writeSetting(settingKey(adminId), { ...v, lastStep: step });
  return true;
}

export async function removeTotp(adminId) {
  check(await db.from('app_settings').delete().eq('key', settingKey(adminId)));
}
