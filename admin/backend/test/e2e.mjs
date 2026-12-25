// End-to-end test of the admin API against a real Postgres + PostgREST (the
// stack Supabase runs), with the customer and vendor APIs on the same
// database, so it proves that admin actions really reach both apps.
//
//   npm test                       backends talk to PostgreSQL directly
//                                  (DATABASE_URL); loads database/*.sql
//   POSTGREST_BIN=C:/tools/postgrest.exe npm test
//                                  the old Supabase path
//   SERVE=1 ... keeps all three servers running (for the web page checks).
import EmbeddedPostgres from 'embedded-postgres';
import { spawn } from 'child_process';
import http from 'http';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { fileURLToPath, pathToFileURL } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.dirname(HERE);
const ROOT = path.resolve(BACKEND, '../..');
const CUSTOMER_BACKEND = path.join(ROOT, 'passwala/backend');
const VENDOR_BACKEND = path.join(ROOT, 'vendor/backend');
const POSTGREST_BIN = process.env.POSTGREST_BIN;
const DIRECT = !POSTGREST_BIN || !fs.existsSync(POSTGREST_BIN);
const JWT_SECRET = 'test-secret-test-secret-test-secret-1234';
const PG_PORT = 54350, REST_PORT = 54351, PROXY_PORT = 54352, ADMIN_PORT = 54353, CUSTOMER_PORT = 54354, VENDOR_PORT = 54355;
const OWNER = { email: 'owner@passwala.test', password: 'Owner-pass-2026' };

const results = [];
const ok = (name, cond, extra = '') => {
  results.push([cond, name]);
  console.log(`${cond ? 'PASS' : 'FAIL'}  ${name}${cond ? '' : '  ' + String(extra).slice(0, 600)}`);
};
const show = (r) => JSON.stringify(r?.json ?? r);

function jwt(payload) {
  const h = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url');
  const p = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const s = crypto.createHmac('sha256', JWT_SECRET).update(`${h}.${p}`).digest('base64url');
  return `${h}.${p}.${s}`;
}

// ------------------------------------------------------------------ database
const dataDir = path.join(HERE, '.data');
fs.rmSync(dataDir, { recursive: true, force: true });
const pg = new EmbeddedPostgres({ databaseDir: dataDir, user: 'postgres', password: 'pw', port: PG_PORT, persistent: false, initdbFlags: ['--encoding=UTF8', '--locale=C'] });
await pg.initialise();
await pg.start();
await pg.createDatabase('app');
const client = pg.getPgClient('app');
await client.connect();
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
const ROOT_DB = path.join(ROOT, 'database');
const dbFile = (n) => fs.readFileSync(path.join(ROOT_DB, `${n}_database.sql`), 'utf8');
await client.query(dbFile('main'));
await client.query(fs.readFileSync(path.join(CUSTOMER_BACKEND, 'test/sql/test_seed.sql'), 'utf8'));
await client.query(dbFile('vendor'));
// The real file starts without numbers; the tests need one for the login code.
const adminSchema = dbFile('admin').replace('"otpPhones": [], "alertPhones": []', '"otpPhones": ["9000000099"], "alertPhones": ["9000000099"]');
let schemaError = null;
try {
  await client.query(adminSchema);
  await client.query(adminSchema); // must be safe to run twice
} catch (err) { schemaError = err.message; }
ok('admin schema runs (twice) on top of the customer and vendor schemas', !schemaError, schemaError);

// ------------------------------------------- PostgREST + Supabase-like proxy
let rest = { kill() {} }, proxy = { close() {} };
if (!DIRECT) {
fs.writeFileSync(path.join(dataDir, 'pgrst.conf'), `db-uri = "postgres://authenticator:pw@127.0.0.1:${PG_PORT}/app"
db-schemas = "public"
db-anon-role = "anon"
jwt-secret = "${JWT_SECRET}"
server-port = ${REST_PORT}
`);
rest = spawn(POSTGREST_BIN, [path.join(dataDir, 'pgrst.conf')], { stdio: 'ignore' });
proxy = http.createServer((req, res) => {
  if (req.url.startsWith('/storage/v1/')) { res.writeHead(200, { 'content-type': 'application/json' }); return res.end('{}'); }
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
process.env.JWT_SECRET = 'admin-token-secret-for-tests-only-0123456789';
process.env.ADMIN_EMAIL = OWNER.email;
process.env.ADMIN_PASSWORD = OWNER.password;
process.env.WHATSAPP_PROVIDER = 'mock';
process.env.EMAIL_CODES_VIA = 'server';
process.env.SMTP_HOST = '';
process.env.BREVO_API_KEY = '';
process.env.NODE_ENV = 'test';
process.env.PASSWALA_UPI_ID = '';
process.env.RAZORPAY_KEY_ID = '';
process.env.PAYMENTS_SANDBOX = '';
process.env.BANK_FEED_KEY = 'feed-key-for-tests-only';

const adminApp = (await import('../src/app.js')).createApp().listen(ADMIN_PORT);
const customerApp = (await import(pathToFileURL(path.join(CUSTOMER_BACKEND, 'src/app.js')).href)).createApp().listen(CUSTOMER_PORT);
const vendorApp = (await import(pathToFileURL(path.join(VENDOR_BACKEND, 'src/app.js')).href)).createApp().listen(VENDOR_PORT);

const SITE = `http://127.0.0.1:${ADMIN_PORT}`;
const A = `${SITE}/api/admin`;
const C = `http://127.0.0.1:${CUSTOMER_PORT}/api/app`;
const V = `http://127.0.0.1:${VENDOR_PORT}/api/vendor`;
const randomIp = () => `10.${crypto.randomInt(255)}.${crypto.randomInt(255)}.${crypto.randomInt(255)}`;
async function call(base, method, url, body, token) {
  const r = await fetch(base + url, {
    method,
    headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': randomIp(), ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: r.status, json: await r.json().catch(() => null), headers: r.headers };
}
const a = (m, u, b, t) => call(A, m, u, b, t);
const c = (m, u, b, t) => call(C, m, u, b, t);
const v = (m, u, b, t) => call(V, m, u, b, t);

const wa = await import(pathToFileURL(path.join(BACKEND, 'src/services/whatsapp.js')).href);
const customerWa = await import(pathToFileURL(path.join(CUSTOMER_BACKEND, 'src/services/whatsapp.js')).href);
/** Password, then the WhatsApp code (read from the test outbox). */
async function adminLogin(email, password) {
  const first = await a('POST', '/auth/login', { email, password });
  if (!first.json?.needCode) return first;
  return a('POST', '/auth/verify-code', { challengeId: first.json.challengeId, code: first.json.devCode });
}
const outboxTo = (phone, part) => wa.mockOutbox.filter((m) => m.phone === phone && m.text.includes(part));

async function customerLogin(phone, name = 'Asha Customer') {
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = $1`, [phone]);
  const r = await c('POST', '/auth/send-otp', { phone });
  return (await c('POST', '/auth/verify-otp', { phone, otp: r.json.otp, fullName: name })).json.token;
}
const { verhoeffValid } = await import(pathToFileURL(path.join(VENDOR_BACKEND, 'src/lib/ids.js')).href);
function validAadhaar(prefix = '23456789012') {
  for (let d = 0; d <= 9; d++) if (verhoeffValid(`${prefix}${d}`)) return `${prefix}${d}`;
  throw new Error('no aadhaar');
}
async function vendorSignUp(phone, businessName, aadhaarPrefix) {
  const registration = {
    fullName: 'Karan Patel', businessName, vendorType: 'retailShop', acceptedTerms: true,
    aadhaarNumber: validAadhaar(aadhaarPrefix),
    address: { addressLine: 'Shop 4, Sahjanand Complex, CG Road', city: 'Ahmedabad', state: 'Gujarat', pincode: '380009' },
  };
  const r = await v('POST', '/auth/send-otp', { phone, purpose: 'register', registration });
  return v('POST', '/auth/verify-otp', { phone, otp: r.json?.otp, registration });
}

// Sample data for SERVE mode and the checks below.
async function seedActivity() {
  const vend = await vendorSignUp('9811100001', 'Shree Krishna Kirana', '23456789012');
  const vToken = vend.json.token;
  // This sample business is already approved.
  await client.query(`update app_vendors set submitted_at = now(), approved_at = now(), approved_by = 'test' where id = $1`, [vend.json.vendor.id]);  const grocery = (await v('GET', '/categories?kind=shop', null, vToken)).json.categories.find((x) => x.name === 'Grocery').id;
  const shop = (await v('POST', '/shops', { name: 'Shree Krishna Kirana', categoryId: grocery, address: 'CG Road', city: 'Ahmedabad', deliveryFee: 20 }, vToken)).json.shop;
  const dal = (await v('POST', `/shops/${shop.id}/products`, { name: 'Toor Dal', unit: '1 kg', price: 155, mrp: 175 }, vToken)).json.product;
  const eventCat = (await v('GET', '/categories?kind=event', null, vToken)).json.categories[0].id;
  const event = (await v('POST', '/events', { title: 'Garba Night', categoryId: eventCat, venue: 'GMDC Ground', city: 'Ahmedabad',
    startsAt: new Date(Date.now() + 5 * 864e5).toISOString(), price: 250, totalSeats: 10 }, vToken)).json.event;

  const cToken = await customerLogin('9822200001');
  const me = (await c('GET', '/me', null, cToken)).json.user;
  await client.query('update app_users set wallet_balance = 2000 where id = $1', [me.id]);
  const addressId = (await c('POST', '/me/addresses', { fullAddress: '12 Shanti Nagar, Satellite', city: 'Ahmedabad', postalCode: '380015' }, cToken)).json.address.id;
  const order = (await c('POST', '/bookings', { kind: 'shop_order', shopId: shop.id, addressId, items: [{ productId: dal.id, quantity: 2 }] }, cToken)).json.booking;
  const tickets = (await c('POST', '/bookings', { kind: 'event', eventId: event.id, quantity: 3, paymentMethod: 'wallet' }, cToken)).json.booking;
  const support = (await c('POST', '/support/tickets', { subject: 'Order late', description: 'My dal order is late by 2 hours.' }, cToken)).json.ticket;
  const review = (await c('POST', '/reviews', { targetType: 'shop', targetId: shop.id, rating: 1, comment: 'Spam spam buy now' }, cToken)).json.review;
  // One that sent its full profile and waits for approval, one still filling it in.
  const waiting = await vendorSignUp('9811100002', 'Maa Ambe Tailors', '34567890123');
  await client.query(`update app_vendors set state = 'Gujarat', email = 'ambe@example.com', email_verified_at = now(),
    photo_url = 'https://example.com/ambe.png', submitted_at = now() - interval '5 minutes' where id = $1`, [waiting.json.vendor.id]);
  const filling = await vendorSignUp('9811100003', 'Rang Decor Events', '45678901234');
  return { vToken, shop, dal, event, cToken, me, order, tickets, support, review, waiting, filling };
}

// Plain PostgreSQL has no anon / authenticated roles.
const festivalsSql = fs.readFileSync(path.join(CUSTOMER_BACKEND, 'test/sql/festivals_legacy.sql'), 'utf8')
  .replace(DIRECT ? /^.*from anon, authenticated;\s*$/gm : /$^/g, '');
async function loadFestivals() {
  await client.query(festivalsSql);
  await client.query(`notify pgrst, 'reload schema'`);
  await new Promise((done) => setTimeout(done, 1500));
}

if (process.env.SERVE) {
  await loadFestivals();
  await seedActivity();
  console.log(`READY admin=${SITE} owner=${OWNER.email}`);
  await new Promise(() => {});
}

try {
  // ------------------------------------------------------------- basics
  let r = await a('GET', '/health');
  ok('health', r.status === 200 && r.json.status === 'ok', show(r));
  ok('API security headers', r.headers.get('cache-control') === 'no-store' && r.headers.get('x-frame-options') === 'DENY');
  const page = await fetch(`${SITE}/`);
  const html = await page.text();
  ok('admin web page is served', page.status === 200 && html.includes('Passwala Admin'), page.status);
  const csp = page.headers.get('content-security-policy') || '';
  ok('web page only runs its own scripts', csp.includes("script-src 'self'") && csp.includes("frame-ancestors 'none'"), csp);
  ok('web page is not indexed by search engines', page.headers.get('x-robots-tag') === 'noindex, nofollow');
  ok('panel script and styles are served', (await fetch(`${SITE}/admin.js`)).status === 200 && (await fetch(`${SITE}/admin.css`)).status === 200);
  for (const t of DIRECT ? [] : ['app_admins', 'app_admin_sessions', 'app_admin_audit']) {
    const anon = await fetch(`http://127.0.0.1:${PROXY_PORT}/rest/v1/${t}?select=*`);
    ok(`${t} closed to the public (anon) key`, anon.status === 401 || anon.status === 403, anon.status);
  }
  r = await a('GET', '/dashboard');
  ok('dashboard needs a login', r.status === 401, show(r));
  r = await a('GET', '/nope', null);
  ok('unknown API path is 404 or 401', r.status === 404 || r.status === 401, show(r));

  // ------------------------------------------------------------- login
  r = await a('POST', '/auth/login', { email: 'someone@else.test', password: OWNER.password });
  ok('unknown email cannot log in', r.status === 401, show(r));
  r = await a('POST', '/auth/login', { email: OWNER.email, password: 'Wrong-pass-1' });
  ok('first owner is not created with a wrong password', r.status === 401, show(r));
  r = await a('POST', '/auth/login', { email: OWNER.email.toUpperCase(), password: OWNER.password });
  ok('right password asks for the WhatsApp code (no token yet)', r.status === 200 && r.json.needCode && !r.json.token
    && r.json.sentTo?.[0] === '+91 90******99', show(r));
  const challenge = r.json.challengeId;
  const loginCode = r.json.devCode;
  ok('login code goes to 9000000099 on WhatsApp', outboxTo('9000000099', loginCode).length === 1);
  r = await a('POST', '/auth/verify-code', { challengeId: challenge, code: loginCode === '000000' ? '111111' : '000000' });
  ok('wrong login code refused', r.status === 400 && !r.json.token, show(r));
  r = await a('POST', '/auth/verify-code', { challengeId: challenge, code: loginCode });
  ok('right code: first login creates the owner from ADMIN_EMAIL / ADMIN_PASSWORD', r.status === 200 && r.json.admin.role === 'owner' && r.json.token, show(r));
  let token = r.json.token;
  const ownerId = r.json.admin?.id;
  r = await a('POST', '/auth/verify-code', { challengeId: challenge, code: loginCode });
  ok('a login code works only once', r.status === 400 && !r.json.token, show(r));
  await new Promise((done) => setTimeout(done, 300));
  ok('login alert sent to 9000000099', outboxTo('9000000099', `${OWNER.email} logged in`).length === 1);
  {
    const f = await a('POST', '/auth/login', { email: OWNER.email, password: OWNER.password });
    let last;
    for (let i = 0; i < 3; i++) last = await a('POST', '/auth/verify-code', { challengeId: f.json.challengeId, code: f.json.devCode === '000000' ? '111111' : '000000' });
    r = await a('POST', '/auth/verify-code', { challengeId: f.json.challengeId, code: f.json.devCode });
    ok('3 wrong codes end that login and freeze the account a day', last.status === 429 && r.status === 400, show(r));
    const frozen = await a('POST', '/auth/login', { email: OWNER.email, password: OWNER.password });
    ok('a frozen admin cannot log in even with the right password', frozen.status === 429, show(frozen));
    await client.query(`update app_admins set password_locked_until = null, password_failed = 0 where email = $1`, [OWNER.email]);
  }
  ok('no password hash sent to the browser', !JSON.stringify(r.json).includes('scrypt'));
  r = await a('GET', '/me', null, token);
  ok('me', r.status === 200 && r.json.admin.email === OWNER.email, show(r));

  const act = await seedActivity();
  r = await a('GET', '/dashboard', null, act.cToken);
  ok('customer app token does not work in the admin panel', r.status === 401, show(r));
  r = await a('GET', '/dashboard', null, act.vToken);
  ok('vendor app token does not work in the admin panel', r.status === 401, show(r));

  // ------------------------------------------------------------- login protection
  ok('always https, no other site can hold the panel', r.headers.get('strict-transport-security')?.includes('max-age=31536000')
    && r.headers.get('cross-origin-opener-policy') === 'same-origin' && page.headers.get('permissions-policy')?.includes('camera=()'));
  {
    const { codeAt, matchStep } = await import(pathToFileURL(path.join(BACKEND, 'src/lib/totp.js')).href);
    // RFC 6238 test secret "12345678901234567890", time 59 s and 1111111109 s.
    const rfc = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';
    ok('authenticator codes follow the standard', codeAt(rfc, 1) === '287082' && codeAt(rfc, 37037036) === '081804');
    ok('an old code does not match', matchStep(rfc, '287082') === null);
    const step = () => Math.floor(Date.now() / 30000);
    r = await a('POST', '/me/totp/start', { password: 'wrong' }, token);
    ok('authenticator app: needs the password', r.status === 400, show(r));
    r = await a('POST', '/me/totp/start', { password: OWNER.password }, token);
    const secret = r.json.secret;
    ok('authenticator app: gives a setup key', /^[A-Z2-7]{32}$/.test(secret || '') && r.json.link.startsWith('otpauth://totp/'), show(r));
    ok('authenticator app: the key is not saved readable', !JSON.stringify((await client.query(`select value from app_settings where key like 'totp:%'`)).rows).includes(secret));
    r = await a('GET', '/me/security', null, token);
    ok('authenticator app: off until a right code', r.json.totp === false && r.json.sessions.some((s) => s.current), show(r));
    r = await a('POST', '/me/totp/confirm', { code: codeAt(secret, step() - 50) }, token);
    ok('authenticator app: a wrong code does not turn it on', r.status === 400, show(r));
    r = await a('POST', '/me/totp/confirm', { code: codeAt(secret, step() - 1) }, token);
    ok('authenticator app: on', r.status === 200, show(r));
    const sentBefore = wa.mockOutbox.length;
    let l = await a('POST', '/auth/login', { email: OWNER.email, password: OWNER.password });
    ok('login now asks for the app code, nothing is sent', l.json.needCode && l.json.method === 'app' && !l.json.devCode && !l.json.token
      && !wa.mockOutbox.slice(sentBefore).some((m) => m.otp), show(l));
    r = await a('POST', '/auth/verify-code', { challengeId: l.json.challengeId, code: '424242' });
    ok('the old test code 424242 does not open it', r.status === 400 && !r.json.token, show(r));
    const good = codeAt(secret, step());
    r = await a('POST', '/auth/verify-code', { challengeId: l.json.challengeId, code: good });
    ok('app code logs in', r.status === 200 && r.json.token, show(r));
    const second = r.json.token;
    l = await a('POST', '/auth/login', { email: OWNER.email, password: OWNER.password });
    r = await a('POST', '/auth/verify-code', { challengeId: l.json.challengeId, code: good });
    ok('the same app code does not work twice', r.status === 400 && !r.json.token, show(r));
    r = await a('POST', '/me/sessions/logout-others', null, token);
    ok('log out all other devices', r.status === 200 && r.json.count >= 1 && (await a('GET', '/me', null, second)).status === 401
      && (await a('GET', '/me', null, token)).status === 200, show(r));
    r = await a('DELETE', '/me/totp', { password: OWNER.password }, token);
    ok('authenticator app: off again', r.status === 200, show(r));

    // Ten codes sent at the same moment still count as at most 3 tries.
    l = await a('POST', '/auth/login', { email: OWNER.email, password: OWNER.password });
    const many = await Promise.all(Array.from({ length: 10 }, () => a('POST', '/auth/verify-code', { challengeId: l.json.challengeId, code: l.json.devCode === '000000' ? '111111' : '000000' })));
    const tries = (await client.query('select attempts from app_admin_login_codes where id = $1', [l.json.challengeId])).rows[0].attempts;
    ok('many codes at once cannot pass the 3 tries', tries <= 3 && many.every((x) => !x.json.token), tries);
    await client.query(`update app_admins set password_locked_until = null, password_failed = 0`);

    // Not used for an hour: the session ends.
    const idle = (await adminLogin(OWNER.email, OWNER.password)).json.token;
    const sid = JSON.parse(Buffer.from(idle.split('.')[1], 'base64url').toString()).sid;
    await client.query(`update app_admin_sessions set last_seen_at = now() - interval '61 minutes' where id = $1`, [sid]);
    r = await a('GET', '/me', null, idle);
    ok('a session not used for an hour is closed', r.status === 401 && (await a('GET', '/me', null, idle)).status === 401, show(r));

    // The fixed test code never counts online.
    const mode = await new Promise((done) => {
      const p = spawn(process.execPath, ['--input-type=module', '-e', "const { env } = await import('./src/config/env.js'); console.log('code=[' + env.otpTestCode + ']')"],
        { cwd: BACKEND, env: { ...process.env, NODE_ENV: 'production', OTP_TEST_MODE: 'true' } });
      let out = ''; p.stdout.on('data', (d) => { out += d; }); p.on('close', () => done(out));
    });
    ok('OTP_TEST_MODE is ignored online on the admin server', mode.includes('code=[]'), mode);
  }

  // ------------------------------------------------------------- staff admins
  r = await a('POST', '/admins', { email: 'thief@passwala.test', name: 'Thief', password: 'Thief-pass-2026', role: 'owner' }, token);
  ok('adding an admin needs the owner password', r.status === 400 && !r.json.admin, show(r));
  r = await a('POST', '/admins', { email: 'staff@passwala.test', name: 'Riya Staff', password: 'short', yourPassword: OWNER.password }, token);
  ok('weak staff password refused', r.status === 400, show(r));
  r = await a('POST', '/admins', { email: 'staff@passwala.test', name: 'Riya Staff', password: 'Staff-pass-2026', yourPassword: OWNER.password }, token);
  ok('owner adds a staff admin', r.status === 200 && r.json.admin.role === 'staff', show(r));
  const staffId = r.json.admin.id;
  r = await a('POST', '/admins', { email: 'staff@passwala.test', name: 'Again', password: 'Staff-pass-2026', yourPassword: OWNER.password }, token);
  ok('same email twice refused', r.status === 409, show(r));
  r = await adminLogin('staff@passwala.test', 'Staff-pass-2026');
  const staffToken = r.json.token;
  ok('staff logs in', r.status === 200 && staffToken, show(r));
  r = await a('GET', '/admins', null, staffToken);
  ok('staff cannot manage admins', r.status === 403, show(r));
  r = await a('GET', '/dashboard', null, staffToken);
  ok('staff sees the dashboard', r.status === 200, show(r));
  r = await a('GET', '/settings', null, staffToken);
  ok('staff cannot open Settings', r.status === 403, show(r));
  for (let i = 0; i < 3; i++) await a('POST', '/auth/login', { email: 'staff@passwala.test', password: 'Wrong-pass-1' });
  r = await a('POST', '/auth/login', { email: 'staff@passwala.test', password: 'Staff-pass-2026' });
  ok('3 wrong passwords freeze the account for a day', r.status === 429, show(r));
  await new Promise((done) => setTimeout(done, 300));
  ok('lock alert sent on WhatsApp', outboxTo('9000000099', 'wrong passwords for staff@passwala.test').length === 1);
  r = await a('POST', `/admins/${staffId}/unfreeze`, null, staffToken);
  ok('staff cannot unfreeze a login', r.status === 403, show(r));
  r = await a('GET', '/admins', null, token);
  ok('the team list shows who is frozen', r.json.admins.find((x) => x.id === staffId)?.frozenUntil, show(r));
  r = await a('POST', `/admins/${staffId}/unfreeze`, null, token);
  ok('owner unfreezes an admin', r.status === 200, show(r));
  r = await a('POST', '/auth/login', { email: 'staff@passwala.test', password: 'Staff-pass-2026' });
  ok('unfrozen admin can log in at once', r.status === 200, show(r));
  {
    // A customer and a business frozen by wrong passwords/OTPs.
    const u = (await client.query(`select id, phone from app_users limit 1`)).rows[0];
    await client.query(`update app_users set password_locked_until = now() + interval '1 day' where id = $1`, [u.id]);
    r = await a('GET', `/users/${u.id}`, null, token);
    ok('customer detail says the login is frozen', Boolean(r.json.frozenUntil), show(r));
    r = await a('POST', `/users/${u.id}/unfreeze`, null, token);
    ok('owner unfreezes a customer', r.status === 200, show(r));
    r = await a('GET', `/users/${u.id}`, null, token);
    ok('customer is no longer frozen', r.json.frozenUntil === null, show(r));
    const vd = (await client.query(`select id from app_vendors limit 1`)).rows[0];
    if (vd) {
      await client.query(`update app_vendors set password_locked_until = now() + interval '1 day' where id = $1`, [vd.id]);
      r = await a('POST', `/vendors/${vd.id}/unfreeze`, null, token);
      ok('owner unfreezes a business', r.status === 200, show(r));
      r = await a('GET', `/vendors/${vd.id}`, null, token);
      ok('business is no longer frozen', r.json.frozenUntil === null, show(r));
    }
  }
  // ------------------------------------------------------------- ride prices
  r = await a('GET', '/rides/pricing', null, staffToken);
  ok('rides: staff can see the prices', r.status === 200 && r.json.pricing.vehicles.bike.perKm > 0 && r.json.saved === false, show(r));
  const base = r.json.pricing;
  r = await a('PUT', '/rides/pricing', { pricing: base }, staffToken);
  ok('rides: staff cannot change the prices', r.status === 403, show(r));
  const edited = JSON.parse(JSON.stringify(base));
  edited.vehicles.bike = { baseFare: 12, perKm: 7, minFare: 30 };
  edited.timeRules = [{ label: 'Sunday special', from: '08:00', to: '12:00', multiplier: 1.5 }];
  r = await a('PUT', '/rides/pricing', { pricing: edited }, token);
  ok('rides: owner saves new prices', r.status === 200 && r.json.pricing.vehicles.bike.perKm === 7, show(r));
  r = await a('GET', '/rides/pricing', null, token);
  ok('rides: saved prices come back, including the time rule', r.json.saved === true && r.json.pricing.timeRules[0].label === 'Sunday special' && r.json.pricing.timeRules[0].multiplier === 1.5, show(r));
  const bad = JSON.parse(JSON.stringify(edited));
  bad.vehicles.auto.perKm = -4;
  r = await a('PUT', '/rides/pricing', { pricing: bad }, token);
  ok('rides: a negative price is refused', r.status === 400, show(r));
  const bad2 = JSON.parse(JSON.stringify(edited));
  bad2.timeRules[0].from = '25:00';
  r = await a('PUT', '/rides/pricing', { pricing: bad2 }, token);
  ok('rides: a wrong time is refused', r.status === 400, show(r));
  const bad3 = JSON.parse(JSON.stringify(edited));
  bad3.timeRules[0].multiplier = 50;
  r = await a('PUT', '/rides/pricing', { pricing: bad3 }, token);
  ok('rides: a huge multiplier is refused', r.status === 400, show(r));
  // The customer app now quotes with the admin's price (same database).
  const rideCust = await customerLogin('9822200001');
  r = await call(C, 'GET', '/rides/quote?pickupLat=23.0258&pickupLng=72.5560&dropLat=23.0772&dropLng=72.6347', null, rideCust);
  const quoteKm = r.json.distanceKm;
  const nowMin = ((new Date().getUTCHours() * 60 + new Date().getUTCMinutes()) + 330) % 1440;
  const inRule = nowMin >= 480 && nowMin < 720;
  ok('rides: the customer app quotes with the admin price', r.status === 200 && r.json.quotes.find((x) => x.vehicleType === 'bike').fare === Math.max(30, Math.round((12 + 7 * quoteKm) * (inRule ? 1.5 : 1))), show(r));
  r = await call(C, 'POST', '/rides', { vehicleType: 'bike', pickup: { address: 'Law Garden', lat: 23.0258, lng: 72.5560 }, drop: { address: 'Airport', lat: 23.0772, lng: 72.6347 } }, rideCust);
  const rideId = r.json.ride?.id;
  r = await a('GET', '/rides?status=requested', null, staffToken);
  ok('rides: admin sees the waiting ride with the customer', r.status === 200 && r.json.rides.some((x) => x.id === rideId && x.user?.phone === '9822200001'), show(r));
  r = await a('POST', `/rides/${rideId}/cancel`, { reason: 'test' }, staffToken);
  ok('rides: admin can close a stuck ride', r.status === 200, show(r));
  r = await a('POST', `/rides/${rideId}/cancel`, {}, staffToken);
  ok('rides: a closed ride cannot be closed again', r.status === 409, show(r));

  // ------------------------------------------------------------- rider plans and bank details
  {
    const reg = { fullName: 'Ravi Rider', vendorType: 'rider', vehicleType: 'bike', vehicleNumber: 'GJ01AB1234', licenceNumber: 'GJ0120200012345',
      aadhaarNumber: validAadhaar('34567890123'), acceptedTerms: true, address: { addressLine: '12 Ashram Road', city: 'Ahmedabad', pincode: '380009' },
      bank: { holderName: 'Ravi Rider', accountNumber: '123456789012', ifsc: 'SBIN0001234', bankName: 'State Bank of India', upiId: 'ravi@sbi' } };
    const so = await v('POST', '/auth/send-otp', { phone: '9811100777', purpose: 'register', registration: reg });
    const rv = await v('POST', '/auth/verify-otp', { phone: '9811100777', otp: so.json?.otp, registration: reg });
    ok('plans: a rider signs up with bank details', rv.status === 200 && rv.json.vendor.rider.bank.accountLast4 === '9012', show(rv));
    const riderTok = rv.json.token;
    const riderId = rv.json.vendor.id;

    r = await a('GET', '/rider-plans', null, staffToken);
    ok('plans: admin sees the five starting plans', r.status === 200 && r.json.plans.length === 5, show(r));
    r = await a('POST', '/rider-plans', { name: 'Festival Pass', price: 99, durationDays: 3, commissionPercent: 6, perks: ['3 days'] }, staffToken);
    ok('plans: staff cannot add a plan', r.status === 403, show(r));
    r = await a('POST', '/rider-plans', { name: 'Festival Pass', price: 99, durationDays: 3, commissionPercent: 6, perks: ['3 days', 'Low share'] }, token);
    ok('plans: owner adds a plan', r.status === 201 && r.json.plan.price === 99, show(r));
    const festival = r.json.plan;
    r = await a('POST', '/rider-plans', { name: 'Festival Pass', price: 1, durationDays: 1, commissionPercent: 1 }, token);
    ok('plans: the same name twice is refused', r.status === 409, show(r));
    r = await a('POST', '/rider-plans', { name: 'Bad', price: -5, durationDays: 1, commissionPercent: 1 }, token);
    ok('plans: a negative price is refused', r.status === 400, show(r));
    r = await a('POST', '/rider-plans', { name: 'Bad', price: 5, durationDays: 0, commissionPercent: 1 }, token);
    ok('plans: zero days is refused', r.status === 400, show(r));
    r = await a('POST', '/rider-plans', { name: 'Bad', price: 5, durationDays: 2, commissionPercent: 150 }, token);
    ok('plans: a share above 100% is refused', r.status === 400, show(r));
    r = await a('PATCH', `/rider-plans/${festival.id}`, { price: 129, isActive: true }, token);
    ok('plans: owner changes the price', r.status === 200 && r.json.plan.price === 129, show(r));
    r = await v('GET', '/rider/plans', null, riderTok);
    ok('plans: the rider sees the changed plan', r.json.plans.some((p) => p.name === 'Festival Pass' && p.price === 129), show(r));
    await a('PATCH', `/rider-plans/${festival.id}`, { isActive: false }, token);
    r = await a('DELETE', `/vendors/${riderId}`, { confirm: true }, staffToken);
    ok('delete: staff cannot delete data', r.status === 403, show(r));
    r = await v('GET', '/rider/plans', null, riderTok);
    ok('plans: a plan turned off disappears for riders', !r.json.plans.some((p) => p.name === 'Festival Pass'), show(r));
    const weekly = r.json.plans.find((p) => p.name === 'Weekly Pass');
    r = await v('POST', '/rider/plan', { planId: weekly.id, utr: '412345678901' }, riderTok);
    ok('plans: the rider asks for the weekly plan', r.status === 201, show(r));
    r = await a('GET', '/rider-plans/requests?status=requested', null, staffToken);
    const reqId = r.json.requests[0]?.id;
    ok('plans: admin sees the request with the rider and the payment reference', r.json.requests.length === 1 && r.json.requests[0].utr === '412345678901' && r.json.requests[0].rider.full_name === 'Ravi Rider', show(r));
    r = await a('POST', `/rider-plans/requests/${reqId}/activate`, {}, staffToken);
    ok('plans: admin starts the plan', r.status === 200, show(r));
    r = await v('GET', '/rider/me', null, riderTok);
    const days = (new Date(r.json.plan.active.expires_at) - Date.now()) / 86400000;
    ok('plans: the rider has the plan for 7 days', r.json.plan.active?.plan.name === 'Weekly Pass' && days > 6.9 && days <= 7, show(r));
    r = await a('POST', `/rider-plans/requests/${reqId}/activate`, {}, staffToken);
    ok('plans: a request cannot be started twice', r.status === 409, show(r));
    r = await a('DELETE', `/rider-plans/${weekly.id}`, null, token);
    ok('plans: a plan riders used cannot be deleted', r.status === 409, show(r));
    r = await a('DELETE', `/rider-plans/${festival.id}`, null, token);
    ok('plans: an unused plan can be deleted', r.status === 200, show(r));

    // ---- what the rider owes Passwala
    {
      const cust = (await client.query(`select id from app_users limit 1`)).rows[0].id;
      const ins = (ref, fare, share) => client.query(
        `insert into app_rides (reference, user_id, rider_id, vehicle_type, status, pickup_address, pickup_lat, pickup_lng, drop_address, drop_lat, drop_lng, distance_km, fare, start_otp, completed_at, commission_percent, commission_amount)
         values ($1, $2, $3, 'bike', 'completed', 'A', 23, 72, 'B', 23.1, 72.1, 3, $4, '1234', now(), 20, $5)`, [ref, cust, riderId, fare, share]);
      await ins('RD-DUE001', 100, 20);
      await ins('RD-DUE002', 150, 30);
      r = await a('GET', '/rider-dues', null, staffToken);
      ok('dues: admin sees what the rider owes', r.status === 200 && r.json.totalOwed === 50 && r.json.dues[0].rider.full_name === 'Ravi Rider' && r.json.dues[0].trips === 2, show(r));
      r = await v('GET', '/rider/me', null, riderTok);
      ok('dues: the rider sees the same amount', r.json.dues.owed === 50 && r.json.dues.today === 50, show(r));
      r = await a('POST', `/rider-dues/${riderId}/payments`, { amount: 0 }, staffToken);
      ok('dues: a zero payment is refused', r.status === 400, show(r));
      r = await a('POST', `/rider-dues/${riderId}/payments`, { amount: 80 }, staffToken);
      ok('dues: a payment above what is owed is refused', r.status === 409, show(r));
      r = await a('POST', `/rider-dues/${riderId}/payments`, { amount: 20, note: 'UPI tonight' }, staffToken);
      ok('dues: a payment is recorded', r.status === 201 && r.json.owed === 30, show(r));
      r = await v('GET', '/rider/me', null, riderTok);
      ok('dues: the rider now owes less', r.json.dues.owed === 30 && r.json.dues.paid === 20, show(r));
      r = await a('GET', '/rider-dues', null, null);
      ok('dues: needs an admin login', r.status === 401, show(r));
    }

    r = await a('GET', `/riders/${riderId}/bank`, null, staffToken);
    ok('bank: staff cannot read bank details', r.status === 403, show(r));
    r = await a('GET', `/riders/${riderId}/bank`, null, token);
    ok('bank: the owner reads the full account number', r.status === 200 && r.json.bank.accountNumber === '123456789012' && r.json.bank.ifsc === 'SBIN0001234' && r.json.bank.readable, show(r));
    r = await a('GET', '/audit', null, token);
    ok('bank: the look is written in the activity log', JSON.stringify(r.json).includes('rider_bank_viewed'), show(r).slice(0, 200));
    r = await a('GET', `/riders/${(await v('GET', '/me', null, (await vendorSignUp('9811100778', 'Not A Rider Shop', '45678901234')).json.token)).json.vendor.id}/bank`, null, token);
    ok('bank: a shop account has no rider bank page', r.status === 404, show(r));
    // Keep the sample data the later checks count.
    await client.query("delete from app_vendors where phone in ('9811100777', '9811100778')");
  }

  r = await a('PATCH', `/admins/${staffId}`, { isActive: false }, token);
  ok('owner turns off a staff admin', r.status === 200 && r.json.admin.isActive === false, show(r));
  r = await a('GET', '/dashboard', null, staffToken);
  ok('turned-off admin is logged out at once', r.status === 401, show(r));

  // ------------------------------------------------------------- settings
  r = await a('GET', '/settings', null, token);
  ok('settings: login code and alerts go to 9000000099', r.status === 200 && r.json.ready
    && r.json.security.otpPhones.join() === '9000000099' && r.json.security.alertPhones.join() === '9000000099', show(r));
  ok('settings: WhatsApp API comes from the server settings at first', r.json.whatsapp?.source === 'env' && r.json.whatsapp.provider === 'mock', show(r));
  r = await a('PUT', '/settings/security', { otpPhones: [], alertPhones: [] }, token);
  ok('settings: the login code cannot be turned off without the password', r.status === 400 && /password/.test(r.json.error), show(r));
  r = await a('PUT', '/settings/security', { otpPhones: ['12345'], alertPhones: [], password: OWNER.password }, token);
  ok('settings: a wrong number is refused', r.status === 400, show(r));
  r = await a('PUT', '/settings/security', { otpPhones: ['+91 90000 00099', '9876501234'], alertPhones: ['9000000099'], password: OWNER.password }, token);
  ok('settings: add a second login code number', r.status === 200 && r.json.security.otpPhones.join() === '9000000099,9876501234', show(r));
  r = await a('POST', '/auth/login', { email: OWNER.email, password: OWNER.password });
  ok('login code goes to every login code number', r.json.sentTo?.length === 2 && outboxTo('9876501234', r.json.devCode).length === 1, show(r));
  r = await a('PUT', '/settings/whatsapp', { provider: 'evolution', keys: { EVOLUTION_API_URL: 'https://wa.example.test' }, password: OWNER.password }, token);
  ok('settings: WhatsApp API needs every key', r.status === 400 && /EVOLUTION_INSTANCE/.test(r.json.error), show(r));
  r = await a('PUT', '/settings/whatsapp', { provider: 'evolution', keys: { EVOLUTION_API_URL: 'https://wa.example.test', EVOLUTION_INSTANCE: 'passwala', EVOLUTION_API_KEY: 'secret-key-9876' }, password: OWNER.password }, token);
  ok('settings: save the WhatsApp API in the admin panel', r.status === 200 && r.json.whatsapp.source === 'admin' && r.json.whatsapp.provider === 'evolution', show(r));
  ok('settings: the API key is never sent back in full', !JSON.stringify(r.json).includes('secret-key-9876') && r.json.whatsapp.fields.EVOLUTION_API_KEY.hint === '••••9876'
    && r.json.whatsapp.fields.EVOLUTION_API_URL.value === 'https://wa.example.test', show(r));
  r = await a('PUT', '/settings/whatsapp', { provider: 'evolution', keys: { EVOLUTION_INSTANCE: 'passwala2' }, password: OWNER.password }, token);
  ok('settings: a key left blank keeps the saved one', r.status === 200 && r.json.whatsapp.fields.EVOLUTION_API_KEY.hint === '••••9876'
    && r.json.whatsapp.fields.EVOLUTION_INSTANCE.value === 'passwala2', show(r));
  customerWa.clearWhatsappCache();
  {
    const cfg = await customerWa.whatsappConfig();
    ok('customer server uses the API saved in the admin panel', cfg.source === 'admin' && cfg.provider === 'evolution' && cfg.keys.EVOLUTION_API_KEY === 'secret-key-9876', cfg.source);
  }
  r = await a('DELETE', '/settings/whatsapp', { password: OWNER.password }, token);
  ok('settings: back to the server settings', r.status === 200 && r.json.whatsapp.source === 'env', show(r));
  customerWa.clearWhatsappCache();
  ok('customer server is back on the server settings', (await customerWa.whatsappConfig()).source === 'env');
  {
    const { loginCodeActive } = await import(pathToFileURL(path.join(BACKEND, 'src/lib/settings.js')).href);
    const sec = { otpPhones: ['9000000099'] };
    ok('online with no WhatsApp API the login code is skipped (no lock-out)', loginCodeActive(sec, 'mock', true) === false
      && loginCodeActive(sec, 'evolution', true) === true && loginCodeActive({ otpPhones: [] }, 'evolution', true) === false);
  }
  r = await a('POST', '/settings/whatsapp/test', { phone: '9000000099' }, token);
  ok('settings: test message', r.status === 200 && outboxTo('9000000099', 'test message').length === 1, show(r));
  r = await a('PUT', '/settings/security', { otpPhones: ['9000000099'], alertPhones: ['9000000099'], password: OWNER.password }, token);
  ok('settings: back to one number', r.status === 200, show(r));

  // ------------------------------------------------------------- Passwala Pay: own UPI ID
  {
    const customerUpi = await import(pathToFileURL(path.join(CUSTOMER_BACKEND, 'src/payments/upi-settings.js')).href);
    const vendorUpi = await import(pathToFileURL(path.join(VENDOR_BACKEND, 'src/lib/upi-settings.js')).href);
    const fresh = () => { customerUpi.clearUpiCache(); vendorUpi.clearUpiCache(); };
    const payer = await customerLogin('9123450077', 'Pay Tester');
    fresh();
    r = await c('GET', '/wallet', null, payer);
    ok('pay: add money is off without a UPI ID', r.status === 200 && r.json.topupAvailable === false, show(r));
    r = await a('PUT', '/settings/payments', { upiId: 'not a upi id', password: OWNER.password }, token);
    ok('pay: a wrong UPI ID is refused', r.status === 400 && /valid UPI ID/.test(r.json.error), show(r));
    r = await a('PUT', '/settings/payments', { upiId: 'thief@okaxis', password: 'wrong-password' }, token);
    ok('pay: the UPI ID needs the owner password', r.status === 400 && /password/.test(r.json.error), show(r));
    r = await a('PUT', '/settings/payments', { upiId: 'thief@okaxis', password: OWNER.password });
    ok('pay: the UPI ID needs a login', r.status === 401, show(r));
    r = await a('PUT', '/settings/payments', { upiId: ' Passwala.Shop@OkAxis ', upiName: 'Passwala', password: OWNER.password }, token);
    ok('pay: owner saves the UPI ID', r.status === 200 && r.json.payments.upiId === 'passwala.shop@okaxis', show(r));
    fresh();
    ok('pay: riders get the same UPI ID', (await vendorUpi.upiSettings()).upiId === 'passwala.shop@okaxis');
    r = await c('GET', '/wallet', null, payer);
    ok('pay: add money is on now', r.json.topupAvailable === true, show(r));

    // Auto approve is on by default; most of this test checks the way by hand.
    r = await a('GET', '/settings', null, token);
    ok('auto approve: on by default, up to 2000', r.json.autoApprove?.on === true && r.json.autoApprove.maxAmount === 2000 && r.json.autoApprove.ready, show(r));
    r = await a('PUT', '/settings/auto-approve', { on: false, maxAmount: 2000, password: 'wrong' }, token);
    ok('auto approve: needs the owner password', r.status === 400, show(r));
    r = await a('PUT', '/settings/auto-approve', { on: false, maxAmount: 2000, password: OWNER.password }, token);
    ok('auto approve: the owner can turn it off', r.status === 200 && r.json.autoApprove.on === false, show(r));

    // Way 1: the customer sends the UTR, the admin approves.
    r = await c('POST', '/wallet/topup', { amount: 200 }, payer);
    const p1 = r.json.payment;
    const link = new URL(p1?.redirect_url ?? 'upi://pay');
    ok('pay: the payment link has your UPI ID and the exact amount', r.status === 201 && link.searchParams.get('pa') === 'passwala.shop@okaxis'
      && link.searchParams.get('am') === Number(p1.amount).toFixed(2) && Number(p1.amount) === 200, show(r));
    r = await c('POST', '/wallet/topup', { amount: 200 }, payer);
    ok('pay: the real price; one paisa more only while the same amount is open', r.status === 201 && Number(r.json.payment.amount) === 200.01, show(r));
    await c('POST', `/payments/${r.json.payment.id}/cancel`, null, payer);
    r = await c('POST', `/payments/${p1.id}/utr`, { utr: '412345678901' }, payer);
    ok('pay: customer sends the UTR', r.status === 200 && r.json.status === 'processing', show(r));
    r = await c('GET', '/wallet', null, payer);
    ok('pay: nothing is added before the check', r.json.balance === 0, show(r));
    r = await a('POST', `/payments/${p1.id}/approve`, { amount: p1.amount }, token);
    ok('pay: admin approves', r.status === 200, show(r));
    r = await c('GET', '/wallet', null, payer);
    ok('pay: the exact amount is in the wallet', r.json.balance === Number(p1.amount), show(r));

    // Way 2: the bank SMS from your phone adds the money by itself.
    r = await c('POST', '/wallet/topup', { amount: 300 }, payer);
    const p2 = r.json.payment;
    const feed = (text, key) => fetch(`${C}/payments/bank-feed`, { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-feed-key': key }, body: JSON.stringify({ text }) });
    const sms = `Rs.${Number(p2.amount).toFixed(2)} credited to a/c XX1234 by UPI Ref 512345678901`;
    ok('pay: a bank message without the key is refused', (await feed(sms, 'wrong')).status === 401);
    let out = await (await feed(sms, 'feed-key-for-tests-only')).json();
    ok('pay: the bank SMS adds the money by itself', out.outcome === 'credited', JSON.stringify(out));
    out = await (await feed(sms, 'feed-key-for-tests-only')).json();
    r = await c('GET', '/wallet', null, payer);
    ok('pay: the same SMS twice adds it only once', out.outcome === 'duplicate' && Math.abs(r.json.balance - Number(p1.amount) - Number(p2.amount)) < 0.001, show(r));
    // Pay for one thing: the ticket is booked / the service is paid by itself.
    const { fulfilWaiting } = await import(pathToFileURL(path.join(CUSTOMER_BACKEND, 'src/payments/fulfil.js')).href);
    const ev = (await client.query(`insert into app_events (title, venue, city, starts_at, price, total_seats, available_seats)
      values ('Pay Night', 'Hall', 'Surat', now() + interval '5 days', 900, 2, 2) returning id`)).rows[0].id;
    const payFor = { type: 'event', booking: { eventId: ev, quantity: 1, notes: 'Attendee: Pay Tester' } };
    r = await c('POST', '/wallet/topup', { amount: 500, payFor: { type: 'event', booking: { eventId: ev, quantity: 99 } } }, payer);
    ok('pay for: a wrong booking is refused before any money', r.status === 400, show(r));
    r = await c('POST', '/wallet/topup', { amount: 100, payFor }, payer);
    ok('pay for: too little money is refused before paying', r.status === 409 && /price/.test(r.json.error), show(r));
    r = await c('POST', '/wallet/topup', { amount: 500, payFor }, payer);
    const p3 = r.json.payment;
    ok('pay for: ticket payment starts', r.status === 201 && Boolean(p3?.id), show(r));
    r = await c('POST', `/payments/${p3.id}/paid`, {}, payer);
    ok('pay for: "I have paid" works without a UTR', r.status === 200 && r.json.status === 'processing', show(r));
    await client.query(`update app_payments set expires_at = now() - interval '1 hour' where id = $1`, [p3.id]);
    r = await c('GET', `/payments/${p3.id}`, null, payer);
    ok('pay for: it does not run out while it is checked', r.json.payment.status === 'processing' && !('intent' in r.json.payment), show(r));
    r = await a('GET', '/payments?status=waiting', null, token);
    ok('pay for: the admin sees it under Check bank', r.json.payments.some((p) => p.id === p3.id), show(r));
    r = await a('POST', `/payments/${p3.id}/approve`, { amount: 1 }, token);
    ok('pay for: the wrong amount is refused', r.status === 400, show(r));
    r = await a('POST', `/payments/${p3.id}/approve`, { amount: p3.amount, utr: '512345678909' }, token);
    ok('pay for: admin approves with the UTR from the bank', r.status === 200, show(r));
    await Promise.all([fulfilWaiting(), fulfilWaiting()]);
    r = await c('GET', '/bookings?kind=event', null, payer);
    ok('pay for: exactly one ticket is booked and paid by itself', r.json.bookings.length === 1 && r.json.bookings[0].payment_status === 'paid' && r.json.bookings[0].status === 'confirmed', show(r));
    r = await c('GET', `/payments/${p3.id}`, null, payer);
    ok('pay for: the app learns which booking it is', r.json.payment.payFor?.status === 'done' && Boolean(r.json.payment.payFor.bookingId), show(r));

    // Paid but never told the app, and the 30 minutes are over: still approved.
    r = await c('POST', '/wallet/topup', { amount: 900, payFor }, payer);
    const p4 = r.json.payment;
    await client.query(`update app_payments set expires_at = now() - interval '1 hour' where id = $1`, [p4.id]);
    await c('GET', `/payments/${p4.id}`, null, payer);
    r = await a('GET', '/payments?status=unconfirmed', null, token);
    ok('pay for: an expired payment is under Not confirmed', r.json.payments.some((p) => p.id === p4.id && p.status === 'expired'), show(r));
    await client.query('update app_events set available_seats = 0 where id = $1', [ev]);
    r = await a('POST', `/payments/${p4.id}/approve`, { amount: p4.amount }, token);
    ok('pay for: expired payment approved without a UTR', r.status === 200 && r.json.credited, show(r));
    r = await c('GET', `/payments/${p4.id}`, null, payer);
    ok('pay for: sold out keeps the money in the wallet', r.json.payment.payFor?.status === 'failed' && /seats/.test(r.json.payment.payFor.error) && r.json.balance >= 900, show(r));

    // A completed service, paid by the bank SMS.
    await client.query(`update app_users set wallet_balance = 0 where phone = '9123450077'`);
    const svcId = (await client.query(`insert into app_services (name, provider_name, base_price) values ('Pay Cleaning', 'Test', 350) returning id`)).rows[0].id;
    const svc = (await client.query(`insert into app_bookings (reference, user_id, kind, status, subtotal, total, service_id)
      select 'PW-SVC900', u.id, 'service', 'completed', 350, 350, $1 from app_users u where u.phone = '9123450077' returning id`, [svcId])).rows[0].id;
    const svcPay = { type: 'service', bookingId: svc };
    r = await c('POST', '/wallet/topup', { amount: 350, payFor: svcPay }, payer);
    const p5 = r.json.payment;
    await c('POST', `/payments/${p5.id}/utr`, { utr: '612345678901' }, payer);
    r = await c('GET', '/bookings?kind=service', null, payer);
    ok('pay for: the service shows its payment is checked', r.json.bookings[0]?.payment_checking === true, show(r));
    r = await c('POST', '/wallet/topup', { amount: 350, payFor: svcPay }, payer);
    ok('pay for: no second payment for the same service', r.status === 409, show(r));
    out = await (await feed(`Rs.${Number(p5.amount).toFixed(2)} credited to a/c XX1234 by UPI Ref 612345678901`, 'feed-key-for-tests-only')).json();
    r = await c('GET', '/bookings?kind=service', null, payer);
    ok('pay for: the service is paid by itself', out.outcome === 'credited' && r.json.bookings[0].payment_status === 'paid' && !r.json.bookings[0].payment_checking, show(r));
    // A cart from two shops, paid with one UPI payment. One item is gone meanwhile.
    await client.query(`update app_users set wallet_balance = 0 where phone = '9123450077'`);
    const uid = (await client.query(`select id from app_users where phone = '9123450077'`)).rows[0].id;
    const mk = async (name) => {
      const s = (await client.query(`insert into app_shops (name, address, delivery_fee) values ($1, 'Surat', 20) returning id`, [name])).rows[0].id;
      const p = (await client.query(`insert into app_products (shop_id, name, price) values ($1, 'Tea', 100) returning id`, [s])).rows[0].id;
      return { s, p };
    };
    const s1 = await mk('Pay Shop 1'), s2 = await mk('Pay Shop 2');
    const adr = (await client.query(`insert into app_addresses (user_id, label, full_address, city) values ($1, 'Home', 'A-1', 'Surat') returning id`, [uid])).rows[0].id;
    const orders = [s1, s2].map((x) => ({ shopId: x.s, addressId: adr, items: [{ productId: x.p, quantity: 1 }] }));
    r = await c('POST', '/wallet/topup', { amount: 240, payFor: { type: 'shop', orders: [{ ...orders[0], items: [] }] } }, payer);
    ok('pay for: an empty order is refused before any money', r.status === 400, show(r));
    r = await c('POST', '/wallet/topup', { amount: 240, payFor: { type: 'shop', orders: [{ ...orders[0], addressId: ev }] } }, payer);
    ok('pay for: somebody else\'s address is refused', r.status === 400, show(r));
    r = await c('POST', '/wallet/topup', { amount: 240, payFor: { type: 'shop', orders } }, payer);
    const p6 = r.json.payment;
    await client.query('update app_products set in_stock = false where id = $1', [s2.p]);
    await a('POST', `/payments/${p6.id}/approve`, { amount: p6.amount }, token);
    r = await c('GET', `/payments/${p6.id}`, null, payer);
    ok('pay for: the cart is ordered, the missing item is told', r.json.payment.payFor?.bookingIds?.length === 1 && /stock/.test(r.json.payment.payFor.error), show(r));
    r = await c('GET', '/bookings?kind=shop_order', null, payer);
    ok('pay for: the shop order is paid online', r.json.bookings.length === 1 && r.json.bookings[0].payment_status === 'paid' && r.json.bookings[0].total === 120, show(r));
    r = await c('GET', '/wallet', null, payer);
    ok('pay for: money of the missing item is still there', Math.abs(r.json.balance - (Number(p6.amount) - 120)) < 0.001, show(r));
    ok('pay for: history says paid by UPI, not added to wallet', r.json.transactions.some((t) => /^Paid by Paytm/.test(t.description)), show(r));
    r = await c('GET', '/notifications', null, payer);
    ok('pay for: the customer is told the payment arrived', JSON.stringify(r.json).includes('Payment received'), show(r));
    await client.query('delete from app_bookings where user_id = $1', [uid]);
    await client.query('delete from app_shops where id = any($1)', [[s1.s, s2.s]]);

    // Cancelled by the customer, money still came: only the wallet gets it.
    r = await c('POST', '/wallet/topup', { amount: 900, payFor }, payer);
    await c('POST', `/payments/${r.json.payment.id}/cancel`, {}, payer);
    await a('POST', `/payments/${r.json.payment.id}/approve`, { amount: r.json.payment.amount }, token);
    r = await c('GET', `/payments/${r.json.payment.id}`, null, payer);
    ok('pay for: a cancelled payment only fills the wallet', r.json.payment.status === 'succeeded' && r.json.payment.payFor.status === 'cancelled' && r.json.balance >= 900, show(r));

    // ---- auto approve, the gate, paying the organiser
    await a('PUT', '/settings/auto-approve', { on: true, maxAmount: 1000, password: OWNER.password }, token);
    const seller = (await client.query(`insert into app_vendors (phone, full_name, business_name, vendor_type) values ('9899900077', 'Pay Host', 'Pay Host Events', 'event') returning id`)).rows[0].id;
    const newEvent = async (title, starts) => (await client.query(`insert into app_events (title, venue, city, starts_at, price, total_seats, available_seats, vendor_id)
      values ($1, 'Hall', 'Surat', now() + $2::interval, 500, 50, 50, $3) returning id`, [title, starts, seller])).rows[0].id;
    const soon = await newEvent('Soon Night', '30 minutes'), far = await newEvent('Far Night', '3 days');
    const guest = await customerLogin('9123450078', 'Auto Tester');
    const guestId = (await client.query(`select id from app_users where phone = '9123450078'`)).rows[0].id;
    let utrNo = 700000000000;
    const buy = async (eventId, quantity = 1) => {
      const t = await c('POST', '/wallet/topup', { amount: 500 * quantity, payFor: { type: 'event', booking: { eventId, quantity } } }, guest);
      const sent = await c('POST', `/payments/${t.json.payment.id}/utr`, { utr: String(++utrNo) }, guest);
      const now = await c('GET', `/payments/${t.json.payment.id}`, null, guest);
      return { t, sent, now, pay: t.json.payment, utr: String(utrNo), booking: now.json.payment.payFor?.bookingId };
    };
    const one = await buy(soon);
    ok('auto approve: the app is told to ask for the UTR', one.pay.instantWithUtr === true, show(one.t));
    ok('auto approve: the UTR books the ticket at once', one.sent.json.status === 'succeeded' && Boolean(one.booking) && !('review' in one.now.json.payment), show(one.now));
    r = await a('GET', '/payments?status=auto', null, token);
    ok('auto approve: the admin sees it as not checked yet', r.json.payments.length === 1 && r.json.payments[0].review === 'auto', show(r));
    const big = await buy(soon, 3);
    ok('auto approve: a bigger amount waits for the admin', big.pay.instantWithUtr === false && big.sent.json.status === 'processing' && !big.booking, show(big.sent));
    await a('POST', `/payments/${big.pay.id}/reject`, { reason: 'test' }, token);
    const two = await buy(far);
    out = await (await feed(`Rs.${Number(two.pay.amount).toFixed(2)} credited to a/c XX1234 by UPI Ref ${two.utr}`, 'feed-key-for-tests-only')).json();
    ok('auto approve: the bank SMS confirms it, without adding money twice', out.outcome === 'confirmed', JSON.stringify(out));
    r = await a('POST', `/payments/${two.pay.id}/not-received`, {}, token);
    ok('auto approve: a confirmed payment cannot be undone', r.status === 409, show(r));

    r = await a('GET', `/events/${soon}/guests`, null, token);
    ok('gate: the admin sees the guests of an event', r.json.totals?.tickets === 1 && r.json.totals.entered === 0 && r.json.guests[0].customer.full_name === 'Auto Tester', show(r));
    r = await a('POST', `/bookings/${two.booking}/check-in`, {}, token);
    ok('gate: no entry before the day', r.status === 409 && /Entry opens on/.test(r.json.error), show(r));
    r = await a('POST', `/bookings/${one.booking}/check-in`, {}, token);
    ok('gate: the admin marks a guest as entered', r.status === 200 && Boolean(r.json.checkedInAt), show(r));
    r = await a('POST', `/bookings/${one.booking}/check-in`, {}, token);
    ok('gate: only once', r.status === 409, show(r));

    r = await a('GET', '/vendor-pay', null, token);
    let due = r.json.vendors.find((x) => x.id === seller);
    ok('pay vendors: the ticket money is owed after entry, the other later', due?.to_pay === 500 && due.earned === 500 && due.later === 500 && r.json.totals.received > 0 && r.json.totals.unchecked === Number(one.pay.amount), show(r));
    r = await a('GET', `/vendor-pay/${seller}`, null, token);
    ok('pay vendors: shows the bookings behind the money', r.json.vendor?.to_pay === 500 && r.json.earned.length === 1 && r.json.earned[0].amount === 500
      && r.json.earned[0].customer === 'Auto Tester' && r.json.earned[0].reference && r.json.later.length === 1 && r.json.later[0].amount === 500 && !('bank_upi' in r.json.vendor), show(r));
    r = await a('GET', '/vendor-pay/00000000-0000-4000-8000-000000000000', null, token);
    ok('pay vendors: an unknown business is not found', r.status === 404, show(r));
    r = await a('GET', `/vendor-pay/${seller}`, null);
    ok('pay vendors: the bookings need a login', r.status === 401, show(r));
    r = await a('GET', '/vendor-pay?date=2020-01-01', null, token);
    ok('pay vendors: another day has its own numbers', r.json.totals.received === 0 && r.json.totals.toPay >= 500, show(r));
    r = await a('POST', `/vendor-pay/${seller}`, { amount: 600, upiId: 'host@okaxis', utr: '811111111111' }, token);
    ok('pay vendors: not more than owed', r.status === 400, show(r));
    r = await a('POST', `/vendor-pay/${seller}`, { amount: 500, upiId: 'host@okaxis', utr: '81' }, token);
    ok('pay vendors: needs the UTR', r.status === 400, show(r));
    r = await a('POST', `/vendor-pay/${seller}`, { amount: 500, upiId: 'host@okaxis', utr: '811111111111' }, token);
    ok('pay vendors: marked paid, nothing left to pay', r.status === 201 && r.json.balance === 0, show(r));
    r = await a('POST', `/vendor-pay/${seller}`, { amount: 1, upiId: 'host@okaxis', utr: '811111111111' }, token);
    ok('pay vendors: the same UTR cannot be used twice', r.status === 409, show(r));
    r = await a('GET', '/vendor-pay', null, token);
    due = r.json.vendors.find((x) => x.id === seller);
    ok('pay vendors: the UPI ID is remembered', due?.paid === 500 && due.upi_id === 'host@okaxis', show(r));

    // A guest who never came: the organiser still gets the money after the event.
    const { completePastEvents } = await import(pathToFileURL(path.join(CUSTOMER_BACKEND, 'src/lib/past-events.js')).href);
    await completePastEvents();
    ok('past events: a coming event is left alone', (await client.query('select status from app_bookings where id = $1', [two.booking])).rows[0].status === 'confirmed');
    await client.query(`update app_events set starts_at = now() - interval '2 days' where id = $1`, [far]);
    await client.query(`update app_bookings set scheduled_at = now() - interval '2 days' where id = $1`, [two.booking]);
    await completePastEvents();
    r = await a('GET', '/vendor-pay', null, token);
    ok('past events: the organiser is owed the ticket', r.json.vendors.find((x) => x.id === seller)?.to_pay === 500, show(r));

    // The money never came.
    const fresh2 = await newEvent('Fake Night', '4 days');
    const fake = await buy(fresh2);
    r = await a('POST', `/payments/${fake.pay.id}/not-received`, {}, token);
    ok('not received: the ticket is cancelled and the money taken back', r.status === 200 && r.json.cancelled === 1 && r.json.missing === 0
      && (await client.query('select status from app_bookings where id = $1', [fake.booking])).rows[0].status === 'cancelled'
      && (await client.query('select available_seats from app_events where id = $1', [fresh2])).rows[0].available_seats === 50, show(r));
    const again = await buy(fresh2);
    ok('not received: the next payment of that customer waits for the admin', again.sent.json.status === 'processing', show(again.sent));
    await client.query('delete from app_users where id = $1', [guestId]);
    // At most 3 unchecked payments a day.
    const g2 = await customerLogin('9123450079', 'Many Tester');
    const states = [];
    for (let i = 0; i < 4; i++) {
      const t = await c('POST', '/wallet/topup', { amount: 50 }, g2);
      states.push((await c('POST', `/payments/${t.json.payment.id}/utr`, { utr: String(++utrNo) }, g2)).json.status);
    }
    ok('auto approve: the 4th unchecked payment waits', states.join() === 'succeeded,succeeded,succeeded,processing', states.join());

    // Edit a customer.
    const g2id = (await client.query(`select id from app_users where phone = '9123450079'`)).rows[0].id;
    r = await a('PUT', `/users/${g2id}`, { fullName: 'New Name', phone: '9123450077', email: '' }, token);
    ok('edit customer: a number in use is refused', r.status === 409, show(r));
    r = await a('PUT', `/users/${g2id}`, { fullName: 'New Name', phone: '9123450079', email: 'New@Example.com' }, token);
    ok('edit customer: name and email saved, wallet shown', r.status === 200 && r.json.user.full_name === 'New Name' && r.json.user.email === 'new@example.com' && Number(r.json.user.wallet_balance) === 150 && r.json.loggedOut === true, show(r));
    r = await c('GET', '/me', null, g2);
    ok('edit customer: must log in again after the change', r.status === 401, show(r));
    r = await a('PUT', `/users/${g2id}`, { fullName: 'X Y', phone: '123', email: '' }, token);
    ok('edit customer: a wrong number is refused', r.status === 400, show(r));
    await client.query('delete from app_users where id = $1', [g2id]);
    await client.query('delete from app_vendors where id = $1', [seller]);
    await client.query(`delete from app_events where id = any($1)`, [[soon, far, fresh2]]);

    // Leave the counts of the dashboard checks below as they were.
    await client.query(`delete from app_users where phone = '9123450077'`);
    await client.query('delete from app_services where id = $1', [svcId]);
    await client.query('delete from app_events where id = $1', [ev]);
  }

  // ------------------------------------------------------------- dashboard
  r = await a('GET', '/dashboard', null, token);
  const d = r.json?.dashboard;
  ok('dashboard counts', r.status === 200 && d.users === 1 && d.vendors === 3 && d.waitingVendors === 1 && d.bookings === 2 && d.openTickets === 1
    && d.bookingsToday === 2 && d.shops >= 4 && d.upcomingEvents >= 1, show(r));
  ok('dashboard 14-day chart includes today', d.series.length === 14 && d.series.at(-1).bookings === 2
    && d.amountToday === Number(act.order.total) + Number(act.tickets.total), JSON.stringify(d.series.at(-1)));
  ok('dashboard latest lists', d.latestBookings.length === 2 && d.latestVendors.some((x) => x.business_name === 'Shree Krishna Kirana')
    && d.latestTickets[0].subject === 'Order late', show(r));

  // ------------------------------------------------------------- customers
  r = await a('GET', '/users?q=Asha', null, token);
  ok('find a customer by name', r.status === 200 && r.json.users.length === 1 && r.json.total === 1, show(r));
  r = await a('GET', '/users?q=98222', null, token);
  ok('find a customer by phone', r.json.users.length === 1, show(r));
  r = await a('GET', `/users/${act.me.id}`, null, token);
  ok('customer details with bookings, address and wallet', r.status === 200 && r.json.bookings.length === 2
    && r.json.addresses.length === 1 && r.json.wallet.length === 1, show(r));
  r = await a('PATCH', `/users/${act.me.id}`, { isActive: false }, token);
  ok('block a customer', r.status === 200 && r.json.user.is_active === false, show(r));
  r = await c('GET', '/me', null, act.cToken);
  ok('CUSTOMER APP: blocked customer is logged out', r.status === 401, show(r));
  await a('PATCH', `/users/${act.me.id}`, { isActive: true }, token);
  act.cToken = await customerLogin('9822200001');
  ok('unblocked customer can log in again', Boolean(act.cToken));
  r = await a('GET', '/users?active=false', null, token);
  ok('filter blocked customers', r.json.users.length === 0, show(r));

  // ------------------------------------------------------------- listings
  r = await a('GET', '/shops?q=Krishna', null, token);
  ok('find a shop, with its business', r.json.items.length === 1 && r.json.items[0].vendor.business_name === 'Shree Krishna Kirana', show(r));
  r = await a('PATCH', `/shops/${act.shop.id}`, { isActive: false }, token);
  ok('hide a shop', r.status === 200 && r.json.item.is_active === false, show(r));
  r = await c('GET', '/search?q=Krishna');
  ok('CUSTOMER APP: hidden shop is not found', !(r.json.shops || []).some((s) => s.id === act.shop.id), show(r));
  await a('PATCH', `/shops/${act.shop.id}`, { isActive: true }, token);
  r = await c('GET', `/shops/${act.shop.id}`);
  ok('CUSTOMER APP: shown again', r.status === 200, show(r));
  r = await a('PATCH', `/products/${act.dal.id}`, { inStock: false }, token);
  ok('mark a product out of stock', r.status === 200 && r.json.item.in_stock === false, show(r));
  r = await a('GET', '/products?inStock=false', null, token);
  ok('filter out-of-stock products', r.json.items.some((p) => p.id === act.dal.id), show(r));
  r = await a('GET', '/events?when=upcoming', null, token);
  ok('upcoming events', r.json.items.some((e) => e.id === act.event.id), show(r));
  r = await a('PATCH', `/events/${act.event.id}`, { isFeatured: true }, token);
  ok('feature an event', r.status === 200 && r.json.item.is_featured === true, show(r));
  r = await c('GET', `/events/${act.event.id}`);
  ok('customer app sees it as featured', r.json.event?.is_featured === true, show(r));
  r = await a('PATCH', `/events/${act.event.id}`, { isFeatured: false }, token);
  ok('unfeature an event', r.status === 200 && r.json.item.is_featured === false, show(r));
  r = await a('GET', '/services', null, token);
  ok('services list', r.status === 200 && r.json.total >= 1, show(r));
  r = await a('PATCH', `/shops/${act.shop.id}`, { isActive: 'no' }, token);
  ok('bad input refused', r.status === 400, show(r));
  r = await a('PATCH', '/shops/not-an-id', { isActive: true }, token);
  ok('bad id refused', r.status === 400, show(r));

  // ------------------------------------------------------------- bookings
  r = await a('GET', `/bookings?q=${act.order.reference.slice(3, 8).toLowerCase()}`, null, token);
  ok('find a booking by reference', r.json.bookings.length === 1 && r.json.bookings[0].id === act.order.id, show(r));
  r = await a('GET', '/bookings?kind=event&status=open', null, token);
  ok('filter bookings by type and status', r.json.bookings.length === 1 && r.json.bookings[0].id === act.tickets.id, show(r));
  r = await a('GET', `/bookings/${act.order.id}`, null, token);
  ok('booking details with items, customer, address and business', r.status === 200 && r.json.booking.items.length === 1
    && r.json.booking.customer.phone === '9822200001' && r.json.booking.shop.vendor.business_name === 'Shree Krishna Kirana', show(r));
  r = await a('PATCH', `/bookings/${act.order.id}/status`, { status: 'completed' }, token);
  ok('a new (pending) order must be accepted before it is completed', r.status === 409, show(r));
  r = await a('PATCH', `/bookings/${act.order.id}/status`, { status: 'confirmed' }, token);
  ok('order accepted by admin', r.status === 200 && r.json.booking.status === 'confirmed', show(r));
  r = await a('PATCH', `/bookings/${act.order.id}/status`, { status: 'completed' }, token);
  ok('order completed by admin; cash marked paid', r.status === 200 && r.json.booking.status === 'completed' && r.json.booking.payment_status === 'paid', show(r));
  r = await a('PATCH', `/bookings/${act.order.id}/status`, { status: 'cancelled' }, token);
  ok('completed order cannot be cancelled', r.status === 409, show(r));
  const seatsBefore = (await client.query('select available_seats from app_events where id = $1', [act.event.id])).rows[0].available_seats;
  const walletBefore = Number((await client.query('select wallet_balance from app_users where id = $1', [act.me.id])).rows[0].wallet_balance);
  r = await a('PATCH', `/bookings/${act.tickets.id}/status`, { status: 'cancelled', reason: 'Event moved' }, token);
  ok('event booking cancelled by admin with wallet refund', r.status === 200 && r.json.refunded === true && r.json.booking.payment_status === 'refunded', show(r));
  const seatsAfter = (await client.query('select available_seats from app_events where id = $1', [act.event.id])).rows[0].available_seats;
  const walletAfter = Number((await client.query('select wallet_balance from app_users where id = $1', [act.me.id])).rows[0].wallet_balance);
  ok('seats given back and money refunded', seatsAfter === seatsBefore + 3 && walletAfter === walletBefore + Number(act.tickets.total),
    `${seatsBefore}->${seatsAfter} ${walletBefore}->${walletAfter}`);
  r = await c('GET', '/notifications', null, act.cToken);
  ok('CUSTOMER APP: customer is told about the cancel', (r.json.notifications || []).some((n) => n.body.includes('Event moved')), show(r));
  r = await v('GET', `/orders/${act.tickets.id}`, null, act.vToken);
  ok('VENDOR APP: vendor sees the cancelled booking', r.status === 200 && r.json.order.status === 'cancelled', show(r));

  // ------------------------------------------------------------- support, reviews, categories, messages
  r = await a('GET', '/tickets?status=unresolved', null, token);
  ok('open support requests', r.json.tickets.length === 1 && r.json.tickets[0].user.phone === '9822200001', show(r));
  r = await a('PATCH', `/tickets/${act.support.id}`, { status: 'resolved', reply: 'Sorry! Refund added to your wallet.' }, token);
  ok('reply and resolve a request', r.status === 200 && r.json.ticket.status === 'resolved' && r.json.ticket.admin_reply.startsWith('Sorry'), show(r));
  r = await c('GET', '/notifications', null, act.cToken);
  ok('CUSTOMER APP: customer gets the reply', (r.json.notifications || []).some((n) => n.body.includes('Refund added')), show(r));

  r = await a('GET', '/reviews?rating=1', null, token);
  ok('reviews with what was reviewed', r.json.reviews.length === 1 && r.json.reviews[0].targetName === 'Shree Krishna Kirana', show(r));
  r = await a('DELETE', `/reviews/${act.review.id}`, null, token);
  ok('delete a spam review', r.status === 200, show(r));
  const shopRow = (await client.query('select rating, rating_count from app_shops where id = $1', [act.shop.id])).rows[0];
  ok('shop rating updates after the delete', Number(shopRow.rating_count) === 0, JSON.stringify(shopRow));

  r = await a('POST', '/categories', { kind: 'shop', name: 'Dairy', icon: 'local_drink', sortOrder: 5 }, token);
  ok('add a category', r.status === 200 && r.json.category.name === 'Dairy', show(r));
  const dairy = r.json.category.id;
  r = await a('POST', '/categories', { kind: 'shop', name: 'Bad', icon: 'Bad Icon!' }, token);
  ok('bad icon name refused', r.status === 400, show(r));
  r = await v('GET', '/categories?kind=shop', null, act.vToken);
  ok('VENDOR APP: new category can be picked', r.json.categories.some((x) => x.id === dairy), show(r));
  r = await a('PATCH', `/categories/${dairy}`, { isActive: false }, token);
  ok('turn a category off', r.status === 200 && r.json.category.is_active === false, show(r));

  r = await a('POST', '/notifications', { to: 'all', title: 'Diwali offer', body: '10% off on groceries this week', category: 'offers' }, token);
  ok('message to all customers', r.status === 200 && r.json.sent === 1, show(r));
  r = await c('GET', '/notifications', null, act.cToken);
  ok('CUSTOMER APP: offer message arrives', (r.json.notifications || []).some((n) => n.title === 'Diwali offer'), show(r));

  // ------------------------------------------------------------- businesses
  r = await a('GET', '/vendors?q=Krishna', null, token);
  ok('find a business', r.json.vendors.length === 1 && r.json.vendors[0].city === 'Ahmedabad', show(r));
  const vendorId = r.json.vendors[0].id;
  ok('Aadhaar is never shown in full', !JSON.stringify(r.json).includes(validAadhaar('23456789012')) && r.json.vendors[0].aadhaar_last4?.length === 4);
  r = await a('GET', `/vendors/${vendorId}`, null, token);
  ok('business details with shops and events', r.status === 200 && r.json.shops.length === 1 && r.json.events.length === 1, show(r));
  r = await a('PATCH', `/vendors/${vendorId}`, { status: 'suspended' }, token);
  ok('suspend a business and hide its listings', r.status === 200 && r.json.vendor.status === 'suspended' && r.json.hiddenListings === 2, show(r));
  r = await v('GET', '/me', null, act.vToken);
  ok('VENDOR APP: suspended business is locked out', r.status === 401 || r.status === 403, show(r));
  r = await c('GET', `/events/${act.event.id}`);
  ok('CUSTOMER APP: suspended business event is gone', r.status === 404, show(r));
  r = await a('PATCH', `/vendors/${vendorId}`, { status: 'active' }, token);
  ok('reactivate a business', r.status === 200 && r.json.vendor.status === 'active', show(r));

  // ------------------------------------------------------------- approving new businesses
  r = await a('GET', '/dashboard', null, token);
  ok('dashboard counts businesses waiting for approval', r.json.dashboard.waitingVendors === 1, show(r));
  r = await a('GET', '/vendors?status=pending', null, token);
  const waitRow = r.json.vendors?.[0];
  ok('"Waiting approval" filter lists it with its automatic time', r.json.vendors.length === 1 && waitRow.business_name === 'Maa Ambe Tailors'
    && waitRow.approval === 'pending' && waitRow.profile_percent === 100
    && Math.abs(new Date(waitRow.auto_approve_at) - Date.now() - 25 * 60 * 1000) < 60 * 1000, show(r));
  r = await a('GET', '/vendors?status=incomplete', null, token);
  ok('"Profile incomplete" filter lists what is missing', r.json.vendors.length === 1 && r.json.vendors[0].approval === 'incomplete'
    && r.json.vendors[0].profile_missing.includes('photo'), show(r));
  r = await a('POST', `/vendors/${r.json.vendors[0].id}/approve`, null, token);
  ok('cannot approve a profile that is not finished', r.status === 400, show(r));
  r = await v('GET', '/categories?kind=shop', null, act.waiting.json.token);
  ok('VENDOR APP: waiting business cannot add shops yet', r.status === 403, show(r));
  r = await a('POST', `/vendors/${waitRow.id}/approve`, null, token);
  ok('approve a business', r.status === 200 && r.json.vendor.approval === 'approved' && r.json.vendor.approved_by === 'admin', show(r));
  ok('approval saved with the admin who approved', (await client.query('select approved_by from app_vendors where id = $1', [waitRow.id])).rows[0].approved_by === ownerId);
  r = await v('GET', '/me', null, act.waiting.json.token);
  ok('VENDOR APP: approved by the admin, dashboard opens', r.json.vendor.approval.state === 'approved' && r.json.vendor.approval.approvedBy === 'admin', show(r));
  r = await v('GET', '/categories?kind=shop', null, act.waiting.json.token);
  ok('VENDOR APP: approved business can add shops', r.status === 200, show(r));

  // ------------------------------------------------------------- coupons
  r = await a('POST', '/coupons', { discountType: 'flat', value: 50 }, staffToken);
  ok('coupons: staff cannot make them', r.status === 403 || r.status === 401, show(r));
  r = await a('POST', '/coupons', { discountType: 'flat', value: 50, minOrder: 199, appliesTo: 'service', perUserLimit: 1 }, token);
  ok('coupons: a code is made when none is typed', r.status === 201 && /^PASS[A-Z0-9]{6}$/.test(r.json.coupon.code), show(r));
  const madeId = r.json.coupon?.id;
  r = await a('POST', '/coupons', { code: 'diwali 20', discountType: 'percent', value: 20, maxDiscount: 100, totalLimit: 500 }, token);
  ok('coupons: own code is cleaned', r.status === 201 && r.json.coupon.code === 'DIWALI20', show(r));
  for (const bad of [{ code: 'DIWALI20', discountType: 'flat', value: 5 }, { discountType: 'percent', value: 120 }, { discountType: 'flat', value: 0 }, { discountType: 'x', value: 5 }, { code: 'a-b!', discountType: 'flat', value: 5 }, { discountType: 'flat', value: 5, endsOn: '2020-01-01' }, { discountType: 'flat', value: 5, perUserLimit: 1.5 }]) {
    r = await a('POST', '/coupons', bad, token);
    ok(`coupons: refused ${JSON.stringify(bad)}`, r.status === 400 || r.status === 409, show(r));
  }
  r = await a('PATCH', `/coupons/${madeId}`, { isActive: false }, token);
  ok('coupons: turned off', r.status === 200 && r.json.coupon.is_active === false, show(r));
  r = await a('DELETE', `/coupons/${madeId}`, null, token);
  ok('coupons: unused one can be deleted', r.status === 200, show(r));
  r = await a('GET', '/coupons', null, token);
  ok('coupons: list with uses', r.status === 200 && r.json.coupons.length === 1 && r.json.coupons[0].used === 0, show(r));

  // ------------------------------------------------------------- festivals
  r = await a('GET', '/festivals', null, token);
  if (!DIRECT) ok('festivals: clear message before festivals.sql is run', r.status === 503 && /festivals\.sql/.test(r.json?.error), show(r));
  else ok('festivals: already part of main_database.sql', r.status === 200, show(r));
  await loadFestivals();
  r = await a('GET', '/festivals?when=all', null, token);
  ok('festivals: the 2026-27 list is there', r.status === 200 && r.json.festivals.some((f) => f.name === 'Diwali' && f.starts_on === '2027-10-28' && f.art === 'diwali'), show(r));
  const today = r.json.today;
  r = await a('POST', '/festivals', { name: 'Holi', greeting: 'Happy Holi', startsOn: '2027-03-21', endsOn: '2027-03-22' }, token);
  ok('festivals: same festival on the same date refused', r.status === 409, show(r));
  r = await a('POST', '/festivals', { name: 'Bad', greeting: 'Bad', startsOn: '2027-02-30' }, token);
  ok('festivals: impossible date refused', r.status === 400, show(r));
  r = await a('POST', '/festivals', { name: 'Bad', greeting: 'Bad', startsOn: '2027-03-10', endsOn: '2027-03-01' }, token);
  ok('festivals: end before start refused', r.status === 400, show(r));
  r = await a('POST', '/festivals', { name: 'Bad', greeting: 'Bad', startsOn: today, emoji: '<b>' }, token);
  ok('festivals: emoji must be an emoji', r.status === 400, show(r));
  r = await a('POST', '/festivals', { name: 'Bad', greeting: 'Bad', startsOn: today, art: '../logo' }, token);
  ok('festivals: only the app pictures can be picked', r.status === 400, show(r));
  r = await a('POST', '/festivals', { name: 'Passwala Day', greeting: 'Happy Passwala Day', message: 'Thank you for shopping local!',
    emoji: '🧡', theme: 'saffron', art: 'celebrate', startsOn: today }, token);
  ok('festivals: add one for today', r.status === 200 && r.json.festival.ends_on === today && r.json.festival.art === 'celebrate', show(r));
  ok('festivals: its picture is served to the panel', (await fetch(`${SITE}/festivals/celebrate.png`)).headers.get('content-type') === 'image/png');
  const fest = r.json.festival;
  r = await c('GET', '/festivals/today');
  ok('festivals: customer app sees it today, with its picture', r.status === 200 && r.json.festivals[0]?.greeting === 'Happy Passwala Day' && r.json.festivals[0]?.art === 'celebrate', show(r));
  r = await a('PATCH', `/festivals/${fest.id}`, { art: null }, token);
  ok('festivals: picture can be removed (emoji shows)', r.status === 200 && r.json.festival.art === null, show(r));
  r = await a('PATCH', `/festivals/${fest.id}`, { greeting: 'Happy Founders Day', theme: 'royal' }, token);
  ok('festivals: edit greeting and colour', r.status === 200 && r.json.festival.greeting === 'Happy Founders Day' && r.json.festival.theme === 'royal', show(r));
  r = await a('PATCH', `/festivals/${fest.id}`, { isActive: false }, token);
  r = await c('GET', '/festivals/today');
  ok('festivals: hidden one leaves the app', !r.json.festivals.some((f) => f.id === fest.id), show(r));
  r = await a('DELETE', `/festivals/${fest.id}`, null, token);
  ok('festivals: delete', r.status === 200, show(r));

  // ------------------------------------------------------------- delete data for good
  {
    const q = (sql, args) => client.query(sql, args).then((x) => x.rows);
    const user = (await q(`select id from app_users limit 1`))[0].id;
    const gone = await q(`insert into app_vendors (phone, full_name, business_name, vendor_type) values ('9899900001', 'Del Owner', 'Delete Me Stores', 'shop') returning id`);
    const dv = gone[0].id;
    const dshop = (await q(`insert into app_shops (name, address, city, vendor_id, is_active) values ('Delete Me Shop', '1 Test Road', 'Ahmedabad', $1, true) returning id`, [dv]))[0].id;
    const dprod = (await q(`insert into app_products (shop_id, name, price) values ($1, 'Delete Me Product', 10) returning id`, [dshop]))[0].id;
    const devent = (await q(`insert into app_events (title, venue, city, starts_at, vendor_id, is_active) values ('Delete Me Event', 'Hall', 'Ahmedabad', now() + interval '10 days', $1, true) returning id`, [dv]))[0].id;
    await q(`insert into app_saved_items (user_id, item_type, item_id) values ($1, 'shop', $2)`, [user, dshop]);
    await q(`insert into app_reviews (user_id, target_type, target_id, rating) values ($1, 'shop', $2, 5)`, [user, dshop]);

    r = await a('DELETE', `/vendors/${dv}`, {}, token);
    ok('delete: needs the confirm flag', r.status === 400, show(r));
    r = await a('DELETE', `/vendors/not-an-id`, { confirm: true }, token);
    ok('delete: a wrong id is refused', r.status === 400, show(r));

    // Money or open orders stop it.
    await q(`update app_vendors set wallet_balance = 50 where id = $1`, [dv]);
    r = await a('DELETE', `/vendors/${dv}`, { confirm: true }, token);
    ok('delete: a business with money to pay out is refused', r.status === 409 && /50/.test(r.json.error), show(r));
    await q(`update app_vendors set wallet_balance = 0 where id = $1`, [dv]);
    const bk = await q(`insert into app_bookings (user_id, reference, kind, status, shop_id, total) values ($1, 'DEL-0001', 'shop_order', 'pending', $2, 10) returning id`, [user, dshop]);
    r = await a('DELETE', `/shops/${dshop}`, { confirm: true }, token);
    ok('delete: a shop with an open order is refused', r.status === 409 && /open order/.test(r.json.error), show(r));
    r = await a('DELETE', `/vendors/${dv}`, { confirm: true }, token);
    ok('delete: a business with an open order is refused', r.status === 409, show(r));
    await q(`update app_bookings set status = 'completed' where id = $1`, [bk[0].id]);
    r = await a('DELETE', `/vendors/${dv}`, { confirm: true }, token);
    ok('delete: past orders are not deleted without a second confirmation', r.status === 409 && r.json.needsForce === true && r.json.count === 1, show(r));
    ok('delete: nothing was removed by the refused call', (await q(`select count(*)::int as n from app_shops where id = $1`, [dshop]))[0].n === 1);

    r = await c('GET', `/events/${devent}`);
    ok('delete: the event shows in the customer app first', r.status === 200, show(r));
    r = await a('DELETE', `/products/${dprod}`, { confirm: true }, token);
    ok('delete: a product', r.status === 200, show(r));
    r = await a('DELETE', `/vendors/${dv}`, { confirm: true, force: true }, token);
    ok('delete: a business with its shop, event and past orders', r.status === 200 && r.json.removed.shops === 1 && r.json.removed.events === 1 && r.json.removed.bookings === 1, show(r));
    r = await c('GET', `/events/${devent}`);
    ok('CUSTOMER APP: the deleted event is gone', r.status === 404, show(r));
    r = await c('GET', `/shops/${dshop}`);
    ok('CUSTOMER APP: the deleted shop is gone', r.status === 404, show(r));
    ok('delete: its saves, reviews and the business row are gone', (await q(`select (select count(*) from app_saved_items where item_id = $1)::int as s, (select count(*) from app_reviews where target_id = $1)::int as r, (select count(*) from app_vendors where id = $2)::int as v`, [dshop, dv]))[0].s === 0
      && (await q(`select count(*)::int as n from app_vendors where id = $1`, [dv]))[0].n === 0);
    r = await a('DELETE', `/vendors/${dv}`, { confirm: true }, token);
    ok('delete: deleting twice says not found', r.status === 404, show(r));

    // A customer
    const cu = (await q(`insert into app_users (phone, full_name) values ('9899900002', 'Delete Me Customer') returning id`))[0].id;
    await q(`update app_users set wallet_balance = 20 where id = $1`, [cu]);
    r = await a('DELETE', `/users/${cu}`, { confirm: true }, token);
    ok('delete: a customer with wallet money is refused', r.status === 409, show(r));
    await q(`update app_users set wallet_balance = 0 where id = $1`, [cu]);
    r = await a('DELETE', `/users/${cu}`, { confirm: true }, token);
    ok('delete: a customer', r.status === 200, show(r));
    r = await a('GET', `/users/${cu}`, null, token);
    ok('delete: the customer is gone', r.status === 404, show(r));
  }

  // ------------------------------------------------------------- audit, password, logout
  r = await a('GET', '/audit', null, token);
  const actions = (r.json.entries || []).map((e) => e.action);
  ok('every change is recorded', ['block_user', 'hide_shop', 'booking_cancelled', 'update_ticket', 'delete_review', 'suspend_vendor', 'approve_vendor', 'send_notification', 'add_festival', 'update_festival', 'delete_festival', 'delete_vendor', 'delete_user', 'delete_product', 'update_login_security', 'update_whatsapp_api', 'reset_whatsapp_api']
    .every((x) => actions.includes(x)), actions.join(','));
  r = await a('PATCH', '/me/password', { currentPassword: 'nope', newPassword: 'New-owner-pass-1' }, token);
  ok('password change needs the current one', r.status === 400, show(r));
  r = await a('PATCH', '/me/password', { currentPassword: OWNER.password, newPassword: 'New-owner-pass-1' }, token);
  ok('change own password', r.status === 200, show(r));
  r = await adminLogin(OWNER.email, 'New-owner-pass-1');
  ok('log in with the new password', r.status === 200 && r.json.token, show(r));
  r = await a('POST', '/auth/logout', null, token);
  r = await a('GET', '/me', null, token);
  ok('logged out token stops working', r.status === 401, show(r));
} catch (err) {
  ok('test run finished without crashing', false, err.stack);
} finally {
  adminApp.close(); customerApp.close(); vendorApp.close(); proxy.close(); rest.kill();
  await client.end();
  await pg.stop();
  const failed = results.filter(([pass]) => !pass);
  console.log(`\n${results.length - failed.length}/${results.length} passed`);
  process.exit(failed.length ? 1 : 0);
}
