// Deleting an account: it is closed at once, can be recovered for 24 hours,
// and is then erased for good.
import { db } from '../config/supabase.js';
import { check, fail, HttpError } from './http.js';

const isMissingColumn = (error) => error?.code === 'PGRST204' || error?.code === '42703';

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

/** Closes the account and logs it out everywhere. Returns when it is erased. */
export async function closeAccount(user) {
  assertCanDelete(user);
  const now = new Date().toISOString();
  check(await db.from('app_users').update({ deleted_at: now }).eq('id', user.id).is('deleted_at', null));
  check(await db.from('app_sessions').update({ revoked_at: now }).eq('user_id', user.id).is('revoked_at', null));
  const row = check(await db.from('app_users').select('*').eq('id', user.id).maybeSingle());
  return recoverUntil(row || { deleted_at: now });
}

/** Opens a deleted account again. Call only after the owner has proved who they are. */
export async function recoverAccount(user) {
  const row = check(await db.from('app_users').update({ deleted_at: null })
    .eq('id', user.id).gt('deleted_at', cutoff()).select('*').maybeSingle());
  if (!row) fail(410, 'The 24 hours are over and this account was erased. Please create a new account.');
  return row;
}

/** Erases accounts deleted more than 24 hours ago. Never throws. */
export async function purgeExpired() {
  try {
    const { error } = await db.from('app_users').delete().lt('deleted_at', cutoff());
    if (error && !isMissingColumn(error)) console.error('purge deleted accounts:', error.message);
  } catch (err) {
    console.error('purge deleted accounts:', err.message);
  }
}

/** Runs the clean-up at start and every 10 minutes. */
export function startPurgeTimer() {
  purgeExpired();
  setInterval(purgeExpired, 10 * 60 * 1000).unref();
}
