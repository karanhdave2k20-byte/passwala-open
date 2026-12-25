// Checks "Authorization: Bearer <token>" and loads the admin.
import { db } from '../config/supabase.js';
import { verifyToken } from '../lib/token.js';
import { check, fail, handle } from '../lib/http.js';
import { verifyPassword } from '../lib/password.js';
import { isUuid } from '../lib/validate.js';

// Not used for this long: the session ends, also when the browser stays open.
export const IDLE_MINUTES = 60;

export const requireAdmin = handle(async (req, res, next) => {
  const header = req.get('authorization') || '';
  const claims = verifyToken(header.startsWith('Bearer ') ? header.slice(7) : null);
  if (!claims || !isUuid(claims.sessionId) || !isUuid(claims.adminId)) fail(401, 'Please log in again.');

  const session = check(await db.from('app_admin_sessions').select('*, admin:app_admins(*)')
    .eq('id', claims.sessionId).maybeSingle());
  const admin = session?.admin;
  if (!session || session.revoked_at || new Date(session.expires_at) < new Date()
    || session.admin_id !== claims.adminId || !admin?.is_active) {
    fail(401, 'Please log in again.');
  }
  const idleMs = Date.now() - new Date(session.last_seen_at).getTime();
  if (idleMs > IDLE_MINUTES * 60 * 1000) {
    await db.from('app_admin_sessions').update({ revoked_at: new Date().toISOString() }).eq('id', session.id);
    fail(401, 'Please log in again.');
  }
  if (idleMs > 60 * 1000) {
    db.from('app_admin_sessions').update({ last_seen_at: new Date().toISOString() }).eq('id', session.id).then(() => {});
  }
  req.admin = admin;
  req.sessionId = session.id;
  next();
});

const wrongPasswords = new Map(); // admin id -> times of wrong passwords

/**
 * Asks for the password again before a change that could hand over the panel
 * or the money, so a stolen or forgotten open session is not enough.
 */
export async function confirmPassword(req, password, message = 'Your password is not right.') {
  const recent = (wrongPasswords.get(req.admin.id) || []).filter((t) => t > Date.now() - 15 * 60 * 1000);
  if (recent.length >= 5) fail(429, 'Too many wrong passwords. Try again in 15 minutes.');
  if (await verifyPassword(String(password ?? ''), req.admin.password_hash)) {
    wrongPasswords.delete(req.admin.id);
    return;
  }
  wrongPasswords.set(req.admin.id, [...recent, Date.now()]);
  fail(400, message);
}

/** Only the owner may manage other admins. */
export function requireOwner(req, res, next) {
  if (req.admin?.role !== 'owner') return res.status(403).json({ success: false, error: 'Only the owner can do this.' });
  next();
}
