// Bank account numbers are stored encrypted (AES-256-GCM) when BANK_DATA_KEY is
// set (32+ characters, the same value on the vendor and admin servers).
// Without the key they are stored as plain text and the admin panel warns.
import crypto from 'crypto';

const keyText = (process.env.BANK_DATA_KEY || '').trim();
const key = keyText.length >= 32 ? crypto.createHash('sha256').update(keyText).digest() : null;

export const bankEncryptionOn = () => Boolean(key);

export function sealAccount(plain) {
  if (!key) return `plain:${plain}`;
  const iv = crypto.randomBytes(12);
  const c = crypto.createCipheriv('aes-256-gcm', key, iv);
  const enc = Buffer.concat([c.update(plain, 'utf8'), c.final()]);
  return `enc1:${iv.toString('base64')}:${c.getAuthTag().toString('base64')}:${enc.toString('base64')}`;
}

/** The account number, or null when it cannot be read (wrong or missing key). */
export function openAccount(stored) {
  if (!stored) return null;
  if (stored.startsWith('plain:')) return stored.slice(6);
  if (!stored.startsWith('enc1:') || !key) return null;
  try {
    const [, iv, tag, data] = stored.split(':');
    const d = crypto.createDecipheriv('aes-256-gcm', key, Buffer.from(iv, 'base64'));
    d.setAuthTag(Buffer.from(tag, 'base64'));
    return Buffer.concat([d.update(Buffer.from(data, 'base64')), d.final()]).toString('utf8');
  } catch {
    return null;
  }
}
