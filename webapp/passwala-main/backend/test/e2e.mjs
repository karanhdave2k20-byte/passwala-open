// End-to-end test against a real Postgres + PostgREST (the same stack Supabase runs).
//
// Two ways to run it:
//   npm test                       the backend talks to PostgreSQL directly
//                                  (DATABASE_URL, src/config/pgdb.js) and the
//                                  three database/*.sql files are loaded.
//   POSTGREST_BIN=C:/tools/postgrest.exe npm test
//                                  the old Supabase path (needs the PostgREST
//                                  binary) and the old schema.sql.
// Postgres itself is started by the embedded-postgres dev dependency.
import EmbeddedPostgres from 'embedded-postgres';
import { spawn } from 'child_process';
import http from 'http';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { fileURLToPath } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.dirname(HERE);
const POSTGREST_BIN = process.env.POSTGREST_BIN;
const DIRECT = !POSTGREST_BIN || !fs.existsSync(POSTGREST_BIN);
const JWT_SECRET = 'test-secret-test-secret-test-secret-1234';
const PG_PORT = 54329, REST_PORT = 54330, PROXY_PORT = 54331, API_PORT = 54332;

const results = [];
const ok = (name, cond, extra = '') => { results.push([cond, name]); console.log(`${cond ? 'PASS' : 'FAIL'}  ${name}${cond ? '' : '  ' + extra}`); };

function jwt(payload) {
  const h = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url');
  const p = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const s = crypto.createHmac('sha256', JWT_SECRET).update(`${h}.${p}`).digest('base64url');
  return `${h}.${p}.${s}`;
}

const pg = new EmbeddedPostgres({ databaseDir: path.join(HERE, '.data'), user: 'postgres', password: 'pw', port: PG_PORT, persistent: false, initdbFlags: ['--encoding=UTF8', '--locale=C'] });
fs.rmSync(path.join(HERE, '.data'), { recursive: true, force: true });
await pg.initialise();
await pg.start();
await pg.createDatabase('app');
const client = pg.getPgClient('app');
await client.connect();

// Roles and default grants the way Supabase sets them up (not needed for plain PostgreSQL).
if (!DIRECT) await client.query(`
  create role anon nologin; create role authenticated nologin;
  create role service_role nologin bypassrls;
  create role authenticator login password 'pw' noinherit;
  grant anon, authenticated, service_role to authenticator;
  grant usage on schema public to anon, authenticated, service_role;
  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
  alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
`);
// Like the real project: other tables with the same plain names already exist.
const OLD = ['users', 'shops', 'products', 'services', 'events', 'notifications', 'wallet_transactions'];
for (const t of OLD) await client.query(`create table public.${t} (id serial primary key, note text); insert into public.${t}(note) values ('old')`);
await client.query(`create function public.set_updated_at() returns trigger language plpgsql as 'begin return new; end'`);
const ROOT_DB = path.join(BACKEND, '..', '..', '..', 'database');
const schema = ['main', 'vendor', 'admin'].map((n) => fs.readFileSync(path.join(ROOT_DB, `${n}_database.sql`), 'utf8')).join('\n');
await client.query(schema);
await client.query(schema); // must be safe to run twice
const listingCount = async () => (await client.query(`select (select count(*) from app_shops) + (select count(*) from app_products)
  + (select count(*) from app_services) + (select count(*) from app_events) n`)).rows[0].n;
ok('real schema adds no made-up shops, products, services or events', Number(await listingCount()) === 0);
// Test-only listings (never run in the real project).
const testSeed = fs.readFileSync(path.join(BACKEND, 'test/sql/test_seed.sql'), 'utf8');
await client.query(testSeed);
await client.query(testSeed);
const counts = (await client.query(`select (select count(*) from app_shops) s, (select count(*) from app_products) p,
  (select count(*) from app_services) v, (select count(*) from app_events) e, (select count(*) from app_categories) c`)).rows[0];
const oldLeft = (await client.query(`select ${OLD.map((t) => `(select count(*) from public.${t} where note = 'old')`).join(' + ')} n`)).rows[0].n;
ok('existing tables with the same names left untouched', Number(oldLeft) === OLD.length);
ok('schema runs twice without duplicating seed data', counts.s == 3 && counts.p == 6 && counts.v == 4 && counts.e == 3 && counts.c == 29, JSON.stringify(counts));

// PostgREST + a proxy that adds Supabase's /rest/v1 prefix.
let rest = { kill() {} }, proxy = { close() {} };
if (!DIRECT) {
fs.writeFileSync(path.join(HERE, '.data', 'pgrst.conf'), `db-uri = "postgres://authenticator:pw@127.0.0.1:${PG_PORT}/app"
db-schemas = "public"
db-anon-role = "anon"
jwt-secret = "${JWT_SECRET}"
server-port = ${REST_PORT}
`);
rest = spawn(POSTGREST_BIN, [path.join(HERE, '.data', 'pgrst.conf')], { stdio: 'ignore' });
proxy = http.createServer((req, res) => {
  const p = http.request({ host: '127.0.0.1', port: REST_PORT, method: req.method, headers: req.headers,
    path: req.url.replace(/^\/rest\/v1/, '') }, (r) => { res.writeHead(r.statusCode, r.headers); r.pipe(res); });
  p.on('error', () => { res.writeHead(502); res.end(); });
  req.pipe(p);
}).listen(PROXY_PORT);
for (let i = 0; i < 50; i++) {
  try { await fetch(`http://127.0.0.1:${REST_PORT}/`); break; } catch { await new Promise((r) => setTimeout(r, 200)); }
}
}

if (DIRECT) {
  process.env.DATABASE_URL = `postgres://postgres:pw@127.0.0.1:${PG_PORT}/app`;
  process.env.SUPABASE_URL = '';
  process.env.SUPABASE_SECRET_KEY = '';
} else {
  process.env.SUPABASE_URL = `http://127.0.0.1:${PROXY_PORT}`;
  process.env.SUPABASE_SECRET_KEY = jwt({ role: 'service_role' });
}
process.env.UNLIMITED_PHONES = '9000000099';
process.env.JWT_SECRET = 'apk-token-secret-for-tests-only-0123456789';
process.env.WHATSAPP_PROVIDER = 'mock';
process.env.SMTP_HOST = ''; // never send real email from tests
process.env.PUBLIC_BASE_URL = `http://127.0.0.1:${API_PORT}/`;
process.env.NODE_ENV = 'test';
// The app's own tests (SERVE=1) add money first: use the fake gateway, no real money.
if (process.env.SERVE) process.env.PAYMENTS_SANDBOX = 'true';

// A tiny stand-in for the place search service (no internet in tests).
const nominatim = http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  res.setHeader('Content-Type', 'application/json');
  if (u.pathname === '/search') {
    const q = u.searchParams.get('q') || '';
    return res.end(JSON.stringify(q.toLowerCase().includes('nowhere') ? [] : [
      { name: 'Law Garden', display_name: `Law Garden, ${q}, Ahmedabad, Gujarat, India`, lat: '23.0258', lon: '72.5560' },
      { name: 'CG Road', display_name: 'CG Road, Navrangpura, Ahmedabad, Gujarat, India', lat: '23.0300', lon: '72.5600' },
    ]));
  }
  if (u.pathname === '/reverse') return res.end(JSON.stringify({ display_name: 'Ashram Road, Ahmedabad, Gujarat, India' }));
  res.statusCode = 404; res.end('{}');
}).listen(54339);
process.env.NOMINATIM_URL = 'http://127.0.0.1:54339';
process.env.PHOTON_URL = 'http://127.0.0.1:54338'; // nothing listens: search falls back to the fake Nominatim above

// The real app, exactly as src/server.js builds it.
const { createApp } = await import('../src/app.js');
const app = createApp();
const server = app.listen(API_PORT);

if (process.env.SERVE) { console.log('READY'); await new Promise(() => {}); }
const B = `http://127.0.0.1:${API_PORT}/api/app`;
const randomIp = () => `10.${crypto.randomInt(255)}.${crypto.randomInt(255)}.${crypto.randomInt(255)}`;
async function call(method, url, body, token, ip) {
  const r = await fetch(B + url, { method, headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': ip || randomIp(),
    ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined });
  return { status: r.status, json: await r.json().catch(() => null), headers: r.headers };
}
async function freshOtp(phone) {
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = $1`, [phone]);
  return call('POST', '/auth/send-otp', { phone });
}
async function login(phone) {
  const r = await freshOtp(phone);
  return (await call('POST', '/auth/verify-otp', { phone, otp: r.json.otp })).json.token;
}

try {
  let r = await call('GET', '/health'); ok('health', r.status === 200, JSON.stringify(r));
  ok('security headers', r.headers.get('cache-control') === 'no-store' && r.headers.get('x-content-type-options') === 'nosniff');

  // ---- login
  r = await call('POST', '/auth/send-otp', { phone: '12345' }); ok('send-otp rejects bad phone', r.status === 400);
  r = await call('POST', '/auth/send-otp', { phone: '+91 98765 43210' });
  ok('send-otp works (mock gives otp in test)', r.status === 200 && /^\d{6}$/.test(r.json.otp), JSON.stringify(r));
  const otp = r.json.otp;
  const stored = (await client.query(`select code_hash from app_otp_codes where phone='9876543210'`)).rows[0];
  ok('otp stored only as hash', stored && stored.code_hash !== otp && stored.code_hash.length === 64);
  r = await call('POST', '/auth/send-otp', { phone: '9876543210' }); ok('resend within a minute blocked', r.status === 429);
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp: otp === '111111' ? '222222' : '111111' });
  ok('wrong otp rejected', r.status === 400);
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp, fullName: 'Karan Test' });
  ok('right otp logs in new user', r.status === 200 && r.json.token && r.json.isNewUser === true && r.json.user.displayName === 'Karan Test', JSON.stringify(r));
  const token = r.json.token;
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp }); ok('otp cannot be reused', r.status === 400);

  // ---- profile
  r = await call('GET', '/me'); ok('/me needs login', r.status === 401);
  r = await call('GET', '/me', null, token + 'x'); ok('tampered token rejected', r.status === 401);
  r = await call('GET', '/me', null, token); ok('/me returns user', r.status === 200 && r.json.user.phoneNumber === '+919876543210');
  r = await call('PATCH', '/me', { fullName: 'Karan D' }, token);
  ok('update name', r.status === 200 && r.json.user.name === 'Karan D', JSON.stringify(r));
  r = await call('PATCH', '/me', { fullName: 'Karan D', email: 'Karan@Example.com' }, token);
  ok('email is not changed by a plain save (needs a code)', r.status === 400 && /Verify the new email/.test(r.json.error), JSON.stringify(r.json));
  r = await call('GET', '/me', null, token); ok('email still empty until verified', !r.json.user.email);
  r = await call('PATCH', '/me', { phone: '9876500001' }, token);
  ok('mobile is not changed by a plain save (needs OTP)', r.status === 400 && /WhatsApp OTP/.test(r.json.error));
  r = await call('POST', '/me/email/send-code', { email: 'not-an-email' }, token, '10.5.5.1'); ok('bad email rejected', r.status === 400);
  // An older account that saved an email before codes were needed.
  await client.query(`update app_users set email = 'karan@example.com' where phone = '9876543210'`);

  // ---- email + password login
  const EIP = '10.8.8.8';
  const loginEmail = (email, password) => call('POST', '/auth/login-email', { email, password }, null, EIP);
  r = await loginEmail('nobody@example.com', 'whatever1'); ok('email login: unknown email says create account', r.status === 404 && /create an account/.test(r.json.error));
  r = await loginEmail('karan@example.com', 'whatever1'); ok('email login: email not verified', r.status === 400 && /not verified/.test(r.json.error));
  r = await call('POST', '/me/password', { password: 'Early1234' }, token); ok('password can be set before the email is verified', r.status === 200 && r.json.user.hasPassword === true, JSON.stringify(r.json));
  r = await loginEmail('karan@example.com', 'Early1234'); ok('but email login still waits for verification', r.status === 400 && /not verified/.test(r.json.error));
  await client.query(`update app_users set password_hash = null where email='karan@example.com'`); // for the "no password yet" check below

  // ---- Google login (the real token check needs Google, so only the guards are tested)
  r = await call('POST', '/auth/google', {}, null, EIP); ok('google login: no token rejected', r.status === 400, JSON.stringify(r.json));
  r = await call('POST', '/auth/google', { idToken: 'not-a-real-token' }, null, EIP); ok('google login: off without GOOGLE_CLIENT_ID', r.status === 503, JSON.stringify(r.json));

  // With Google's answer faked: a login never creates an account, sign up does.
  {
    const { env } = await import('../src/config/env.js');
    const realFetch = globalThis.fetch;
    env.googleClientIds.push('test-client');
    globalThis.fetch = async (url, init) => (String(url).startsWith('https://oauth2.googleapis.com/tokeninfo')
      ? new Response(JSON.stringify({ iss: 'accounts.google.com', aud: 'test-client', email: 'Google.User@example.com', email_verified: 'true', name: 'Google User' }))
      : realFetch(url, init));
    const google = (purpose, ip, more = {}) => call('POST', '/auth/google', { idToken: 'x', ...(purpose ? { purpose } : {}), ...more }, null, ip);
    const rows = async () => (await client.query(`select id from app_users where email = 'google.user@example.com'`)).rowCount;
    try {
      r = await google('login', '10.7.7.1');
      ok('google login: no account asks to create one', r.status === 404 && r.json.code === 'NO_ACCOUNT' && (await rows()) === 0, JSON.stringify(r.json));
      r = await google(null, '10.7.7.1');
      ok('google login: an app that does not say why creates nothing', r.status === 404 && r.json.code === 'NO_ACCOUNT' && (await rows()) === 0, JSON.stringify(r.json));
      r = await google('signup', '10.7.7.1');
      ok('google sign up creates the account', r.status === 200 && r.json.isNewUser === true && r.json.user.displayName === 'Google User', JSON.stringify(r.json));
      r = await google('login', '10.7.7.1');
      ok('google login works once the account exists', r.status === 200 && r.json.isNewUser === false && (await rows()) === 1, JSON.stringify(r.json));
      const gToken = r.json.token;
      // Made with Google, so no number yet: Profile adds one after an OTP.
      ok('google account starts without a number', !r.json.user.phoneNumber, JSON.stringify(r.json.user));
      r = await call('POST', '/me/phone/send-otp', { phone: '9876512345' }, gToken, '10.7.7.4');
      ok('google account: OTP to its first number', r.status === 200 && /^\d{6}$/.test(r.json.otp), JSON.stringify(r.json));
      r = await call('POST', '/me/phone/verify', { phone: '9876512345', otp: r.json.otp }, gToken, '10.7.7.4');
      ok('google account: number added after the OTP', r.status === 200 && r.json.user.phoneNumber === '+919876512345', JSON.stringify(r.json));
      await client.query(`update app_users set phone = null where phone = '9876512345'`);
      r = await call('POST', '/me/delete/send-code', {}, gToken, '10.7.7.2');
      r = await call('DELETE', '/me', { confirm: 'DELETE', otp: r.json.otp }, gToken, '10.7.7.2');
      ok('google account deleted, kept for 24 hours', r.status === 200 && Boolean(r.json.recoverUntil) && (await rows()) === 1, JSON.stringify(r.json));
      r = await google('login', '10.7.7.3');
      ok('google login offers to recover', r.status === 409 && r.json.code === 'ACCOUNT_DELETED' && Boolean(r.json.recoverUntil), JSON.stringify(r.json));
      r = await google('signup', '10.7.7.3');
      ok('google sign up offers to recover', r.status === 409 && r.json.code === 'ACCOUNT_DELETED', JSON.stringify(r.json));
      r = await google('login', '10.7.7.3', { recover: true });
      ok('google login recovers the account', r.status === 200 && r.json.isNewUser === false, JSON.stringify(r.json));
      await client.query(`update app_users set deleted_at = now() - interval '25 hours' where email = 'google.user@example.com'`);
      r = await google('login', '10.7.7.5', { recover: true });
      ok('after 24 hours the google account is erased', (await rows()) === 0, JSON.stringify(r.json));
      ok('deleted google account cannot just log in again', r.status === 404 && r.json.code === 'NO_ACCOUNT' && (await rows()) === 0, JSON.stringify(r.json));
    } finally {
      globalThis.fetch = realFetch;
      env.googleClientIds.length = 0;
    }
  }

  // ---- test phone: 100 OTPs a day, a real code by SMS even in test mode
  {
    const { env } = await import('../src/config/env.js');
    const { clearWhatsappCache } = await import('../src/services/whatsapp.js');
    const realFetch = globalThis.fetch;
    const T = '9000000099';
    const ask = () => call('POST', '/auth/send-otp', { phone: T, purpose: 'signup' });
    const sms = [];
    let smsOk = true;
    globalThis.fetch = async (url, init) => {
      if (!String(url).startsWith('https://www.fast2sms.com/')) return realFetch(url, init);
      sms.push(JSON.parse(init.body));
      return new Response(JSON.stringify(smsOk ? { return: true } : { return: false, message: 'Low balance' }));
    };
    try {
      env.otpTestCode = '424242';
      r = await ask();
      ok('test phone, no SMS key: the fixed code, nothing sent', r.status === 200 && r.json.otp === '424242' && sms.length === 0, JSON.stringify(r.json));
      process.env.FAST2SMS_API_KEY = 'k'; clearWhatsappCache();
      r = await ask();
      ok('test phone gets a real code by SMS in test mode', r.status === 200 && r.json.provider === 'fast2sms' && !r.json.otp
        && sms.length === 1 && sms[0].numbers === T && /^\d{6}$/.test(sms[0].variables_values), JSON.stringify([r.json, sms]));
      r = await call('POST', '/auth/send-otp', { phone: '9876598765', purpose: 'signup' });
      ok('other phones keep the test code', r.status === 200 && r.json.provider === 'mock' && sms.length === 1, JSON.stringify(r.json));
      smsOk = false; r = await ask();
      ok('test phone sees why an SMS was not sent', r.status === 502 && /Low balance/.test(r.json.error), JSON.stringify(r.json));
      smsOk = true;
      let sent = 0;
      for (let i = 0; i < 97; i++) if ((await ask()).status === 200) sent++;
      ok('test phone: 100 OTPs in a day', sent === 97, String(sent));
      r = await ask();
      ok('test phone: the 101st waits for tomorrow', r.status === 429 && /tomorrow/.test(r.json.error), JSON.stringify(r.json));
    } finally {
      globalThis.fetch = realFetch; env.otpTestCode = ''; delete process.env.FAST2SMS_API_KEY; clearWhatsappCache();
      await client.query(`delete from app_otp_codes where phone in ('9000000099', '9876598765')`);
    }
  }

  // ---- email verification
  r = await call('POST', '/me/email/send-code', null, token, '10.5.5.5');
  const mailCode = r.json.code;
  ok('email code sent (mock gives code in test)', r.status === 200 && /^\d{6}$/.test(mailCode), JSON.stringify(r.json));
  const codeRow = (await client.query(`select code_hash from app_email_codes c join app_users u on u.id = c.user_id where u.email = 'karan@example.com'`)).rows[0];
  ok('email code stored only as hash', codeRow && codeRow.code_hash.length === 64 && codeRow.code_hash !== mailCode);
  r = await call('POST', '/me/email/send-code', null, token, '10.5.5.5'); ok('email code resend needs a minute', r.status === 429);
  r = await call('POST', '/me/email/verify', { code: mailCode === '000000' ? '111111' : '000000' }, token); ok('wrong email code rejected', r.status === 400);
  r = await call('POST', '/me/email/verify', { code: mailCode }, token);
  ok('right email code verifies', r.status === 200 && r.json.user.emailVerified === true, JSON.stringify(r.json));
  r = await call('POST', '/me/email/verify', { code: mailCode }, token); ok('email code works only once', r.status === 400);
  r = await loginEmail('karan@example.com', 'whatever1'); ok('email login: no password yet', r.status === 400 && /no password yet/.test(r.json.error));
  r = await call('POST', '/me/password', { password: 'short' }, token); ok('weak password rejected', r.status === 400);
  r = await call('POST', '/me/password', { password: 'Secret123' }, token);
  ok('password set, hash never sent', r.status === 200 && r.json.user.hasPassword === true && !JSON.stringify(r.json).includes('scrypt'));
  const hashRow = (await client.query(`select password_hash from app_users where email='karan@example.com'`)).rows[0];
  ok('password stored only as scrypt hash', hashRow.password_hash.startsWith('scrypt$') && !hashRow.password_hash.includes('Secret123'));
  r = await loginEmail('karan@example.com', 'Wrong1234'); ok('wrong password rejected', r.status === 401);
  r = await loginEmail('KARAN@example.com', 'Secret123');
  const emailToken = r.json.token;
  ok('right password logs in (email any case)', r.status === 200 && !!emailToken && r.json.user.email === 'karan@example.com');
  r = await call('GET', '/me', null, emailToken); ok('email-login token works', r.status === 200);
  const pwGuesses = await Promise.all(Array.from({ length: 6 }, () => loginEmail('karan@example.com', 'Guess1234')));
  r = await loginEmail('karan@example.com', 'Secret123');
  ok('3 wrong passwords lock email login', pwGuesses.filter((g) => g.status === 429).length >= 1 && r.status === 429, JSON.stringify(pwGuesses.map((g) => g.status)));
  await client.query(`update app_users set password_locked_until = null, password_failed = 0 where email='karan@example.com'`);
  // ---- change email: code goes to the NEW email, profile keeps the old one until then
  await client.query(`update app_email_codes set last_sent_at = now() - interval '2 minutes'`);
  r = await call('POST', '/me/email/send-code', { email: 'Karan2@Example.com' }, token, '10.5.5.2');
  const changeCode = r.json.code;
  ok('code sent to the new email', r.status === 200 && r.json.email === 'karan2@example.com' && /^\d{6}$/.test(changeCode), JSON.stringify(r.json));
  r = await call('GET', '/me', null, token);
  ok('old email stays (and stays verified) until the new one is verified', r.json.user.email === 'karan@example.com' && r.json.user.emailVerified === true);
  r = await loginEmail('karan2@example.com', 'Secret123'); ok('new email cannot log in before it is verified', r.status === 404);
  r = await call('POST', '/me/email/verify', { email: 'karan2@example.com', code: changeCode === '000000' ? '111111' : '000000' }, token);
  ok('wrong code: email not changed', r.status === 400);
  r = await call('POST', '/me/email/verify', { email: 'karan@example.com', code: changeCode }, token);
  ok('code for the new email does not work for another email', r.status === 400);
  await client.query(`update app_email_codes set last_sent_at = now() - interval '2 minutes'`);
  r = await call('POST', '/me/email/send-code', { email: 'karan2@example.com' }, token, '10.5.5.3');
  const changeCode2 = r.json.code;
  r = await call('POST', '/me/email/verify', { email: 'karan2@example.com', code: changeCode2 }, token);
  ok('right code changes the email, verified', r.status === 200 && r.json.user.email === 'karan2@example.com' && r.json.user.emailVerified === true, JSON.stringify(r.json));
  r = await loginEmail('karan2@example.com', 'Secret123'); ok('new email logs in', r.status === 200);
  r = await loginEmail('karan@example.com', 'Secret123'); ok('old email no longer logs in', r.status === 404);
  await client.query(`insert into app_users (phone, full_name, email) values ('9876500002', 'Other', 'taken@example.com')`);
  r = await call('POST', '/me/email/send-code', { email: 'taken@example.com' }, token, '10.5.5.4');
  ok('email of another account refused', r.status === 409);
  await client.query(`update app_users set email = 'karan@example.com' where phone = '9876543210'`);

  // ---- change mobile: WhatsApp OTP to the NEW number first
  r = await call('POST', '/me/phone/send-otp', { phone: '9876543210' }, token, '10.6.6.1'); ok('same number refused', r.status === 400);
  r = await call('POST', '/me/phone/send-otp', { phone: '9876500002' }, token, '10.6.6.2'); ok('number of another account refused', r.status === 409);
  r = await call('POST', '/me/phone/send-otp', { phone: '98765 00001' }, token, '10.6.6.3');
  const phoneOtp = r.json.otp;
  ok('OTP sent to the new number', r.status === 200 && /^\d{6}$/.test(phoneOtp), JSON.stringify(r.json));
  r = await call('GET', '/me', null, token); ok('number unchanged until verified', r.json.user.phoneNumber === '+919876543210');
  r = await call('POST', '/me/phone/verify', { phone: '9876500001', otp: phoneOtp === '111111' ? '222222' : '111111' }, token, '10.6.6.4');
  ok('wrong OTP: number not changed', r.status === 400);
  r = await call('POST', '/me/phone/verify', { phone: '9876500001', otp: phoneOtp }, token, '10.6.6.5');
  ok('right OTP changes the number', r.status === 200 && r.json.user.phoneNumber === '+919876500001', JSON.stringify(r.json));
  await client.query(`update app_users set phone = '9876543210' where phone = '9876500001'`);
  await client.query(`delete from app_users where phone = '9876500002'`);

  // ---- addresses
  r = await call('POST', '/me/addresses', { label: 'Home', fullAddress: '12 Shanti Nagar', city: 'Ahmedabad', postalCode: '380009' }, token);
  ok('first address becomes default', r.status === 201 && r.json.address.is_default === true, JSON.stringify(r));
  const home = r.json.address.id;
  r = await call('POST', '/me/addresses', { label: 'Work', fullAddress: 'Office Tower', isDefault: true }, token);
  const work = r.json.address.id;
  r = await call('GET', '/me/addresses', null, token);
  ok('only one default address', r.json.addresses.filter((a) => a.is_default).length === 1 && r.json.addresses[0].id === work);
  r = await call('POST', '/me/addresses', { label: 'Home', fullAddress: 'x', postalCode: '12' }, token); ok('bad pin rejected', r.status === 400);

  // ---- catalog
  r = await call('GET', '/categories?kind=shop'); ok('categories', r.status === 200 && r.json.categories.length === 9 && r.json.categories.every((c) => c.name !== 'Restaurants'));
  r = await call('GET', '/shops'); ok('shops with category', r.status === 200 && r.json.shops.length === 3 && r.json.shops[0].category?.name, JSON.stringify(r).slice(0, 300));
  const cityMart = r.json.shops.find((s) => s.name === 'City Mart Supermarket');
  r = await call('GET', '/shops?q=bake'); ok('shop search', r.json.shops.length === 1 && r.json.shops[0].name === 'Fresh Bake House');
  r = await call('GET', `/shops/${cityMart.id}`); ok('shop detail with products', r.json.products.length === 3);
  const [rice, dal] = ['Basmati Rice', 'Toor Dal'].map((n) => r.json.products.find((p) => p.name === n));
  r = await call('GET', '/services'); ok('services', r.json.services.length === 4);
  const services = r.json.services;
  r = await call('GET', '/events'); ok('upcoming events', r.json.events.length === 3);
  const events = r.json.events;
  r = await call('GET', '/search?q=rice'); ok('search', r.json.products.length === 1);
  ok('search product carries its shop', r.json.products[0]?.shop?.id && r.json.products[0].shop.category?.name);
  r = await call('GET', '/shops?lat=21.1950&lng=72.7900'); ok('near Surat: no Ahmedabad shops', r.status === 200 && r.json.shops.length === 0);
  r = await call('GET', '/shops?lat=23.0290&lng=72.5570');
  ok('near CG Road: nearest first with distance', r.json.shops.length === 3 && r.json.shops[0].name === 'City Mart Supermarket'
    && r.json.shops[0].distance_km < 1 && r.json.shops[2].distance_km > r.json.shops[0].distance_km, JSON.stringify(r.json.shops.map((x) => [x.name, x.distance_km])));
  r = await call('GET', '/shops?lat=23.0290&lng=72.5570&radiusKm=2'); ok('radius limits shops', r.json.shops.length === 1);
  r = await call('GET', `/search?q=${encodeURIComponent("a,b)or(id.neq.0")}`); ok('search survives filter injection', r.status === 200, JSON.stringify(r));
  r = await call('GET', '/shops/not-a-uuid'); ok('bad id gives 400', r.status === 400);

  // ---- ongoing and past events
  const day = 86400000;
  const ongoing = (await client.query(`insert into app_events (title, venue, city, starts_at, ends_at, event_type)
    values ('Test Ongoing Fest', 'Ground', 'Ahmedabad', $1, $2, 'multi_day') returning id`,
  [new Date(Date.now() - day).toISOString(), new Date(Date.now() + day).toISOString()])).rows[0].id;
  const finished = (await client.query(`insert into app_events (title, venue, city, starts_at, ends_at)
    values ('Test Finished Show', 'Hall', 'Ahmedabad', $1, $2) returning id`,
  [new Date(Date.now() - 3 * day).toISOString(), new Date(Date.now() - 2 * day).toISOString()])).rows[0].id;
  r = await call('GET', '/events');
  ok('ongoing multi-day event stays listed, finished one does not', r.json.events.some((e) => e.id === ongoing)
    && !r.json.events.some((e) => e.id === finished), JSON.stringify(r.json.events.map((e) => e.title)));
  r = await call('GET', '/events?when=past');
  ok('past events list', r.status === 200 && r.json.events.length === 1 && r.json.events[0].id === finished, JSON.stringify(r.json));
  r = await call('GET', '/events?type=multi_day');
  ok('events filtered by type', r.json.events.length === 1 && r.json.events[0].id === ongoing, JSON.stringify(r.json.events.map((e) => e.title)));
  r = await call('GET', `/events/${finished}`);
  ok('past event page: no bookable dates', r.status === 200 && r.json.event.dates.length === 0 && Array.isArray(r.json.event.all_dates));
  r = await call('GET', '/events/trending');
  ok('trending is empty without bookings (nothing made up)', r.status === 200 && r.json.events.length === 0, JSON.stringify(r.json));
  await client.query(`delete from app_events where id = any($1)`, [[ongoing, finished]]);

  // ---- shop order
  r = await call('POST', '/bookings', { kind: 'shop_order', shopId: cityMart.id, addressId: home,
    items: [{ productId: rice.id, quantity: 2 }, { productId: dal.id, quantity: 1 }, { productId: rice.id, quantity: 1 }] }, token);
  ok('shop order priced on server (3x120 + 160 + 20 fee = 540)', r.status === 201 && Number(r.json.booking.total) === 540
    && r.json.booking.items.length === 2 && /^PW-[A-Z0-9]{6}$/.test(r.json.booking.reference), JSON.stringify(r).slice(0, 400));
  ok('shop order waits for the shop to accept', r.json.booking.status === 'pending', r.json.booking.status);
  const order = r.json.booking;
  const bakeryProduct = (await client.query(`select id from app_products where name='Brown Bread'`)).rows[0].id;
  r = await call('POST', '/bookings', { kind: 'shop_order', shopId: cityMart.id, addressId: home, items: [{ productId: bakeryProduct, quantity: 1 }] }, token);
  ok('product from other shop rejected', r.status === 400);
  r = await call('POST', '/bookings', { kind: 'shop_order', shopId: cityMart.id, items: [{ productId: rice.id, quantity: 1 }] }, token);
  ok('order needs address', r.status === 400);

  // ---- stock counts (Phase 3)
  await client.query(`update app_products set stock_qty = 3 where id = $1`, [dal.id]);
  r = await call('POST', '/bookings', { kind: 'shop_order', shopId: cityMart.id, addressId: home, items: [{ productId: dal.id, quantity: 2 }] }, token);
  const stockOrder = r.json.booking;
  let stock = (await client.query(`select stock_qty, in_stock from app_products where id = $1`, [dal.id])).rows[0];
  ok('an order takes stock (3 -> 1)', r.status === 201 && stock.stock_qty === 1 && stock.in_stock === true, JSON.stringify(stock));
  r = await call('POST', '/bookings', { kind: 'shop_order', shopId: cityMart.id, addressId: home,
    items: [{ productId: rice.id, quantity: 1 }, { productId: dal.id, quantity: 2 }] }, token);
  stock = (await client.query(`select stock_qty from app_products where id = $1`, [dal.id])).rows[0];
  ok('not enough stock: whole order refused, nothing taken', r.status === 409 && /Toor Dal/.test(r.json.error) && stock.stock_qty === 1, JSON.stringify(r.json));
  r = await call('POST', '/bookings', { kind: 'shop_order', shopId: cityMart.id, addressId: home, items: [{ productId: dal.id, quantity: 1 }] }, token);
  const lastPiece = r.json.booking;
  stock = (await client.query(`select stock_qty, in_stock from app_products where id = $1`, [dal.id])).rows[0];
  ok('last piece sold: product goes out of stock', r.status === 201 && stock.stock_qty === 0 && stock.in_stock === false, JSON.stringify(stock));
  r = await call('POST', `/bookings/${lastPiece.id}/cancel`, null, token);
  stock = (await client.query(`select stock_qty, in_stock from app_products where id = $1`, [dal.id])).rows[0];
  ok('cancelling gives the stock back', r.status === 200 && stock.stock_qty === 1 && stock.in_stock === true, JSON.stringify(stock));
  await call('POST', `/bookings/${stockOrder.id}/cancel`, null, token);
  await client.query(`update app_products set stock_qty = null where id = $1`, [dal.id]);

  // ---- service booking
  const svc = services.find((s) => s.name === 'Fan & Light Repair');
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, scheduledAt: new Date().toISOString() }, token);
  ok('service time in past rejected', r.status === 400);
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, scheduledAt: new Date(Date.now() + 86400000).toISOString() }, token);
  ok('service booked', r.status === 201 && Number(r.json.booking.total) === 199);
  ok('service request waits for the provider', r.json.booking.status === 'pending', r.json.booking.status);

  // ---- working hours (Phase 3, India time)
  const istDay = (d) => ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'][new Date(d.getTime() + 5.5 * 3600e3).getUTCDay()];
  const at = (daysAhead, hh) => {
    const d = new Date(Date.now() + daysAhead * 864e5);
    const ist = new Date(d.getTime() + 5.5 * 3600e3);
    return new Date(Date.UTC(ist.getUTCFullYear(), ist.getUTCMonth(), ist.getUTCDate(), hh, 0) - 5.5 * 3600e3);
  };
  const open = at(2, 10);
  await client.query(`update app_services set working_hours = $2 where id = $1`, [svc.id, JSON.stringify({ [istDay(open)]: ['09:00', '18:00'] })]);
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, scheduledAt: at(2, 20).toISOString() }, token);
  ok('service outside working hours refused', r.status === 400 && /works 09:00/.test(r.json.error), JSON.stringify(r.json));
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, scheduledAt: at(3, 10).toISOString() }, token);
  ok('service on a closed day refused', r.status === 400 && /does not work/.test(r.json.error), JSON.stringify(r.json));
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, scheduledAt: open.toISOString() }, token);
  ok('service inside working hours booked', r.status === 201, JSON.stringify(r.json));
  await call('POST', `/bookings/${r.json.booking.id}/cancel`, null, token);
  await client.query(`update app_services set working_hours = null, service_location = 'provider' where id = $1`, [svc.id]);
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, scheduledAt: open.toISOString() }, token);
  ok('at the provider\'s place no address is needed', r.status === 201, JSON.stringify(r.json));
  await call('POST', `/bookings/${r.json.booking.id}/cancel`, null, token);
  await client.query(`update app_services set service_location = 'customer' where id = $1`, [svc.id]);

  // ---- event seats + cancel
  const pottery = events.find((e) => e.title === 'Pottery for Beginners');
  const me = (await call('GET', '/me', null, token)).json.user;
  r = await call('POST', '/bookings', { kind: 'event', eventId: pottery.id, quantity: 3 }, token);
  ok('paid tickets cannot be booked as pay-at-venue', r.status === 400 && /Paytm \/ UPI/.test(r.json.error), JSON.stringify(r.json));
  r = await call('POST', '/bookings', { kind: 'event', eventId: pottery.id, quantity: 3, paymentMethod: 'wallet' }, token);
  ok('paid ticket needs enough Passwala Pay balance', r.status === 400 && /Passwala Pay balance/.test(r.json.error), JSON.stringify(r.json));
  await client.query(`select app_apply_wallet_change($1, 5000, 'credit', 'Test top-up')`, [me.id]);
  // Booking window and publication status
  await client.query(`update app_events set booking_closes_at = now() - interval '1 minute' where id=$1`, [pottery.id]);
  r = await call('POST', '/bookings', { kind: 'event', eventId: pottery.id, quantity: 1, paymentMethod: 'wallet' }, token);
  ok('booking closed after the deadline', r.status === 409 && /closed/.test(r.json.error), JSON.stringify(r.json));
  await client.query(`update app_events set booking_closes_at = null, booking_opens_at = now() + interval '1 day' where id=$1`, [pottery.id]);
  r = await call('POST', '/bookings', { kind: 'event', eventId: pottery.id, quantity: 1, paymentMethod: 'wallet' }, token);
  ok('booking not open before its start', r.status === 409 && /not opened/.test(r.json.error), JSON.stringify(r.json));
  await client.query(`update app_events set booking_opens_at = null where id=$1`, [pottery.id]);
  r = await call('POST', '/bookings', { kind: 'event', eventId: pottery.id, quantity: 3, paymentMethod: 'wallet' }, token);
  const evBooking = r.json.booking;
  let seats = (await client.query(`select available_seats from app_events where id=$1`, [pottery.id])).rows[0].available_seats;
  ok('event booking takes seats (20 -> 17)', r.status === 201 && seats === 17 && Number(evBooking.total) === 2397, JSON.stringify(r).slice(0, 300));
  ok('event ticket is confirmed at once', evBooking.status === 'confirmed');
  r = await call('POST', `/bookings/${evBooking.id}/cancel`, null, token);
  seats = (await client.query(`select available_seats from app_events where id=$1`, [pottery.id])).rows[0].available_seats;
  ok('cancel gives seats back', r.status === 200 && r.json.booking.status === 'cancelled' && seats === 20);
  ok('cancelled ticket is refunded to Passwala Pay', r.json.booking.payment_status === 'refunded', r.json.booking.payment_status);
  ok('cancelled ticket is refunded to Passwala Pay', r.json.booking.payment_status === 'refunded');
  r = await call('POST', `/bookings/${evBooking.id}/cancel`, null, token); ok('double cancel blocked', r.status === 409);

  // ---- last seats race
  await client.query(`update app_events set available_seats = 2 where id=$1`, [pottery.id]);
  const race = await Promise.all(Array.from({ length: 6 }, () => call('POST', '/bookings', { kind: 'event', eventId: pottery.id, quantity: 1, paymentMethod: 'wallet' }, token)));
  seats = (await client.query(`select available_seats from app_events where id=$1`, [pottery.id])).rows[0].available_seats;
  ok('6 people, 2 seats: exactly 2 bookings', race.filter((x) => x.status === 201).length === 2 && race.filter((x) => x.status === 409).length === 4 && seats === 0,
    JSON.stringify(race.map((x) => x.status)));
  r = await call('GET', '/events/trending');
  ok('trending ranks by real tickets sold', r.status === 200 && r.json.events[0]?.id === pottery.id && r.json.events[0].recent_tickets === 2,
    JSON.stringify(r.json).slice(0, 300));

  // ---- wallet (start again from an empty wallet)
  await client.query(`update app_users set wallet_balance = 0 where id=$1`, [me.id]);
  await client.query(`delete from app_wallet_transactions where user_id=$1`, [me.id]);
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, paymentMethod: 'wallet', scheduledAt: new Date(Date.now() + 86400000).toISOString() }, token);
  ok('wallet payment with 0 balance rejected', r.status === 400);
  await client.query(`select app_apply_wallet_change($1, 500, 'credit', 'Test top-up')`, [me.id]);
  r = await call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, paymentMethod: 'wallet', scheduledAt: new Date(Date.now() + 86400000).toISOString() }, token);
  let w = await call('GET', '/wallet', null, token);
  ok('wallet pays booking (500 - 199 = 301)', r.status === 201 && r.json.booking.payment_status === 'paid' && w.json.balance === 301 && w.json.transactions.length === 2, JSON.stringify(w.json).slice(0, 300));
  r = await call('POST', `/bookings/${r.json.booking.id}/cancel`, null, token);
  w = await call('GET', '/wallet', null, token);
  ok('cancel refunds wallet', r.json.booking.payment_status === 'refunded' && w.json.balance === 500);
  const before = (await client.query(`select count(*) from app_bookings`)).rows[0].count;
  r = await call('POST', '/bookings', { kind: 'service', serviceId: services.find((s) => s.name === 'Full Home Deep Cleaning').id, addressId: home, paymentMethod: 'wallet', scheduledAt: new Date(Date.now() + 86400000).toISOString() }, token);
  const after = (await client.query(`select count(*) from app_bookings`)).rows[0].count;
  ok('too costly for wallet: rejected, nothing left behind', r.status === 400 && before === after);

  // ---- coupons
  await client.query(`insert into app_coupons (code, discount_type, value, applies_to) values ('SAVE50', 'flat', 50, 'service');
    insert into app_coupons (code, discount_type, value, max_discount, total_limit, per_user_limit) values ('TEN', 'percent', 10, 15, 1, 5);
    insert into app_coupons (code, discount_type, value, min_order) values ('BIG', 'flat', 50, 5000);
    insert into app_coupons (code, discount_type, value, show_in_app) values ('SECRET1', 'flat', 5, false);
    insert into app_coupons (code, discount_type, value, starts_at, ends_at) values ('OLD1', 'flat', 5, now() - interval '2 days', now() - interval '1 day')`.replace("('TEN'", "('TEN10'").replace("('BIG'", "('BIG50'"));
  const soon = () => new Date(Date.now() + 86400000).toISOString();
  const bookSvc = (extra) => call('POST', '/bookings', { kind: 'service', serviceId: svc.id, addressId: home, scheduledAt: soon(), ...extra }, token);
  r = await call('GET', '/coupons?kind=event', null, token);
  ok('coupons: list hides private, expired and other kinds', r.status === 200 && r.json.coupons.map((c) => c.code).sort().join() === 'BIG50,TEN10', JSON.stringify(r.json));
  r = await call('POST', '/coupons/check', { code: ' save50 ', kind: 'service', amount: 199 }, token);
  ok('coupons: check shows the saving', r.status === 200 && r.json.discount === 50 && r.json.total === 149, JSON.stringify(r.json));
  r = await call('POST', '/coupons/check', { code: 'SAVE50', kind: 'service', amount: 199 });
  ok('coupons: login needed', r.status === 401);
  for (const [c, kind, re] of [['NOPE99', 'service', /not valid/], ['OLD1', 'service', /expired/], ['BIG50', 'service', /at least ₹5000/], ['SAVE50', 'event', /only for services/]]) {
    r = await call('POST', '/coupons/check', { code: c, kind, amount: 199 }, token);
    ok(`coupons: ${c} refused with a clear reason`, r.status === 400 && re.test(r.json.error), JSON.stringify(r.json));
  }
  r = await bookSvc({ couponCode: 'save50', paymentMethod: 'wallet' });
  w = await call('GET', '/wallet', null, token);
  ok('coupons: wallet pays 149, not 199', r.status === 201 && r.json.booking.total === 149 && r.json.booking.discount === 50 && r.json.booking.coupon_code === 'SAVE50'
    && r.json.booking.payment_status === 'paid' && w.json.balance === 351, JSON.stringify(r.json).slice(0, 300));
  const withCoupon = r.json.booking.id;
  r = await bookSvc({ couponCode: 'SAVE50' });
  ok('coupons: one use per customer', r.status === 400 && /already used/.test(r.json.error), JSON.stringify(r.json));
  await call('POST', `/bookings/${withCoupon}/cancel`, null, token);
  w = await call('GET', '/wallet', null, token);
  ok('coupons: cancel refunds only what was paid', w.json.balance === 500, w.json.balance);
  r = await bookSvc({ couponCode: 'SAVE50' });
  ok('coupons: usable again after cancel, cash total is lower', r.status === 201 && r.json.booking.total === 149 && r.json.booking.payment_status === 'pending', JSON.stringify(r.json).slice(0, 300));
  await call('POST', `/bookings/${r.json.booking.id}/cancel`, null, token);
  const nBefore = (await client.query(`select count(*) n from app_bookings`)).rows[0].n;
  const last = await Promise.all([bookSvc({ couponCode: 'TEN10' }), bookSvc({ couponCode: 'TEN10' }), bookSvc({ couponCode: 'TEN10' })]);
  const won = last.filter((x) => x.status === 201);
  ok('coupons: last use goes to one booking only, others leave nothing behind', won.length === 1 && won[0].json.booking.discount === 15
    && Number((await client.query(`select count(*) n from app_bookings`)).rows[0].n) === Number(nBefore) + 1, JSON.stringify(last.map((x) => [x.status, x.json.error])));
  if (won[0]) await call('POST', `/bookings/${won[0].json.booking.id}/cancel`, null, token);

  r = await call('GET', '/bookings?status=active', null, token);
  ok('my bookings list', r.status === 200 && r.json.bookings.length >= 3 && r.json.bookings.every((b) => ['pending', 'confirmed', 'in_progress'].includes(b.status)));
  r = await call('GET', `/bookings/${order.id}`, null, token); ok('booking detail with shop and address', r.json.booking.shop?.name === 'City Mart Supermarket' && r.json.booking.address?.id === home);

  // ---- saved, reviews, notifications, support
  r = await call('POST', '/saved', { itemType: 'shop', itemId: cityMart.id }, token);
  r = await call('POST', '/saved', { itemType: 'shop', itemId: cityMart.id }, token);
  ok('save twice is fine', r.status === 201);
  r = await call('GET', '/saved', null, token); ok('saved list', r.json.shops.length === 1);
  r = await call('DELETE', `/saved/shop/${cityMart.id}`, null, token);
  r = await call('GET', '/saved', null, token); ok('unsave', r.json.shops.length === 0);
  r = await call('POST', '/reviews', { targetType: 'shop', targetId: cityMart.id, rating: 3, comment: 'ok' }, token);
  r = await call('POST', '/reviews', { targetType: 'shop', targetId: cityMart.id, rating: 4, comment: 'better' }, token);
  const shopRow = (await client.query(`select rating, rating_count from app_shops where id=$1`, [cityMart.id])).rows[0];
  ok('review updates shop rating (one review per user)', r.status === 201 && Number(shopRow.rating) === 4 && shopRow.rating_count === 1, JSON.stringify(shopRow));
  r = await call('GET', `/reviews?targetType=shop&targetId=${cityMart.id}`); ok('public reviews list', r.json.reviews[0]?.user?.full_name === 'Karan D');
  r = await call('GET', '/notifications', null, token);
  ok('notifications created', r.json.notifications.length >= 5 && r.json.unread >= r.json.notifications.length);
  await call('POST', '/notifications/read-all', null, token);
  r = await call('GET', '/notifications', null, token); ok('mark all read', r.json.unread === 0);
  r = await call('POST', '/support/tickets', { subject: 'Late order', description: 'Order is late' }, token);
  ok('support ticket', r.status === 201 && /^TKT-/.test(r.json.ticket.reference));

  // ---- another user cannot see my data
  r = await call('POST', '/auth/send-otp', { phone: '9123456780' });
  const t2 = (await call('POST', '/auth/verify-otp', { phone: '9123456780', otp: r.json.otp })).json.token;
  r = await call('GET', `/bookings/${order.id}`, null, t2); ok('other user cannot read my booking', r.status === 404);
  r = await call('POST', `/bookings/${order.id}/cancel`, null, t2); ok('other user cannot cancel my booking', r.status === 404);
  r = await call('DELETE', `/me/addresses/${home}`, null, t2); ok('other user cannot delete my address', r.status === 404);

  // ---- anon key is locked out (RLS). Only exists with PostgREST.
  if (!DIRECT) {
  const anon = jwt({ role: 'anon' });
  const ar = await fetch(`http://127.0.0.1:${PROXY_PORT}/rest/v1/app_users?select=*`, { headers: { apikey: anon, Authorization: `Bearer ${anon}` } });
  const arows = await ar.json();
  ok('public anon key is refused', ar.status === 401 || ar.status === 403, JSON.stringify(arows).slice(0, 200));
  const rpc = await fetch(`http://127.0.0.1:${PROXY_PORT}/rest/v1/rpc/app_apply_wallet_change`, { method: 'POST',
    headers: { apikey: anon, Authorization: `Bearer ${anon}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_user_id: me.id, p_amount: 100000, p_type: 'credit', p_description: 'hack' }) });
  ok('public anon key cannot add wallet money', rpc.status >= 400, String(rpc.status));
  }

  // ---- OTP brute force: 20 parallel guesses
  r = await freshOtp('9000011111');
  const realOtp = r.json.otp;
  const wrong = Array.from({ length: 20 }, (_, i) => String(100000 + i)).filter((c) => c !== realOtp);
  const guesses = await Promise.all(wrong.map((c) => call('POST', '/auth/verify-otp', { phone: '9000011111', otp: c })));
  ok('parallel guesses: only 2 counted as wrong, the 3rd locks, rest locked', guesses.filter((g) => g.status === 400).length === 2
    && guesses.filter((g) => g.status === 429).length === wrong.length - 2, JSON.stringify(guesses.map((g) => g.status)));
  r = await call('POST', '/auth/verify-otp', { phone: '9000011111', otp: realOtp });
  ok('after lock even the right OTP fails', r.status === 429);
  r = await freshOtp('9000011111'); ok('locked phone cannot get new OTP', r.status === 429);

  // ---- hourly OTP limit per phone
  const sends = [];
  for (let i = 0; i < 6; i++) sends.push((await freshOtp('9000022222')).status);
  ok('6th OTP in an hour blocked', JSON.stringify(sends) === JSON.stringify([200, 200, 200, 200, 200, 429]), JSON.stringify(sends));

  // ---- per-IP limit on OTP sending
  const ipSends = [];
  for (let i = 0; i < 11; i++) ipSends.push((await call('POST', '/auth/send-otp', { phone: `93000000${10 + i}` }, null, '10.9.9.9')).status);
  ok('11th OTP from one network blocked', ipSends.slice(0, 10).every((x) => x === 200) && ipSends[10] === 429, JSON.stringify(ipSends));

  // ---- sessions: logout one device, then all
  const devA = await login('9000033333');
  const devB = await login('9000033333');
  const devC = await login('9000033333');
  await call('POST', '/auth/logout', null, devA);
  ok('logout ends only that device', (await call('GET', '/me', null, devA)).status === 401 && (await call('GET', '/me', null, devB)).status === 200);
  await call('POST', '/auth/logout-all', null, devB);
  ok('logout-all ends every device', (await call('GET', '/me', null, devB)).status === 401 && (await call('GET', '/me', null, devC)).status === 401);
  const forged = token.split('.'); 
  const body = JSON.parse(Buffer.from(forged[1], 'base64url').toString()); body.sid = crypto.randomUUID();
  r = await call('GET', '/me', null, `${forged[0]}.${Buffer.from(JSON.stringify(body)).toString('base64url')}.${forged[2]}`);
  ok('edited token rejected', r.status === 401);

  // ---- removing the old made-up listings from a real project
  const removeDemo = fs.readFileSync(path.join(BACKEND, 'test/sql/remove_demo_data.sql'), 'utf8');
  const booked = (await client.query(`select distinct shop_id from app_bookings where shop_id is not null`)).rows.map((x) => x.shop_id);
  await client.query(removeDemo);
  await client.query(removeDemo); // safe to run again
  const left = (await client.query(`select (select count(*) from app_shops where is_active) s, (select count(*) from app_services where is_active) v,
    (select count(*) from app_events where is_active) e, (select count(*) from app_shops) all_shops, (select count(*) from app_categories) c`)).rows[0];
  ok('demo cleanup: nothing made-up stays visible, categories kept', left.s == 0 && left.v == 0 && left.e == 0 && left.c == 29, JSON.stringify(left));
  ok('demo cleanup: shops with orders are hidden, not deleted', Number(left.all_shops) === booked.length && booked.length > 0, JSON.stringify({ left, booked }));
  r = await call('GET', `/bookings/${order.id}`, null, token);
  ok('demo cleanup: old orders still open', r.status === 200 && r.json.booking.shop?.name === 'City Mart Supermarket', JSON.stringify(r).slice(0, 300));
  r = await call('GET', '/shops'); ok('demo cleanup: customer app shows no made-up shops', r.json.shops.length === 0);


  // ---- rides: prices, booking, booking for someone else
  {
    const tok = await login('9876500077');
    const pickup = { address: 'Law Garden, Ahmedabad', lat: 23.0258, lng: 72.5560 };
    const drop = { address: 'Airport, Ahmedabad', lat: 23.0772, lng: 72.6347 };
    r = await call('GET', '/rides/quote?pickupLat=23.0258&pickupLng=72.5560&dropLat=23.0772&dropLng=72.6347');
    ok('rides: login is needed', r.status === 401, JSON.stringify(r.json));
    r = await call('GET', '/rides/quote?pickupLat=23.0258&pickupLng=72.5560&dropLat=23.0772&dropLng=72.6347', null, tok);
    ok('rides: quote has the 3 vehicles and a distance', r.status === 200 && r.json.quotes.length === 3 && r.json.distanceKm > 8 && r.json.distanceKm < 20, JSON.stringify(r.json));
    const q = Object.fromEntries(r.json.quotes.map((x) => [x.vehicleType, x.fare]));
    ok('rides: bike is cheaper than auto, auto than car', q.bike < q.auto && q.auto < q.car, JSON.stringify(q));
    r = await call('GET', '/rides/quote?pickupLat=23.0&pickupLng=72.5&dropLat=23.0&dropLng=72.5', null, tok);
    ok('rides: same pickup and drop refused', r.status === 400, JSON.stringify(r.json));
    r = await call('GET', '/rides/quote?pickupLat=51.5&pickupLng=-0.1&dropLat=23.0&dropLng=72.5', null, tok);
    ok('rides: a place outside India is refused', r.status === 400, JSON.stringify(r.json));
    r = await call('GET', '/rides/quote?pickupLat=23.0258&pickupLng=72.5560&dropLat=28.6&dropLng=77.2', null, tok);
    ok('rides: a ride longer than the limit is refused', r.status === 400, JSON.stringify(r.json));

    // Admin price change is used at once.
    await client.query(`insert into app_ride_settings (key, value) values ('pricing', $1) on conflict (key) do update set value = excluded.value`, [JSON.stringify({
      enabled: true, roadFactor: 1, maxKm: 60,
      vehicles: { bike: { baseFare: 0, perKm: 10, minFare: 30 }, auto: { baseFare: 0, perKm: 12, minFare: 40 }, car: { baseFare: 0, perKm: 20, minFare: 70 } },
      timeRules: [{ label: 'All day test', from: '00:00', to: '23:59', multiplier: 2 }],
    })]);
    r = await call('GET', '/rides/quote?pickupLat=23.0258&pickupLng=72.5560&dropLat=23.0772&dropLng=72.6347', null, tok);
    const km = r.json.distanceKm;
    ok('rides: fare follows the admin prices and the time rule', r.json.quotes.find((x) => x.vehicleType === 'bike').fare === Math.max(30, Math.round(10 * km * 2)) && r.json.surge?.label === 'All day test', JSON.stringify(r.json));
    await client.query(`update app_ride_settings set value = jsonb_set(value, '{timeRules}', '[]') where key = 'pricing'`);

    r = await call('POST', '/rides', { vehicleType: 'bike', pickup, drop, fare: 1 }, tok);
    ok('rides: booked; the fare is the server one, not the app one', r.status === 201 && r.json.ride.fare === Math.max(30, Math.round(10 * r.json.ride.distanceKm)) && r.json.ride.status === 'requested', JSON.stringify(r.json));
    const rideId = r.json.ride.id;
    ok('rides: the start code is not shown while waiting', r.json.ride.otp === null);
    r = await call('POST', '/rides', { vehicleType: 'bike', pickup, drop }, tok);
    ok('rides: only one ride at a time', r.status === 409, JSON.stringify(r.json));
    r = await call('GET', '/rides/active', null, tok);
    ok('rides: active ride is returned', r.json.ride?.id === rideId, JSON.stringify(r.json));
    const tok2 = await login('9876500078');
    r = await call('GET', `/rides/${rideId}`, null, tok2);
    ok("rides: nobody else can open my ride", r.status === 404, JSON.stringify(r.json));
    r = await call('POST', `/rides/${rideId}/cancel`, {}, tok);
    ok('rides: cancel works', r.status === 200 && r.json.ride.status === 'cancelled' && r.json.ride.cancelledBy === 'customer', JSON.stringify(r.json));
    r = await call('POST', `/rides/${rideId}/cancel`, {}, tok);
    ok('rides: a closed ride cannot be cancelled again', r.status === 409, JSON.stringify(r.json));

    r = await call('POST', '/rides', { vehicleType: 'car', pickup, drop, forOther: true, passenger: { name: 'Meena Shah', phone: '12345' } }, tok);
    ok('rides: for someone else needs a real phone number', r.status === 400, JSON.stringify(r.json));
    r = await call('POST', '/rides', { vehicleType: 'car', pickup, drop, forOther: true, passenger: { name: '', phone: '9898989898' } }, tok);
    ok('rides: for someone else needs a name', r.status === 400, JSON.stringify(r.json));
    r = await call('POST', '/rides', { vehicleType: 'car', pickup, drop, forOther: true, passenger: { name: 'Meena Shah', phone: '98989 89898' } }, tok);
    ok('rides: booked for someone else with name and phone', r.status === 201 && r.json.ride.forOther && r.json.ride.passenger.name === 'Meena Shah' && r.json.ride.passenger.phone === '9898989898', JSON.stringify(r.json));
    await call('POST', `/rides/${r.json.ride.id}/cancel`, {}, tok);
    r = await call('POST', '/rides', { vehicleType: 'plane', pickup, drop }, tok);
    ok('rides: unknown vehicle refused', r.status === 400, JSON.stringify(r.json));

    // A request nobody takes closes itself.
    r = await call('POST', '/rides', { vehicleType: 'auto', pickup, drop }, tok);
    await client.query(`update app_rides set created_at = now() - interval '11 minutes' where id = $1`, [r.json.ride.id]);
    r = await call('GET', '/rides/active', null, tok);
    ok('rides: a request nobody takes closes after 10 minutes', r.json.ride === null, JSON.stringify(r.json));
    await client.query(`update app_ride_settings set value = jsonb_set(value, '{enabled}', 'false') where key = 'pricing'`);
    r = await call('POST', '/rides', { vehicleType: 'bike', pickup, drop }, tok);
    ok('rides: admin can pause booking', r.status === 503, JSON.stringify(r.json));
    await client.query(`delete from app_ride_settings`);

    // Place search
    r = await call('GET', '/places/search?q=law%20garden', null, tok);
    ok('places: search gives places with coordinates', r.status === 200 && r.json.places.length >= 1 && r.json.places[0].name === 'Law Garden' && typeof r.json.places[0].lat === 'number', JSON.stringify(r.json));
    r = await call('GET', '/places/search?q=a', null, tok);
    ok('places: too short a text is refused', r.status === 400, JSON.stringify(r.json));
    r = await call('GET', '/places/search?q=nowhere%20land', null, tok);
    ok('places: nothing found gives an empty list', r.status === 200 && r.json.places.length === 0, JSON.stringify(r.json));
    r = await call('GET', '/places/reverse?lat=23.03&lng=72.56', null, tok);
    ok('places: a tap on the map gives an address', r.status === 200 && /Ashram Road/.test(r.json.place.address), JSON.stringify(r.json));
    r = await call('GET', '/places/search?q=law%20garden');
    ok('places: login is needed', r.status === 401);
  }

  // ---- photos: small copies from this server
  if (DIRECT) {
    const sharp = (await import('sharp')).default;
    const noise = crypto.randomBytes(400 * 533 * 3); // a photo that does not compress to nothing
    const big = await sharp(noise, { raw: { width: 400, height: 533, channels: 3 } }).resize(1600, 2133).jpeg({ quality: 82 }).toBuffer();
    const owner = (await client.query(`insert into app_vendors (phone, full_name, business_name, vendor_type) values ('9000000077', 'Photo Owner', 'Photo Shop', 'shop') returning id`)).rows[0].id;
    const put = async (type, data) => (await client.query('insert into app_media (vendor_id, content_type, data) values ($1, $2, $3) returning id', [owner, type, data])).rows[0].id;
    const photo = await put('image/jpeg', big);
    const get = async (id, q = '') => { const x = await fetch(`${B}/media/${id}${q}`); return { status: x.status, headers: x.headers, buf: Buffer.from(await x.arrayBuffer()) }; };
    const small = await get(photo, '?w=480');
    const wide = (b) => sharp(b).metadata().then((m) => m.width);
    ok('photos: a card gets a small copy', small.status === 200 && small.headers.get('content-type') === 'image/webp' && await wide(small.buf) === 480 && small.buf.length < big.length / 4, `${big.length} → ${small.buf.length}`);
    ok('photos: kept by the phone for a year', /max-age=31536000/.test(small.headers.get('cache-control')));
    ok('photos: without a size it is at most 1080 wide', await wide((await get(photo)).buf) === 1080);
    ok('photos: odd sizes never make new copies', await wide((await get(photo, '?w=99999')).buf) === 1080 && await wide((await get(photo, '?w=7')).buf) === 480 && await wide((await get(photo, '?w=abc')).buf) === 1080);
    const many = await Promise.all(Array.from({ length: 12 }, () => get(photo, '?w=480')));
    ok('photos: many at once get the same picture', many.every((m) => m.buf.equals(small.buf)));
    const broken = await put('image/jpeg', Buffer.from('not a picture'));
    ok('photos: one that cannot be made small is sent as it is', (await get(broken)).buf.toString() === 'not a picture');
    ok('photos: unknown and bad ids', (await get('00000000-0000-4000-8000-000000000000')).status === 404 && (await get('x')).status === 404);
    const ev = (await client.query(`insert into app_events (title, starts_at, cover_image_url) values ('Photo Night', now() + interval '3 days', $1) returning id`,
      [`https://passwala-vendor-api.onrender.com/api/vendor/media/${photo}`])).rows[0];
    r = await call('GET', `/events/${ev.id}`);
    ok('photos: events point to this server', JSON.stringify(r.json).includes(`${B}/media/${photo}`) && !JSON.stringify(r.json).includes('/api/vendor/media/'), JSON.stringify(r.json).slice(0, 300));
    await client.query('delete from app_events where id = $1', [ev.id]);
    await client.query('delete from app_vendors where id = $1', [owner]);
  }

  // ---- festival greeting
  // The seeded festivals may fall on the day this test runs (Christmas ...).
  const noFestivalToday = () => client.query(`update app_festivals set is_active = false
    where (now() at time zone 'Asia/Kolkata')::date between starts_on and ends_on`);
  await noFestivalToday().catch(() => {});
  r = await call('GET', '/festivals/today');
  ok('festivals: works before festivals.sql is run', r.status === 200 && r.json.festivals.length === 0, JSON.stringify(r.json));
  let festivalsSql = fs.readFileSync(path.join(BACKEND, 'test/sql/festivals_legacy.sql'), 'utf8');
  if (DIRECT) festivalsSql = festivalsSql.replace(/^.*from anon, authenticated;\s*$/gm, ''); // plain PostgreSQL has no such roles
  await client.query(festivalsSql);
  await client.query(festivalsSql); // safe to run twice
  await client.query(`notify pgrst, 'reload schema'`);
  await new Promise((done) => setTimeout(done, 1500));
  const fc = (await client.query(`select count(*) n, count(art) a, count(distinct art) d from app_festivals`)).rows[0];
  ok('festivals: seeded once (20 rows) when run twice', Number(fc.n) === 20, JSON.stringify(fc));
  ok('festivals: every festival has a picture, each one its own', Number(fc.a) === 20 && Number(fc.d) === 19, JSON.stringify(fc));
  const artDir = path.join(BACKEND, '..', 'assets', 'festivals');
  const missingArt = (await client.query(`select distinct art from app_festivals`)).rows.map((x) => x.art).filter((a) => !fs.existsSync(path.join(artDir, `${a}.png`)));
  ok('festivals: every picture is in the app', missingArt.length === 0, missingArt.join(','));
  const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Kolkata' }).format(new Date());
  await noFestivalToday();
  await client.query(`insert into app_festivals (name, greeting, message, emoji, theme, starts_on, ends_on)
    values ('Test Navratri', 'Happy Navratri', 'Garba!', '💃', 'rose', $1::date - 3, $1::date + 3),
           ('Test Day', 'Happy Test Day', 'Hello', '🎉', 'royal', $1::date, $1::date),
           ('Hidden Fest', 'Hidden', '', '🎉', 'royal', $1::date, $1::date),
           ('Old Fest', 'Old', '', '🎉', 'royal', $1::date - 10, $1::date - 1)`, [today]);
  await client.query(`update app_festivals set is_active = false where name = 'Hidden Fest'`);
  r = await call('GET', '/festivals/today');
  const names = (r.json?.festivals || []).map((f) => f.name);
  ok('festivals: today first, then the longer one; hidden and past left out',
    r.status === 200 && r.json.today === today && names[0] === 'Test Day' && names[1] === 'Test Navratri' && names.length === 2, JSON.stringify(r.json));
  ok('festivals: card fields sent', r.json.festivals[0].greeting === 'Happy Test Day' && r.json.festivals[0].emoji === '🎉' && r.json.festivals[0].theme === 'royal' && 'art' in r.json.festivals[0]);
  // A database where the old festivals.sql (without pictures) was run.
  await client.query(`alter table app_festivals rename column art to art_old`);
  await client.query(`notify pgrst, 'reload schema'`);
  await new Promise((done) => setTimeout(done, 1500));
  r = await call('GET', '/festivals/today');
  ok('festivals: still greets before the picture column exists', r.status === 200 && r.json.festivals[0]?.name === 'Test Day', JSON.stringify(r.json));
  await client.query(`alter table app_festivals rename column art_old to art`);
  await client.query(`notify pgrst, 'reload schema'`);
  await new Promise((done) => setTimeout(done, 1500));
  let badDates = null;
  try { await client.query(`insert into app_festivals (name, greeting, starts_on, ends_on) values ('Bad', 'Bad', '2027-01-10', '2027-01-01')`); }
  catch (err) { badDates = err.message; }
  ok('festivals: end before start refused by the database', Boolean(badDates));
  await client.query(`delete from app_festivals where name in ('Test Navratri', 'Test Day', 'Hidden Fest', 'Old Fest')`);

  // ---- delete account
  r = await call('DELETE', '/me', null, token); ok('delete needs confirmation', r.status === 400);
  r = await call('DELETE', '/me', { confirm: 'DELETE' }, token);
  ok('delete without a code is refused', r.status === 400, JSON.stringify(r.json));
  r = await call('GET', '/me', null, token); ok('account still there without a code', r.status === 200);
  // A login OTP for the same number must not delete the account.
  r = await freshOtp('9876543210'); const loginOtp = r.json.otp;
  r = await call('DELETE', '/me', { confirm: 'DELETE', otp: loginOtp }, token);
  ok('login OTP cannot delete the account', r.status === 400, JSON.stringify(r.json));
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9876543210'`);
  r = await call('POST', '/me/delete/send-code', {}, token);
  const delOtp = r.json?.otp;
  ok('delete code goes to own WhatsApp', r.status === 200 && r.json.via === 'whatsapp' && /^\+91 98\*{6}10$/.test(r.json.to) && /^\d{6}$/.test(delOtp), JSON.stringify(r.json));
  r = await call('DELETE', '/me', { confirm: 'DELETE', otp: delOtp === '111111' ? '222222' : '111111' }, token);
  ok('wrong delete code refused', r.status === 400);
  r = await call('GET', '/me', null, token); ok('account still there after wrong code', r.status === 200);
  r = await call('DELETE', '/me', { confirm: 'DELETE', otp: delOtp }, token);
  const erasedIn = (new Date(r.json.recoverUntil) - Date.now()) / 3600000;
  ok('right code deletes the account, erased 24 hours later', r.status === 200 && erasedIn > 23.9 && erasedIn <= 24, JSON.stringify(r.json));
  r = await call('GET', '/me', null, token); ok('deleted account token stops working', r.status === 401);
  // ---- recover within 24 hours
  const resend = () => client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes', send_count = 0 where phone = '9876543210'`);
  const oldId = (await client.query(`select id from app_users where phone = '9876543210'`)).rows[0]?.id;
  const kept = async () => (await client.query('select (select count(*)::int from app_bookings where user_id = $1) b, (select count(*)::int from app_users where id = $1) u', [oldId])).rows[0];
  const dataBefore = await kept();
  ok('deleted account keeps its data for now', Boolean(oldId) && dataBefore.u === 1 && dataBefore.b > 0, JSON.stringify(dataBefore));
  await resend();
  r = await call('POST', '/auth/send-otp', { phone: '9876543210', purpose: 'signup' });
  ok('deleted number: sign up says recover or wait', r.status === 409 && r.json.code === 'ACCOUNT_DELETED' && /create a new account after/.test(r.json.error), JSON.stringify(r.json));
  r = await call('POST', '/auth/send-otp', { phone: '9876543210', purpose: 'login' });
  const recOtp = r.json?.otp;
  ok('deleted number: login sends an OTP', r.status === 200 && /^\d{6}$/.test(recOtp), JSON.stringify(r.json));
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp: recOtp, purpose: 'login' });
  ok('login asks before recovering', r.status === 409 && r.json.code === 'ACCOUNT_DELETED' && Boolean(r.json.recoverUntil) && !r.json.token, JSON.stringify(r.json));
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp: recOtp === '111111' ? '222222' : '111111', purpose: 'login', recover: true });
  ok('a wrong OTP cannot recover the account', r.status === 400, JSON.stringify(r.json));
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp: recOtp, purpose: 'login', recover: true });
  ok('same OTP with recover opens the old account', r.status === 200 && r.json.isNewUser === false && r.json.user.id === oldId, JSON.stringify(r.json));
  const token2 = r.json.token;
  r = await call('GET', '/me', null, token2); ok('recovered account works', r.status === 200);
  const dataAfter = await kept();
  ok('recovered account has all its data', dataAfter.b === dataBefore.b, JSON.stringify(dataAfter));
  // ---- delete again; nothing is erased one hour before the time, all of it after
  await resend();
  r = await call('POST', '/me/delete/send-code', {}, token2);
  r = await call('DELETE', '/me', { confirm: 'DELETE', otp: r.json.otp }, token2);
  ok('recovered account can be deleted again', r.status === 200, JSON.stringify(r.json));
  await client.query(`update app_users set deleted_at = now() - interval '23 hours' where id = $1`, [oldId]);
  const { purgeExpired } = await import('../src/lib/deletion.js');
  await purgeExpired();
  ok('after 23 hours it can still be recovered', (await kept()).u === 1);
  await client.query(`update app_users set deleted_at = now() - interval '25 hours' where id = $1`, [oldId]);
  // 24 hours after deleting, the number has no account: it must sign up again.
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9876543210'`);
  r = await call('POST', '/auth/send-otp', { phone: '9876543210', purpose: 'login' });
  ok('deleted number: login refused, asks to create account', r.status === 404 && r.json.code === 'NO_ACCOUNT', JSON.stringify(r.json));
  r = await call('POST', '/auth/send-otp', { phone: '9876543210', purpose: 'signup' });
  const signOtp = r.json?.otp;
  const erased = await kept();
  ok('after 24 hours the old data is erased', erased.u === 0 && erased.b === 0, JSON.stringify(erased));
  ok('deleted number: sign up sends OTP', r.status === 200 && /^\d{6}$/.test(signOtp), JSON.stringify(r.json));
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp: signOtp, purpose: 'login' });
  ok('login verify cannot create an account', r.status === 404 && r.json.code === 'NO_ACCOUNT');
  r = await call('POST', '/auth/verify-otp', { phone: '9876543210', otp: signOtp, purpose: 'signup', fullName: 'Karan Again' });
  ok('sign up creates a fresh account', r.status === 200 && r.json.isNewUser === true && r.json.user.displayName === 'Karan Again' && r.json.user.id !== oldId, JSON.stringify(r.json));
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9876543210'`);
  r = await call('POST', '/auth/send-otp', { phone: '9876543210', purpose: 'signup' });
  ok('sign up with an existing number says log in', r.status === 409 && r.json.code === 'ACCOUNT_EXISTS');
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9876543210'`);
  r = await call('POST', '/auth/send-otp', { phone: '9876543210', purpose: 'login' });
  ok('login works again for the new account', r.status === 200, JSON.stringify(r.json));
  // An account with no mobile gets the code on its verified email.
  const mailOnly = (await client.query(`insert into app_users (email, email_verified_at, full_name) values ('mailonly@example.com', now(), 'Mail Only') returning id`)).rows[0].id;
  const mailSession = (await client.query(`insert into app_sessions (user_id, expires_at) values ($1, now() + interval '1 day') returning id`, [mailOnly])).rows[0].id;
  const mailToken = (await import('../src/lib/token.js')).createToken(mailOnly, mailSession);
  if (mailToken) {
    r = await call('POST', '/me/delete/send-code', {}, mailToken);
    ok('no mobile: delete code goes to email', r.status === 200 && r.json.via === 'email' && r.json.to === 'm•••@example.com', JSON.stringify(r.json));
    r = await call('DELETE', '/me', { confirm: 'DELETE', otp: r.json.otp }, mailToken);
    ok('email code deletes the account', r.status === 200, JSON.stringify(r.json));
  }

  // ---- website pages and delete without the app (Play Store links)
  {
    const SITE = `http://127.0.0.1:${API_PORT}`;
    for (const p of ['/privacy', '/terms', '/delete-account']) {
      const pg = await fetch(SITE + p);
      const html = await pg.text();
      ok(`web page ${p} is served`, pg.status === 200 && html.includes('Passwala') && /script-src 'self'/.test(pg.headers.get('content-security-policy') || ''), pg.status);
    }
    ok('delete page script is served', (await fetch(`${SITE}/delete-account.js`)).status === 200);

    // Shared event links open the app (App Links) or show the event page.
    const shareId = (await client.query(`insert into app_events (title, venue, city, starts_at)
      values ('Share Test Night', 'Hall', 'Ahmedabad', now() + interval '5 days') returning id`)).rows[0].id;
    const sp = await fetch(`${SITE}/e/${shareId}`);
    const shtml = await sp.text();
    ok('shared event link shows the event with a preview', sp.status === 200 && shtml.includes('Share Test Night')
      && shtml.includes('og:title') && shtml.includes('intent://event/'), sp.status);
    const gone = await (await fetch(`${SITE}/e/not-an-id`)).text();
    ok('unknown shared link says the event is gone', /no longer available/.test(gone));
    const al = await (await fetch(`${SITE}/.well-known/assetlinks.json`)).json();
    ok('assetlinks.json verifies the app', al[0]?.target?.package_name === 'com.passwala.passwala'
      && al[0].target.sha256_cert_fingerprints.length >= 1, JSON.stringify(al));
    await login('9123400001');
    r = await call('POST', '/web/delete/send-code', { phone: '9000000009' });
    ok('web delete: unknown number gets the same answer and no code', r.status === 200 && !r.json.otp && /If a Passwala account/.test(r.json.message), JSON.stringify(r.json));
    await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9123400001'`);
    r = await call('POST', '/web/delete/send-code', { phone: '9123400001' });
    ok('web delete: code sent on WhatsApp', r.status === 200 && r.json.otp, JSON.stringify(r.json));
    const webCode = r.json.otp;
    r = await call('POST', '/auth/verify-otp', { phone: '9123400001', otp: webCode });
    ok('web delete: the delete code cannot log in', r.status !== 200, JSON.stringify(r.json));
    r = await call('POST', '/web/delete/confirm', { phone: '9123400001', otp: webCode === '111111' ? '222222' : '111111' });
    ok('web delete: wrong code refused', r.status === 400, JSON.stringify(r.json));
    r = await call('POST', '/web/delete/confirm', { phone: '9123400001', otp: webCode });
    ok('web delete: right code deletes the account', r.status === 200, JSON.stringify(r.json));
    const left = (await client.query(`select count(*)::int n from app_users where phone = '9123400001' and deleted_at is not null`)).rows[0].n;
    ok('web delete: account waits 24 hours to be erased', left === 1, left);
    const page = await (await fetch(`${SITE}/delete-account`)).text();
    ok('web pages show the support email and the 24 hours', page.includes('24 hours') && (await (await fetch(`${SITE}/privacy`)).text()).includes('passwalaoffcial@gmail.com'));
    r = await call('GET', '/wallet/lookup?phone=9123400001', null, await login('9123400002'));
    ok('money cannot be sent to a deleted account', r.status === 404, JSON.stringify(r.json));
  }
} catch (e) {
  ok('no crash', false, e.stack);
} finally {
  nominatim.close();
  server.close(); proxy.close(); rest.kill(); await client.end(); await pg.stop();
  const failed = results.filter(([c]) => !c).length;
  console.log(`\n${results.length - failed}/${results.length} passed`);
  process.exit(failed ? 1 : 0);
}
