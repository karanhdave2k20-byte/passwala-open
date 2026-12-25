// Aadhaar Secure QR check (no third party, works offline).
//
// The QR printed on Aadhaar letters, PVC cards, e-Aadhaar PDFs and shown in
// the mAadhaar app is signed by UIDAI. It holds one big decimal number:
//   number → bytes (big-endian) → gzip → fields split by byte 255, then the
//   photo, and at the very end a 256 byte RSA (SHA-256) signature over every
//   byte before it.
//   Fields: [version "V2"…] email/mobile flag, reference id (= last 4 Aadhaar
//   digits + time), name, date of birth, gender, then the address.
// The signature is checked against UIDAI's public certificate(s), which we
// keep ourselves (never a key from the QR): files in certs/uidai/ (.cer/.pem,
// from uidai.gov.in → Data and Downloads) or the UIDAI_QR_CERTS setting.
// Only the name, last 4 digits and a one-way fingerprint are used; the photo,
// address and date of birth are never stored.
import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import zlib from 'zlib';
import { fileURLToPath } from 'url';
import { fail } from './http.js';

const CERT_DIR = path.join(path.dirname(fileURLToPath(import.meta.url)), '../../certs/uidai');
const SIGNATURE_BYTES = 256;

/** Public keys from one or more PEM blocks (certificates or public keys) or DER bytes. */
function keysFrom(data) {
  const keys = [];
  const text = Buffer.isBuffer(data) ? data.toString('latin1') : String(data);
  const blocks = text.replace(/\\n/g, '\n')
    .match(/-----BEGIN (?:CERTIFICATE|PUBLIC KEY)-----[\s\S]+?-----END (?:CERTIFICATE|PUBLIC KEY)-----/g);
  const tryKey = (fn) => { try { keys.push(fn()); } catch { /* not a key */ } };
  if (blocks) {
    for (const b of blocks) {
      tryKey(() => (b.includes('CERTIFICATE') ? new crypto.X509Certificate(b).publicKey : crypto.createPublicKey(b)));
    }
  } else if (Buffer.isBuffer(data)) {
    tryKey(() => new crypto.X509Certificate(data).publicKey); // DER .cer
  }
  return keys;
}

let cached = null;
/** UIDAI keys the server trusts (read once). */
export function uidaiKeys() {
  if (cached) return cached;
  const keys = [];
  if (process.env.UIDAI_QR_CERTS) keys.push(...keysFrom(process.env.UIDAI_QR_CERTS));
  try {
    for (const f of fs.readdirSync(CERT_DIR)) {
      if (/\.(cer|crt|pem)$/i.test(f)) keys.push(...keysFrom(fs.readFileSync(path.join(CERT_DIR, f))));
    }
  } catch { /* no folder */ }
  cached = keys;
  return keys;
}
export const resetUidaiKeys = () => { cached = null; };

function bytesOf(digits) {
  let hex = BigInt(digits).toString(16);
  if (hex.length % 2) hex = `0${hex}`;
  return Buffer.from(hex, 'hex');
}

function unzip(buf) {
  for (const fn of [zlib.gunzipSync, zlib.inflateSync, zlib.inflateRawSync]) {
    try { return fn(buf); } catch { /* try the next */ }
  }
  return null;
}

/**
 * Reads and checks a scanned Secure QR. Returns
 * { name, last4, dob, gender, fingerprintText } or throws a 400 the vendor can act on.
 */
export function readSecureQr(raw) {
  const text = String(raw ?? '').trim();
  if (!text) fail(400, 'Scan the QR code on your Aadhaar.');
  if (/^</.test(text) || /PrintLetterBarcodeData/i.test(text)) {
    fail(400, 'This is an old Aadhaar QR without a UIDAI signature. Use the QR on an Aadhaar letter or PVC card printed after 2019, a new e-Aadhaar PDF, or the mAadhaar app.');
  }
  if (!/^\d{200,20000}$/.test(text)) fail(400, 'This is not an Aadhaar QR code.');

  const keys = uidaiKeys();
  if (!keys.length) fail(503, 'Aadhaar QR check is not set up yet. Please try again later.');

  const data = unzip(bytesOf(text));
  if (!data || data.length <= SIGNATURE_BYTES + 20) fail(400, 'This is not an Aadhaar QR code.');
  const signed = data.subarray(0, data.length - SIGNATURE_BYTES);
  const signature = data.subarray(data.length - SIGNATURE_BYTES);
  const genuine = keys.some((k) => {
    try { return crypto.verify('sha256', signed, k, signature); } catch { return false; }
  });
  if (!genuine) fail(400, 'This QR is not signed by UIDAI. Scan the QR printed on your real Aadhaar.');

  // The text fields come first; the photo after them may contain byte 255 too.
  const fields = [];
  let start = 0;
  for (let i = 0; i < signed.length && fields.length < 20; i++) {
    if (signed[i] === 255) { fields.push(signed.subarray(start, i).toString('utf8')); start = i + 1; }
  }
  const at = /^V\d+$/.test(fields[0] || '') ? 1 : 0; // V2+ start with the version
  const ref = fields[at + 1] || '';
  const name = (fields[at + 2] || '').trim().replace(/\s+/g, ' ');
  const dob = (fields[at + 3] || '').trim();
  const gender = (fields[at + 4] || '').trim();
  if (!/^\d{4}/.test(ref) || !name) fail(400, 'Could not read this Aadhaar QR. Please scan it again.');
  const last4 = ref.slice(0, 4);
  return { name, last4, dob, gender, fingerprintText: `${last4}|${dob}|${normName(name)}` };
}

const normName = (s) => String(s || '').toLowerCase().normalize('NFKD').replace(/[^a-z\s]/g, ' ').replace(/\s+/g, ' ').trim();

/**
 * True when the profile name and the Aadhaar name are the same person's:
 * the first name matches and, when both have more words, one more word does.
 * Initials ("K. Patel") count for the word they stand for.
 */
export function namesMatch(profileName, aadhaarName) {
  const a = normName(profileName).split(' ').filter(Boolean);
  const b = normName(aadhaarName).split(' ').filter(Boolean);
  if (!a.length || !b.length) return false;
  const same = (x, y) => x === y || (x.length === 1 && y.startsWith(x)) || (y.length === 1 && x.startsWith(y));
  const used = new Set();
  let common = 0;
  for (const x of a) {
    const j = b.findIndex((y, k) => !used.has(k) && same(x, y));
    if (j >= 0) { used.add(j); common++; }
  }
  const firstOk = b.some((y) => same(a[0], y)) || a.some((x) => same(x, b[0]));
  return firstOk && common >= Math.min(2, a.length, b.length);
}
