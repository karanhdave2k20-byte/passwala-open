// Where riders pay Passwala: the UPI ID saved in the admin panel (table app_settings,
// key 'payments'), or PASSWALA_UPI_ID from the server settings when none is saved.
import { db } from '../config/supabase.js';

const CACHE_MS = 30_000;
let cache = { at: 0, value: null };

export const UPI_ID_RE = /^[a-z0-9._-]{2,64}@[a-z][a-z0-9]{1,30}$/i;

/** { upiId, name, source: 'admin' | 'env' }. upiId is '' when none is set. */
export async function upiSettings() {
  if (cache.value && Date.now() - cache.at < CACHE_MS) return cache.value;
  let value = {
    upiId: (process.env.PASSWALA_UPI_ID || '').trim(),
    name: (process.env.PASSWALA_UPI_NAME || 'Passwala').trim(),
    source: 'env',
  };
  if (db) {
    try {
      const { data, error } = await db.from('app_settings').select('value').eq('key', 'payments').maybeSingle();
      // 42P01 / PGRST205: the settings table was never created, so nothing can be saved there.
      if (error && error.code !== '42P01' && error.code !== 'PGRST205') throw error;
      const saved = data?.value;
      if (saved?.upiId && UPI_ID_RE.test(saved.upiId)) {
        value = { upiId: saved.upiId, name: saved.upiName || 'Passwala', source: 'admin' };
      }
    } catch (err) {
      // Database hiccup: money must not suddenly go to another UPI ID, so keep the last known one.
      if (cache.value) return cache.value;
      console.warn('UPI settings not read:', err.message);
      return { ...value, upiId: '' };
    }
  }
  cache = { at: Date.now(), value };
  return value;
}

/** Forget the cached value (tests). */
export function clearUpiCache() {
  cache = { at: 0, value: null };
}
