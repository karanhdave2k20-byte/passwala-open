// Reads and checks all settings from the environment (.env locally,
// the Render dashboard online). Import this before anything else.
import 'dotenv/config';
import crypto from 'crypto';

const isProduction = process.env.NODE_ENV === 'production';

let jwtSecret = process.env.JWT_SECRET;
if (jwtSecret && jwtSecret.length < 32) {
  console.error('JWT_SECRET is too short (need 32+ characters). Login is disabled.');
  jwtSecret = undefined;
}
if (!jwtSecret && !isProduction) {
  jwtSecret = crypto.randomBytes(48).toString('hex');
  console.warn('JWT_SECRET not set. Using a temporary one: admins must log in again after every restart.');
}

// Example values copied from .env.example count as "not set".
const real = (v) => (v && !/your-project-id|x{8,}/.test(v) ? v : undefined);

export const env = {
  isProduction,
  // TEST ONLY, never online: a fixed login code would open the panel to anyone
  // who has the password, so production ignores OTP_TEST_MODE here.
  otpTestCode: !isProduction && process.env.OTP_TEST_MODE === 'true' ? (process.env.OTP_TEST_CODE || '').trim() : '',
  // Emergency way in when the phone with the codes is lost: set
  // ADMIN_LOGIN_CODE=off on the server, log in, fix it, remove it again.
  loginCodeOff: process.env.ADMIN_LOGIN_CODE === 'off',
  port: Number(process.env.PORT) || 5070,
  // Own PostgreSQL (preferred). Example: postgres://user:pass@host:5432/passwala
  databaseUrl: real(process.env.DATABASE_URL),
  databaseSsl: process.env.DATABASE_SSL === 'true',
  databasePoolMax: Number(process.env.DATABASE_POOL_MAX) || 10,
  supabaseUrl: real(process.env.SUPABASE_URL),
  supabaseSecretKey: real(process.env.SUPABASE_SECRET_KEY),
  jwtSecret,
  // The first owner account: used only while there is no admin yet.
  bootstrapEmail: (process.env.ADMIN_EMAIL || '').trim().toLowerCase(),
  bootstrapPassword: process.env.ADMIN_PASSWORD || '',
};

export const isConfigured = Boolean(
  (env.databaseUrl || (env.supabaseUrl && env.supabaseSecretKey)) && env.jwtSecret,
);

if (!env.databaseUrl && (!env.supabaseUrl || !env.supabaseSecretKey)) {
  console.warn('DATABASE_URL (or SUPABASE_URL / SUPABASE_SECRET_KEY) not set. API routes will answer 503.');
}
if (env.supabaseSecretKey?.startsWith('sb_publishable_')) {
  console.error('SUPABASE_SECRET_KEY is a publishable (public) key. Use the sb_secret_... key.');
}

if (env.otpTestCode) console.warn('⚠️  OTP_TEST_MODE is ON: the login code is OTP_TEST_CODE.');
if (isProduction && process.env.OTP_TEST_MODE === 'true') console.warn('OTP_TEST_MODE is ignored on the admin server.');
if (env.loginCodeOff) console.warn('⚠️  ADMIN_LOGIN_CODE=off: only the password is asked. Remove it after logging in.');
