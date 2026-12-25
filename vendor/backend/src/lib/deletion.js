// Deleting a business account: it is closed and hidden from customers at once,
// can be recovered for 24 hours, and is then erased for good.
import { db } from '../config/supabase.js';
import { check, fail, HttpError } from './http.js';
import { isMissingColumn } from './ids.js';

const LISTINGS = ['app_shops', 'app_services', 'app_events'];

export const RECOVER_HOURS = 24;
const RECOVER_MS = RECOVER_HOURS * 60 * 60 * 1000;

/** When the account is erased for good (null when it is not deleted). */
export const recoverUntil = (row) =>
  (row?.deleted_at ? new Date(new Date(row.deleted_at).getTime() + RECOVER_MS).toISOString() : null);

/** For example "25 Dec, 3:40 pm" (India time). */
export const recoverUntilText = (row) => new Date(recoverUntil(row)).toLocaleString('en-IN', {
  timeZone: 'Asia/Kolkata', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit', hour12: true,
});

/** 409 with code ACCOUNT_DELETED: the app then offers to recover the account. */
export function accountDeleted(row, message) {
  const err = new HttpError(409, message
    || `This account was deleted. You can recover it until ${recoverUntilText(row)}. Update the app if you do not see the recover option.`);
  err.code = 'ACCOUNT_DELETED';
  err.extra = { recoverUntil: recoverUntil(row) };
  return err;
}

/** Sign up with the number of an account that can still be recovered. */
export const signupWhileDeleted = (row) => accountDeleted(row,
  `The account with this number was deleted. Log in to recover it, or create a new account after ${recoverUntilText(row)}.`);

/** Before the database has the new column nothing is deleted: the promised 24 hours could not be kept. */
export function assertCanDelete(row) {
  if (!('deleted_at' in row)) fail(503, 'Deleting an account is not available right now. Please try again later.');
}

const cutoff = () => new Date(Date.now() - RECOVER_MS).toISOString();

/** The login account and its extra businesses; an extra business is only itself. */
async function family(vendor) {
  if (vendor.owner_id) return [vendor];
  const kids = check(await db.from('app_vendors').select('*').eq('owner_id', vendor.id));
  return [vendor, ...kids];
}

async function hideListings(vendorId) {
  for (const table of LISTINGS) {
    check(await db.from(table).update({ is_active: false }).eq('vendor_id', vendorId));
  }
}

/**
 * Closes the business (the login account: with all its businesses), hides its
 * listings and logs it out everywhere. Returns when it is erased.
 */
export async function closeAccount(vendor) {
  assertCanDelete(vendor);
  if (vendor.deleted_at) return recoverUntil(vendor);
  const now = new Date().toISOString();
  for (const v of await family(vendor)) {
    if (v.deleted_at) continue; // deleted on its own before
    const open = {};
    for (const table of LISTINGS) {
      open[table] = check(await db.from(table).select('id').eq('vendor_id', v.id).eq('is_active', true)).map((r) => r.id);
    }
    const patch = { deleted_at: now, deleted_hidden: open };
    if (v.rider_online) patch.rider_online = false;
    check(await db.from('app_vendors').update(patch).eq('id', v.id).is('deleted_at', null));
    await hideListings(v.id);
    check(await db.from('app_vendor_sessions').update({ revoked_at: now }).eq('vendor_id', v.id).is('revoked_at', null));
  }
  return recoverUntil({ deleted_at: now });
}

/** Opens a deleted business again, with the listings that were open. Call only after the owner has proved who they are. */
export async function recoverAccount(vendor) {
  if (new Date(recoverUntil(vendor)) <= new Date()) {
    fail(410, 'The 24 hours are over and this account was erased. Please create a new account.');
  }
  let result = vendor;
  // Businesses closed together come back together.
  for (const v of (await family(vendor)).filter((x) => x.deleted_at === vendor.deleted_at)) {
    const row = check(await db.from('app_vendors').update({ deleted_at: null, deleted_hidden: null })
      .eq('id', v.id).eq('deleted_at', v.deleted_at).select('*').maybeSingle());
    if (!row) continue;
    for (const table of LISTINGS) {
      const ids = v.deleted_hidden?.[table] || [];
      if (ids.length) check(await db.from(table).update({ is_active: true }).eq('vendor_id', v.id).in('id', ids));
    }
    if (v.id === vendor.id) result = row;
  }
  return result;
}

/** Erases businesses deleted more than 24 hours ago. Never throws. */
export async function purgeExpired() {
  try {
    const { data, error } = await db.from('app_vendors').select('*').lt('deleted_at', cutoff());
    if (isMissingColumn(error)) return;
    for (const vendor of check({ data, error })) {
      // Past orders stay with the customers who placed them, without the
      // business's personal details. The rest goes with the account.
      for (const v of await family(vendor)) await hideListings(v.id);
      check(await db.from('app_vendors').delete().eq('id', vendor.id).lt('deleted_at', cutoff()));
    }
  } catch (err) {
    console.error('purge deleted businesses:', err.cause?.message || err.message);
  }
}

/** Runs the clean-up at start and every 10 minutes. */
export function startPurgeTimer() {
  purgeExpired();
  setInterval(purgeExpired, 10 * 60 * 1000).unref();
}
