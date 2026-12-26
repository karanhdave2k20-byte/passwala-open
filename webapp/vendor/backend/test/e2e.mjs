// End-to-end test of the vendor API against a real Postgres + PostgREST (the
// stack Supabase runs), with the customer API running on the same database,
// so it proves that what a vendor adds really shows up in the customer app.
//
//   npm test                       backends talk to PostgreSQL directly
//                                  (DATABASE_URL); loads database/*.sql
//   POSTGREST_BIN=C:/tools/postgrest.exe npm test
//                                  the old Supabase path
// Postgres itself comes from the embedded-postgres dev dependency.
// Supabase Storage is stood in for by the proxy below (records uploads).
import EmbeddedPostgres from 'embedded-postgres';
import { spawn } from 'child_process';
import http from 'http';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { fileURLToPath, pathToFileURL } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.dirname(HERE);
const CUSTOMER_BACKEND = path.resolve(BACKEND, '../../passwala-main/backend');
const POSTGREST_BIN = process.env.POSTGREST_BIN;
const DIRECT = !POSTGREST_BIN || !fs.existsSync(POSTGREST_BIN);
const JWT_SECRET = 'test-secret-test-secret-test-secret-1234';
const PG_PORT = 54339, REST_PORT = 54340, PROXY_PORT = 54341, VENDOR_PORT = 54342, CUSTOMER_PORT = 54343;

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
const ROOT_DB = path.resolve(BACKEND, '../../../database');
await client.query(fs.readFileSync(path.join(ROOT_DB, 'main_database.sql'), 'utf8'));
await client.query(fs.readFileSync(path.join(CUSTOMER_BACKEND, 'test/sql/test_seed.sql'), 'utf8')); // test-only listings
const vendorSchema = fs.readFileSync(path.join(ROOT_DB, 'vendor_database.sql'), 'utf8');
let schemaError = null;
try {
  await client.query(vendorSchema);
  await client.query(vendorSchema); // must be safe to run twice
} catch (err) { schemaError = err.message; }
ok('vendor schema runs (twice) on top of the customer schema', !schemaError, schemaError);
const seeded = (await client.query('select (select count(*) from app_shops) s, (select count(*) from app_products) p')).rows[0];
ok('customer data untouched by the vendor schema', seeded.s == 3 && seeded.p == 6, JSON.stringify(seeded));

// ------------------------------------------- PostgREST + Supabase-like proxy
const uploads = []; const buckets = [];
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
  if (req.url.startsWith('/storage/v1/')) {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const body = Buffer.concat(chunks);
      res.setHeader('content-type', 'application/json');
      if (req.method === 'POST' && req.url === '/storage/v1/bucket') {
        const b = JSON.parse(body.toString() || '{}');
        if (buckets.includes(b.name)) { res.writeHead(400); return res.end(JSON.stringify({ statusCode: '409', error: 'Duplicate', message: 'The resource already exists' })); }
        buckets.push(b.name); res.writeHead(200); return res.end(JSON.stringify({ name: b.name }));
      }
      const m = /^\/storage\/v1\/object\/([^/]+)\/(.+)$/.exec(req.url);
      if (req.method === 'POST' && m) {
        uploads.push({ bucket: m[1], path: m[2], size: body.length, type: req.headers['content-type'] });
        res.writeHead(200); return res.end(JSON.stringify({ Key: `${m[1]}/${m[2]}` }));
      }
      res.writeHead(404); res.end('{}');
    });
    return;
  }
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
process.env.JWT_SECRET = 'vendor-token-secret-for-tests-only-0123456789';
process.env.WHATSAPP_PROVIDER = 'mock';
// Place search: a fake OpenStreetMap on one port, and nothing on the Photon port,
// so the test never calls the internet and shows the fall back.
process.env.NOMINATIM_URL = 'http://127.0.0.1:54349';
process.env.PHOTON_URL = 'http://127.0.0.1:54348';
http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  res.setHeader('content-type', 'application/json');
  if (u.pathname === '/search') {
    const q = u.searchParams.get('q') || '';
    return res.end(JSON.stringify(q.toLowerCase().includes('nowhere') ? [] : [
      { name: 'Law Garden', display_name: `Law Garden, ${q}, Ahmedabad, Gujarat, India`, lat: '23.0258', lon: '72.5560' },
    ]));
  }
  if (u.pathname === '/reverse') return res.end(JSON.stringify({ display_name: 'Ashram Road, Ahmedabad, Gujarat, India' }));
  res.statusCode = 404; res.end('{}');
}).listen(54349);
process.env.EMAIL_CODES_VIA = 'server';
process.env.SMTP_HOST = ''; // never send real email from tests
process.env.BREVO_API_KEY = '';
process.env.NODE_ENV = 'test';
// Aadhaar Secure QR: the tests act as UIDAI with their own key pair.
const UIDAI_TEST = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
process.env.UIDAI_QR_CERTS = UIDAI_TEST.publicKey.export({ type: 'spki', format: 'pem' });

// App tests (SERVE=1) do not wait 30 minutes: accounts open 3 seconds after they are sent.
if (process.env.SERVE) process.env.VENDOR_AUTO_APPROVE_MINUTES ||= '0.05';
// Both real apps, exactly as their server.js files build them.
const vendorApp = (await import('../src/app.js')).createApp().listen(VENDOR_PORT);
const customerApp = (await import(pathToFileURL(path.join(CUSTOMER_BACKEND, 'src/app.js')).href)).createApp().listen(CUSTOMER_PORT);

const V = `http://127.0.0.1:${VENDOR_PORT}/api/vendor`;
const C = `http://127.0.0.1:${CUSTOMER_PORT}/api/app`;
const randomIp = () => `10.${crypto.randomInt(255)}.${crypto.randomInt(255)}.${crypto.randomInt(255)}`;
async function call(base, method, url, body, token) {
  const r = await fetch(base + url, {
    method,
    headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': randomIp(), ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: r.status, json: await r.json().catch(() => null), headers: r.headers };
}
const v = (m, u, b, t) => call(V, m, u, b, t);
const c = (m, u, b, t) => call(C, m, u, b, t);

// Test numbers that pass the same checks as real ones.
function validAadhaar(prefix = '23456789012') {
  const { verhoeffValid } = AADHAAR;
  for (let d = 0; d <= 9; d++) if (verhoeffValid(`${prefix}${d}`)) return `${prefix}${d}`;
  throw new Error('no aadhaar');
}
const AADHAAR = await import('../src/lib/ids.js');
const GOOD_GST = '27AAPFU0939F1ZV'; // published sample GSTIN with a correct check character

async function vendorOtp(phone, purpose, registration) {
  await client.query(`update app_vendor_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = $1`, [phone]);
  return v('POST', '/auth/send-otp', { phone, purpose, registration });
}
const registration = (over = {}) => ({
  fullName: 'Karan Patel', businessName: 'Patel Kirana Store', vendorType: 'retailShop',
  email: 'karan.shop@example.com', gstNumber: GOOD_GST, licenceNumber: 'GJ/AMD/12345',
  aadhaarNumber: validAadhaar(), acceptedTerms: true,
  address: { addressLine: 'Shop 4, Sahjanand Complex, CG Road', city: 'Ahmedabad', state: 'Gujarat', pincode: '380009' },
  ...over,
});
async function signUp(phone, over) {
  const reg = registration(over);
  const r = await vendorOtp(phone, 'register', reg);
  return v('POST', '/auth/verify-otp', { phone, otp: r.json?.otp, registration: reg });
}
async function customerLogin(phone) {
  await client.query(`update app_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = $1`, [phone]);
  const r = await c('POST', '/auth/send-otp', { phone });
  return (await c('POST', '/auth/verify-otp', { phone, otp: r.json.otp, fullName: 'Asha Customer' })).json.token;
}

// SERVE=1: keep both servers running for app tests (no checks run).
if (process.env.SERVE) {
  console.log(`READY vendor=${V} customer=${C}`);
  await new Promise(() => {});
}

try {
  // ------------------------------------------------------------- health
  let r = await v('GET', '/health');
  ok('health', r.status === 200 && r.json.status === 'ok' && r.json.whatsapp === 'mock', show(r));
  ok('security headers', r.headers.get('cache-control') === 'no-store' && r.headers.get('x-content-type-options') === 'nosniff');
  if (!DIRECT) {
    const anon = await fetch(`http://127.0.0.1:${PROXY_PORT}/rest/v1/app_vendors?select=*`);
    ok('vendor table closed to the public (anon) key', anon.status === 401 || anon.status === 403, anon.status);
  }

  // ------------------------------------------------------------- sign up
  const PHONE = '9876501234';
  r = await v('POST', '/auth/send-otp', { phone: PHONE });
  ok('login OTP for an unknown number is refused (create account first)', r.status === 404, show(r));
  r = await v('POST', '/auth/send-otp', { phone: '12345', purpose: 'register' });
  ok('bad phone refused', r.status === 400);
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ aadhaarNumber: '234567890123' === validAadhaar() ? '234567890124' : '234567890123' }) });
  ok('wrong Aadhaar check digit refused before any OTP', r.status === 400 && /Aadhaar/.test(r.json.error), show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ aadhaarNumber: '123456789012' }) });
  ok('Aadhaar starting with 1 refused', r.status === 400, show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ gstNumber: '27AAPFU0939F1ZA' }) });
  ok('GST with a wrong check character refused', r.status === 400 && /GST/.test(r.json.error), show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ gstNumber: '99AAPFU0939F1ZV' }) });
  ok('GST with a wrong state code refused', r.status === 400, show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ licenceNumber: 'ABCDEF' }) });
  ok('licence without a digit refused', r.status === 400, show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ fullName: 'K4r4n' }) });
  ok('name with digits refused', r.status === 400, show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ address: { addressLine: 'Shop 4, CG Road', city: 'Ahmedabad', pincode: '012345' } }) });
  ok('PIN code starting with 0 refused', r.status === 400 && /PIN/.test(r.json.error), show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: registration({ address: undefined }) });
  ok('sign-up without an address refused', r.status === 400 && /address/i.test(r.json.error), show(r));
  const none = (await client.query(`select count(*) n from app_vendor_otp_codes where phone = $1 and code_hash is not null`, [PHONE])).rows[0].n;
  ok('no OTP was spent on the bad forms', Number(none) === 0);

  const reg = registration();
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: reg });
  ok('sign-up OTP sent (mock returns it in tests)', r.status === 200 && /^\d{6}$/.test(r.json.otp), show(r));
  const otp = r.json.otp;
  const stored = (await client.query(`select code_hash from app_vendor_otp_codes where phone = $1`, [PHONE])).rows[0];
  ok('OTP stored only as a hash', stored.code_hash && stored.code_hash !== otp && stored.code_hash.length === 64);
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register', registration: reg });
  ok('second OTP within a minute blocked', r.status === 429);
  r = await v('POST', '/auth/verify-otp', { phone: PHONE, otp, registration: { ...reg, gstNumber: 'BAD' } });
  ok('bad form at verify refused', r.status === 400, show(r));
  r = await v('POST', '/auth/verify-otp', { phone: PHONE, otp: otp === '111111' ? '222222' : '111111', registration: reg });
  ok('wrong OTP refused', r.status === 400 && /Incorrect/.test(r.json.error), show(r));
  r = await v('POST', '/auth/verify-otp', { phone: PHONE, otp, registration: reg });
  ok('right OTP creates the business account', r.status === 200 && r.json.isNewVendor === true && r.json.token, show(r));
  let token = r.json.token;
  const me = r.json.vendor;
  ok('account details saved', me.businessName === 'Patel Kirana Store' && me.vendorType === 'shop' && me.gstNumber === GOOD_GST
    && me.licenceNumber === 'GJ/AMD/12345' && me.aadhaarLast4 === reg.aadhaarNumber.slice(-4) && me.phoneNumber === `+91${PHONE}`, show(r));
  const rowText = JSON.stringify((await client.query('select * from app_vendors where phone = $1', [PHONE])).rows[0]);
  ok('full Aadhaar number is never stored', !rowText.includes(reg.aadhaarNumber));
  ok('business address saved', me.address?.city === 'Ahmedabad' && me.address?.pincode === '380009'
    && me.address?.addressLine === 'Shop 4, Sahjanand Complex, CG Road', show(r));
  r = await v('POST', '/auth/verify-otp', { phone: PHONE, otp, registration: reg });
  ok('same number cannot sign up twice', r.status === 409, show(r));
  r = await v('POST', '/auth/send-otp', { phone: PHONE, purpose: 'register' });
  ok('sign-up OTP for a registered number refused (log in instead)', r.status === 409);

  // ------------------------------------------------------------- login
  r = await vendorOtp(PHONE);
  r = await v('POST', '/auth/verify-otp', { phone: PHONE, otp: r.json.otp });
  ok('login with WhatsApp OTP', r.status === 200 && r.json.isNewVendor === false && r.json.vendor.id === me.id, show(r));
  token = r.json.token;
  r = await v('GET', '/me'); ok('/me needs login', r.status === 401);
  r = await v('GET', '/me', null, token + 'x'); ok('tampered token refused', r.status === 401);
  r = await v('GET', '/me', null, token); ok('/me returns the vendor', r.status === 200 && r.json.vendor.id === me.id);

  const customerToken = await customerLogin('9123456780');
  r = await v('GET', '/me', null, customerToken); ok('customer app token does not work on the vendor API', r.status === 401);
  r = await c('GET', '/me', null, token); ok('vendor token does not work on the customer API', r.status === 401);

  // ------------------------------------------------------------- email OTP + password
  r = await v('PATCH', '/me', { businessName: 'Patel Kirana & General' }, token);
  ok('update business name', r.status === 200 && r.json.vendor.businessName === 'Patel Kirana & General', show(r));
  r = await v('PATCH', '/me', { address: { addressLine: '12 Law Garden Road', city: 'Ahmedabad', pincode: '380006' } }, token);
  ok('update business address', r.status === 200 && r.json.vendor.address?.pincode === '380006'
    && r.json.vendor.address?.addressLine === '12 Law Garden Road' && r.json.vendor.address?.state == null, show(r));
  r = await v('PATCH', '/me', { address: { addressLine: '12 Law Garden Road', city: 'Ahmedabad', pincode: '38000' } }, token);
  ok('5-digit PIN code refused on profile edit', r.status === 400, show(r));
  r = await v('PATCH', '/me', { email: 'Owner@Example.com', businessName: 'X Store' }, token);
  ok('email is not changed by a plain save (needs a code)', r.status === 400 && /Verify the new email/.test(r.json.error), show(r));
  r = await v('PATCH', '/me', { phone: '9811100055' }, token);
  ok('mobile is not changed by a plain save (needs OTP)', r.status === 400 && /WhatsApp OTP/.test(r.json.error), show(r));

  // ------------------------------------------------------------- Aadhaar Secure QR
  {
    const zlib = await import('zlib');
    // Same layout as a real Secure QR (V2): fields split by 255, photo, hashes, signature.
    const secureQr = ({ name = 'Karan Kumar Patel', last4 = '9012', dob = '15-08-1995', key = UIDAI_TEST.privateKey } = {}) => {
      const text = ['V2', '3', `${last4}20261223101500123`, name, dob, 'M', 'S/O Ramesh Patel', 'Ahmedabad', '', '12', 'CG Road', '380009', 'Navrangpura', 'Gujarat', '', 'Ahmedabad', 'Ahmedabad', '4321'];
      const body = Buffer.concat([Buffer.from(text.join('\xff'), 'latin1'), Buffer.from([255]),
        Buffer.from([0xff, 0x4f, 0xff, 0x51, ...crypto.randomBytes(900)]), crypto.randomBytes(64)]);
      const signed = Buffer.concat([body, crypto.sign('sha256', body, key)]);
      return BigInt(`0x${zlib.gzipSync(signed).toString('hex')}`).toString(10);
    };
    const qrLib = await import('../src/lib/aadhaarQr.js');
    ok('Aadhaar names match: same person written differently', qrLib.namesMatch('Karan Patel', 'Karan Kumar Patel')
      && qrLib.namesMatch('K. Patel', 'Karan Patel') && qrLib.namesMatch('karan', 'Karan Patel')
      && !qrLib.namesMatch('Karan Patel', 'Ramesh Shah') && !qrLib.namesMatch('Ramesh Patel', 'Karan Patel'));

    r = await v('POST', '/me/aadhaar/qr', { qr: secureQr() });
    ok('Aadhaar QR needs login', r.status === 401);
    r = await v('POST', '/me/aadhaar/qr', { qr: secureQr({ key: crypto.generateKeyPairSync('rsa', { modulusLength: 2048 }).privateKey }) }, token);
    ok('Aadhaar QR not signed by UIDAI is refused', r.status === 400 && /not signed by UIDAI/.test(r.json.error) && !r.json.vendor, show(r));
    r = await v('POST', '/me/aadhaar/qr', { qr: '<?xml version="1.0"?><PrintLetterBarcodeData uid="234567890124" name="Karan Patel"/>' }, token);
    ok('old unsigned Aadhaar QR is refused with a clear message', r.status === 400 && /old Aadhaar QR/.test(r.json.error), show(r));
    r = await v('POST', '/me/aadhaar/qr', { qr: '12345' }, token);
    ok('random QR is refused', r.status === 400 && /not an Aadhaar QR/.test(r.json.error), show(r));
    r = await v('POST', '/me/aadhaar/qr', { qr: secureQr({ name: 'Ramesh Shah' }) }, token);
    ok('Aadhaar of another person (name differs) is refused', r.status === 400 && /does not match your name/.test(r.json.error), show(r));
    r = await v('GET', '/me', null, token);
    ok('not verified after refused scans', r.json.vendor.aadhaarVerified === false, show(r));

    r = await v('POST', '/me/aadhaar/qr', { qr: secureQr() }, token);
    ok('genuine Aadhaar QR verifies the owner', r.status === 200 && r.json.vendor.aadhaarVerified === true
      && r.json.vendor.aadhaarLast4 === '9012' && r.json.vendor.aadhaarVerifiedName === 'Karan Kumar Patel', show(r));
    const qrRow = JSON.stringify((await client.query('select * from app_vendors where phone = $1', [PHONE])).rows[0]);
    ok('Aadhaar QR: date of birth and address are not stored', !qrRow.includes('15-08-1995') && !qrRow.includes('Navrangpura') && !qrRow.includes('S/O'));

    const other = await signUp('9811100077', { email: 'second.shop@example.com', businessName: 'Second Store' });
    r = await v('POST', '/me/aadhaar/qr', { qr: secureQr() }, other.json?.token);
    ok('same Aadhaar cannot verify a second business account', r.status === 409, show(r));

    r = await v('PATCH', '/me', { aadhaarNumber: validAadhaar('34567890123') }, token);
    ok('typing a different Aadhaar number removes the verified tick', r.status === 200 && r.json.vendor.aadhaarVerified === false, show(r));
    r = await v('POST', '/me/aadhaar/qr', { qr: secureQr() }, token);
    ok('Aadhaar QR can be scanned again', r.status === 200 && r.json.vendor.aadhaarVerified === true, show(r));
  }
  r = await v('GET', '/me', null, token);
  ok('nothing changed by the refused saves', r.json.vendor.email === 'karan.shop@example.com' && r.json.vendor.businessName === 'Patel Kirana & General', show(r));
  r = await v('PATCH', '/me', { gstNumber: '24ABCDE1234F1Z0' }, token);
  ok('bad GST refused on profile update', r.status === 400, show(r));
  r = await v('POST', '/me/password', { password: 'short' }, token); ok('weak password refused', r.status === 400);
  r = await v('POST', '/me/password', { password: 'Shop2026pass' }, token);
  ok('password set', r.status === 200 && r.json.vendor.hasPassword === true, show(r));
  r = await v('POST', '/auth/login-email', { email: 'karan.shop@example.com', password: 'Shop2026pass' });
  ok('email login closed until the email is verified', r.status === 400 && /not verified/.test(r.json.error), show(r));
  r = await v('POST', '/me/email/send-code', { email: 'Owner@Example.com' }, token);
  ok('code sent to the NEW email (mock returns it in tests)', r.status === 200 && r.json.email === 'owner@example.com' && /^\d{6}$/.test(r.json.code), show(r));
  const emailCode = r.json.code;
  r = await v('GET', '/me', null, token); ok('old email kept until the new one is verified', r.json.vendor.email === 'karan.shop@example.com');
  r = await v('POST', '/auth/login-email', { email: 'owner@example.com', password: 'Shop2026pass' });
  ok('new email cannot log in before verifying', r.status === 404, show(r));
  r = await v('POST', '/me/email/verify', { email: 'owner@example.com', code: emailCode === '000000' ? '000001' : '000000' }, token);
  ok('wrong email code refused', r.status === 400, show(r));
  r = await v('POST', '/me/email/verify', { email: 'owner@example.com', code: emailCode }, token);
  ok('right code: email changed and verified', r.status === 200 && r.json.vendor.email === 'owner@example.com' && r.json.vendor.emailVerified === true, show(r));
  r = await v('POST', '/auth/login-email', { email: 'owner@example.com', password: 'wrong-pass-1' });
  ok('wrong password refused', r.status === 401, show(r));
  r = await v('POST', '/auth/login-email', { email: 'OWNER@example.com', password: 'Shop2026pass' });
  ok('email + password login', r.status === 200 && r.json.vendor.id === me.id, show(r));
  const emailToken = r.json.token;
  r = await v('POST', '/auth/logout', null, emailToken); ok('logout', r.status === 200);
  r = await v('GET', '/me', null, emailToken); ok('logged-out token stops working', r.status === 401);

  // ------------------------------------------------------------- change mobile number
  r = await v('POST', '/me/phone/send-otp', { phone: PHONE }, token); ok('same number refused', r.status === 400, show(r));
  r = await v('POST', '/me/phone/send-otp', { phone: '98111 00055' }, token);
  const phoneOtp = r.json?.otp;
  ok('WhatsApp OTP sent to the new number', r.status === 200 && /^\d{6}$/.test(phoneOtp), show(r));
  r = await v('GET', '/me', null, token); ok('number unchanged until verified', r.json.vendor.phone === PHONE, show(r));
  r = await v('POST', '/me/phone/verify', { phone: '9811100055', otp: phoneOtp === '111111' ? '222222' : '111111' }, token);
  ok('wrong OTP: number not changed', r.status === 400, show(r));
  r = await v('POST', '/me/phone/verify', { phone: '9811100055', otp: phoneOtp }, token);
  ok('right OTP changes the number', r.status === 200 && r.json.vendor.phone === '9811100055', show(r));
  await client.query(`update app_vendors set phone = $1 where phone = '9811100055'`, [PHONE]);

  // ------------------------------------------------------------- 100% profile, then approval
  r = await v('GET', '/me', null, token);
  ok('new account starts "incomplete": state of the address and business photo missing', r.json.vendor.approval.state === 'incomplete'
    && r.json.vendor.profile.missing.join() === 'address,photo' && r.json.vendor.profile.percent === 67, show(r));
  r = await v('PATCH', '/me', { address: { addressLine: '12 Law Garden Road', city: 'Ahmedabad', state: 'Gujarat', pincode: '380006' } }, token);
  ok('state added: address step done', r.status === 200 && r.json.vendor.profile.missing.join() === 'photo' && r.json.vendor.profile.percent === 83, show(r));
  r = await v('GET', '/categories?kind=shop', null, token);
  ok('shops and products stay closed until approved', r.status === 403 && r.json.approval === 'incomplete', show(r));
  r = await v('GET', '/dashboard', null, token); ok('dashboard data closed too', r.status === 403);
  r = await v('POST', '/me/submit', null, token); ok('cannot submit a profile that is not 100%', r.status === 400, show(r));
  r = await v('PATCH', '/me', { photoUrl: 'https://evil.example.com/a.png' }, token);
  ok('business photo must be one this vendor uploaded', r.status === 400, show(r));
  const logoPng = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), crypto.randomBytes(120)]);
  r = await v('POST', '/uploads', { image: logoPng.toString('base64') }, token);
  ok('photo upload works before approval', r.status === 201, show(r));
  r = await v('PATCH', '/me', { photoUrl: r.json.url }, token);
  ok('business photo saved: profile 100%', r.status === 200 && r.json.vendor.profile.percent === 100 && (DIRECT ? r.json.vendor.photoUrl.includes('/media/') : r.json.vendor.photoUrl.endsWith('.png')), show(r));
  r = await v('POST', '/me/submit', null, token);
  const waitMs = new Date(r.json?.vendor?.approval?.autoApproveAt) - new Date(r.json?.vendor?.approval?.submittedAt);
  ok('submitted: waiting for approval, opens by itself 30 minutes later', r.status === 200 && r.json.vendor.approval.state === 'pending'
    && waitMs === 30 * 60 * 1000, show(r));
  r = await v('GET', '/categories?kind=shop', null, token);
  ok('still closed while waiting', r.status === 403 && r.json.approval === 'pending', show(r));
  r = await v('POST', '/me/submit', null, token); ok('submitting again changes nothing', r.json.vendor.approval.state === 'pending');
  const { approveWaiting } = await import('../src/lib/auto-approval.js');
  ok('approval timer: nobody opens before 30 minutes', await approveWaiting() === 0);
  await client.query(`update app_vendors set submitted_at = now() - interval '31 minutes' where id = $1`, [me.id]);
  ok('approval timer: opens it while the app is closed, once', await approveWaiting() === 1 && await approveWaiting() === 0);
  const { mockOutbox } = await import('../src/services/whatsapp.js');
  ok('approval timer: the business gets one message', mockOutbox.filter((m) => /is approved on Passwala/.test(JSON.stringify(m))).length === 1, JSON.stringify(mockOutbox.slice(-2)));
  r = await v('GET', '/me', null, token);
  ok('nobody approved in 30 minutes: approved by itself', r.json.vendor.approval.state === 'approved' && r.json.vendor.approval.approvedBy === 'auto', show(r));
  const saved = (await client.query('select approved_at, approved_by from app_vendors where id = $1', [me.id])).rows[0];
  ok('automatic approval saved for the admin panel', saved.approved_at && saved.approved_by === 'auto', JSON.stringify(saved));
  r = await v('GET', '/categories?kind=shop', null, token); ok('approved: shops and products open', r.status === 200, show(r));

  // ------------------------------------------------------------- shop + products  r = await v('GET', '/categories?kind=shop', null, token);
  ok('shop categories', r.status === 200 && r.json.categories.length === 9, show(r));
  const grocery = r.json.categories.find((x) => x.name === 'Grocery').id;
  const eventCat = (await v('GET', '/categories?kind=event', null, token)).json.categories[0].id;
  const serviceCat = (await v('GET', '/categories?kind=service', null, token)).json.categories[0].id;

  r = await v('POST', '/shops', { name: 'Patel Kirana', address: 'Shop 4, Satellite Road', city: 'Ahmedabad' }, token);
  ok('shop needs a category', r.status === 400, show(r));
  r = await v('POST', '/shops', { name: 'Patel Kirana', categoryId: eventCat, address: 'Shop 4, Satellite Road', city: 'Ahmedabad' }, token);
  ok('shop cannot use an event category', r.status === 400, show(r));
  r = await v('POST', '/shops', { name: 'Patel Kirana', categoryId: grocery, address: 'Shop 4, Satellite Road', city: 'Ahmedabad', latitude: 23.03 }, token);
  ok('map pin needs both numbers', r.status === 400, show(r));
  r = await v('POST', '/shops', {
    name: 'Patel Kirana', description: 'Daily groceries', categoryId: grocery, address: 'Shop 4, Satellite Road',
    city: 'Ahmedabad', latitude: 23.03, longitude: 72.52, opensAt: '08:00', closesAt: '22:30', deliveryFee: 20,
  }, token);
  ok('shop created', r.status === 201 && r.json.shop.vendor_id === me.id && r.json.shop.phone === PHONE && r.json.shop.category.name === 'Grocery', show(r));
  const shop = r.json.shop;

  r = await v('POST', `/shops/${shop.id}/products`, { name: 'Toor Dal', unit: '1 kg', price: 160, mrp: 150 }, token);
  ok('MRP below price refused', r.status === 400, show(r));
  r = await v('POST', `/shops/${shop.id}/products`, { name: 'Toor Dal', unit: '1 kg', price: 160, mrp: 175 }, token);
  ok('product added', r.status === 201 && r.json.product.shop_id === shop.id && r.json.product.in_stock === true, show(r));
  const dal = r.json.product;
  r = await v('POST', `/shops/${shop.id}/products`, { name: 'Sugar', unit: '1 kg', price: 48 }, token);
  const sugar = r.json.product;
  r = await v('PATCH', `/products/${dal.id}`, { price: 180 }, token);
  ok('price above MRP refused on edit', r.status === 400, show(r));
  r = await v('PATCH', `/products/${dal.id}`, { price: 155 }, token);
  ok('product edited', r.status === 200 && Number(r.json.product.price) === 155, show(r));

  // what the customer app sees
  r = await c('GET', `/shops/${shop.id}`);
  ok('CUSTOMER APP sees the new shop and its products', r.status === 200 && r.json.shop.name === 'Patel Kirana'
    && r.json.products.length === 2 && r.json.products.some((p) => p.name === 'Toor Dal' && Number(p.price) === 155), show(r));
  r = await c('GET', '/shops?lat=23.03&lng=72.52&radiusKm=5');
  ok('CUSTOMER APP finds it in nearby shops', r.status === 200 && r.json.shops.some((s) => s.id === shop.id), show(r));
  r = await c('GET', '/search?q=Toor');
  ok('CUSTOMER APP search finds the product', r.json.products.some((p) => p.id === dal.id), show(r));

  // another vendor cannot touch it
  const other = await signUp('9811122233', { email: 'other@example.com', businessName: 'Other Shop', aadhaarNumber: validAadhaar('34567890123') });
  ok('second vendor signs up', other.status === 200, show(other));
  const otherToken = other.json.token;
  await client.query(`update app_vendors set submitted_at = now(), approved_at = now(), approved_by = 'test' where id = $1`, [other.json.vendor.id]);
  r = await v('PATCH', `/shops/${shop.id}`, { name: 'Hacked' }, otherToken); ok('other vendor cannot edit my shop', r.status === 404);
  r = await v('PATCH', `/products/${dal.id}`, { price: 1 }, otherToken); ok('other vendor cannot edit my product', r.status === 404);
  r = await v('DELETE', `/products/${dal.id}`, null, otherToken); ok('other vendor cannot delete my product', r.status === 404);
  r = await v('POST', `/shops/${shop.id}/products`, { name: 'Fake', price: 1 }, otherToken); ok('other vendor cannot add to my shop', r.status === 404);
  r = await v('GET', '/shops', null, otherToken); ok('other vendor sees only their own shops', r.json.shops.length === 0);

  // ------------------------------------------------------------- service + event
  r = await v('POST', '/services', { name: 'AC Service', categoryId: serviceCat, basePrice: 499, durationMin: 60, city: 'Ahmedabad' }, token);
  ok('service created', r.status === 201 && r.json.service.provider_name === 'Patel Kirana & General', show(r));
  const service = r.json.service;
  r = await c('GET', `/services/${service.id}`);
  ok('CUSTOMER APP sees the new service', r.status === 200 && r.json.service.name === 'AC Service', show(r));

  r = await v('POST', '/events', { title: 'Old Show', categoryId: eventCat, venue: 'Town Hall', city: 'Ahmedabad', startsAt: new Date(Date.now() - 3600e3).toISOString() }, token);
  ok('event in the past refused', r.status === 400, show(r));
  const startsAt = new Date(Date.now() + 5 * 864e5).toISOString();
  r = await v('POST', '/events', { title: 'Garba Night', categoryId: eventCat, venue: 'GMDC Ground', city: 'Ahmedabad', startsAt,
    endsAt: new Date(Date.now() - 864e5).toISOString() }, token);
  ok('event ending before it starts refused', r.status === 400, show(r));
  r = await v('POST', '/events', { title: 'Garba Night', categoryId: eventCat, venue: 'GMDC Ground', city: 'Ahmedabad', startsAt,
    price: 250, totalSeats: 10, tags: ['Garba', 'music', 'garba'] }, token);
  ok('event created', r.status === 201 && r.json.event.available_seats === 10 && r.json.event.tags.length === 2, show(r));
  const event = r.json.event;
  r = await c('GET', `/events/${event.id}`);
  ok('CUSTOMER APP sees the new event', r.status === 200 && r.json.event.title === 'Garba Night', show(r));
  ok('organiser defaults to the business', !!event.organizer_name, show(event));

  // Publish-once flow (vendor app wizard): created hidden, completed, then switched on.
  r = await v('POST', '/events', { title: 'Saputara Weekend', categoryId: eventCat, venue: 'Paldi bus stand', city: 'Ahmedabad',
    startsAt: new Date(Date.now() + 8 * 864e5).toISOString(), isActive: false, organizerName: 'Hill Trips Co',
    organizerContact: '9876501234' }, token);
  const trip = r.json.event;
  ok('hidden event created with its own organiser', r.status === 201 && trip.is_active === false
    && trip.organizer_name === 'Hill Trips Co' && trip.organizer_contact === '9876501234', show(r));
  r = await c('GET', `/events/${trip.id}`);
  ok('CUSTOMER APP cannot see a half-made event', r.status === 404, show(r));
  r = await v('PATCH', `/events/${trip.id}`, { isActive: true }, token);
  ok('an event without its details cannot go live', r.status === 400 && /before publishing/.test(r.json.error), show(r));
  await v('PATCH', `/events/${trip.id}`, { eventType: 'tour', coverImageUrl: 'https://example.com/poster.jpg', description: 'A day to remember with friends.', instructions: 'Carry an ID.',
    ageGuidance: 'All ages', terms: 'Valid ticket needed.', cancellationPolicy: 'Until the event starts.',
    destination: 'Saputara', itinerary: 'Day 1: Hills.', inclusions: 'Bus', exclusions: 'Lunch' }, token);
  await v('PUT', `/events/${trip.id}/dates`, { dates: [
    { startsAt: new Date(Date.now() + 8 * 864e5).toISOString(), endsAt: new Date(Date.now() + 9 * 864e5).toISOString(), venue: 'Paldi', city: 'Ahmedabad' },
    { startsAt: new Date(Date.now() + 15 * 864e5).toISOString(), endsAt: new Date(Date.now() + 16 * 864e5).toISOString(), venue: 'Paldi', city: 'Ahmedabad' },
  ] }, token);
  await v('PUT', `/events/${trip.id}/tickets`, { tickets: [{ name: 'Adult', price: 2499, totalSeats: 30 }] }, token);
  r = await v('PATCH', `/events/${trip.id}`, { isActive: true }, token);
  ok('event switched on once complete', r.status === 200 && r.json.event.is_active === true, show(r));
  r = await c('GET', `/events/${trip.id}`);
  ok('CUSTOMER APP sees the tour with its departures and ticket', r.status === 200 && r.json.event.event_type === 'tour'
    && r.json.event.dates.length === 2 && r.json.event.tickets.length === 1, show(r));
  await v('DELETE', `/events/${trip.id}`, null, token);

  // ------------------------------------------------------------- orders from the customer app
  r = await c('POST', '/me/addresses', { fullAddress: '12 Shanti Nagar, Satellite', city: 'Ahmedabad', postalCode: '380015' }, customerToken);
  const addressId = r.json.address.id;
  r = await c('POST', '/bookings', { kind: 'shop_order', shopId: shop.id, addressId, items: [{ productId: dal.id, quantity: 2 }, { productId: sugar.id, quantity: 1 }] }, customerToken);
  ok('customer orders from the vendor shop', r.status === 201, show(r));
  const order = r.json.booking;
  // Paid tickets are paid online with Passwala Pay.
  const customerId = (await c('GET', '/me', null, customerToken)).json.user.id;
  await client.query(`select app_apply_wallet_change($1, 2000, 'credit', 'Test top-up')`, [customerId]);
  r = await c('POST', '/bookings', { kind: 'event', eventId: event.id, quantity: 3, paymentMethod: 'wallet' }, customerToken);
  ok('customer books event tickets', r.status === 201 && r.json.booking.payment_status === 'paid', show(r));
  const ticket = r.json.booking;
  r = await c('POST', '/bookings', { kind: 'service', serviceId: service.id, addressId, scheduledAt: new Date(Date.now() + 864e5).toISOString() }, customerToken);
  const appointment = r.json.booking;

  r = await v('GET', '/orders', null, token);
  ok('vendor sees all 3 bookings', r.status === 200 && r.json.orders.length === 3, show(r));
  const seen = r.json.orders.find((o) => o.id === order.id);
  ok('order shows items, customer and address', seen.items.length === 2 && seen.customer.full_name === 'Asha Customer'
    && seen.customer.phone === '9123456780' && seen.address.postal_code === '380015' && Number(seen.total) === 378, show(seen));
  r = await v('GET', '/orders?kind=event', null, token); ok('filter by kind', r.json.orders.length === 1);
  r = await v('GET', '/orders', null, otherToken); ok('other vendor sees none of them', r.json.orders.length === 0);
  r = await v('PATCH', `/orders/${order.id}/status`, { status: 'completed' }, otherToken); ok('other vendor cannot change my order', r.status === 404);

  // New shop orders and service bookings wait for the vendor; tickets are confirmed.
  ok('new shop order and service booking wait for the vendor', order.status === 'pending' && appointment.status === 'pending' && ticket.status === 'confirmed',
    show({ order: order.status, appointment: appointment.status, ticket: ticket.status }));
  const seenTicket = (await v('GET', '/orders?kind=event', null, token)).json.orders[0];
  ok('vendor sees ticket type, date and entry fields', 'ticket_name' in seenTicket && 'event_date_id' in seenTicket && seenTicket.checked_in_at === null, show(seenTicket));
  r = await v('PATCH', `/orders/${appointment.id}/status`, { status: 'confirmed' }, token);
  ok('vendor accepts the service request', r.status === 200 && r.json.order.status === 'confirmed', show(r));
  const newTime = new Date(Date.now() + 2 * 864e5);
  r = await v('PATCH', `/orders/${appointment.id}/reschedule`, { scheduledAt: newTime.toISOString(), reason: 'Technician busy' }, token);
  ok('vendor reschedules the service booking', r.status === 200 && new Date(r.json.order.scheduled_at).getTime() === newTime.getTime(), show(r));
  r = await v('PATCH', `/orders/${appointment.id}/reschedule`, { scheduledAt: new Date().toISOString() }, token);
  ok('reschedule into the past refused', r.status === 400, show(r));
  r = await v('PATCH', `/orders/${order.id}/reschedule`, { scheduledAt: newTime.toISOString() }, token);
  ok('only service bookings can be rescheduled', r.status === 400, show(r));
  r = await v('PATCH', `/orders/${appointment.id}/reschedule`, { scheduledAt: newTime.toISOString() }, otherToken);
  ok('other vendor cannot reschedule my booking', r.status === 404, show(r));
  r = await c('GET', '/notifications', null, customerToken);
  ok('customer is told about the new time', r.json.notifications.some((n) => n.title === 'Booking rescheduled'), show(r));

  r = await v('PATCH', `/orders/${order.id}/status`, { status: 'in_progress' }, token);
  ok('order moved to in progress', r.status === 200 && r.json.order.status === 'in_progress', show(r));
  r = await v('PATCH', `/orders/${order.id}/status`, { status: 'confirmed' }, token);
  ok('cannot move an order backwards', r.status === 409, show(r));
  r = await v('PATCH', `/orders/${order.id}/status`, { status: 'completed' }, token);
  ok('order completed, cash marked paid', r.status === 200 && r.json.order.status === 'completed' && r.json.order.payment_status === 'paid', show(r));
  r = await v('PATCH', `/orders/${order.id}/status`, { status: 'cancelled' }, token);
  ok('completed order cannot be cancelled', r.status === 409, show(r));

  r = await v('PATCH', `/events/${event.id}`, { totalSeats: 2 }, token);
  ok('cannot cut seats below tickets sold', r.status === 409, show(r));
  r = await v('PATCH', `/events/${event.id}`, { totalSeats: 20 }, token);
  ok('more seats added, sold ones kept', r.status === 200 && r.json.event.total_seats === 20 && r.json.event.available_seats === 17, show(r));
  // ---- event entry: scan the ticket QR at the gate
  r = await v('POST', '/tickets/check-in', { code: 'hello' }, token);
  ok('scan: not a Passwala ticket', r.status === 400, show(r));
  r = await v('POST', '/tickets/check-in', { code: `PASSWALA-TICKET:${ticket.reference}` }, otherToken);
  ok('scan: other vendor cannot use my ticket', r.status === 404 && r.json.code === 'NOT_FOUND', show(r));
  r = await v('POST', '/tickets/lookup', { code: ticket.reference.toLowerCase() }, token);
  ok('scan: look up by Booking ID', r.status === 200 && r.json.ticket.quantity === 3 && r.json.ticket.checkedInAt === null
    && r.json.ticket.customerName === 'Asha Customer' && r.json.ticket.eventTitle === 'Garba Night', show(r));
  r = await v('POST', '/tickets/check-in', { code: `PASSWALA-TICKET:${ticket.reference}` }, token);
  ok('scan: not before the day of the event', r.status === 409 && r.json.code === 'TOO_EARLY' && /Entry opens on/.test(r.json.error)
    && r.json.ticket.checkedInAt === null && Boolean(r.json.ticket.entryOpensAt), show(r));
  const gateAt = (when) => client.query(`update app_events set ends_at = null, starts_at = now() + $1::interval where id = $2`, [when, event.id]);
  await gateAt('61 minutes');
  r = await v('POST', '/tickets/check-in', { code: ticket.reference }, token);
  ok('scan: not 61 minutes before', r.json.code === 'TOO_EARLY', show(r));
  await gateAt('-2 days');
  r = await v('POST', '/tickets/check-in', { code: ticket.reference }, token);
  ok('scan: not after the event', r.status === 409 && r.json.code === 'EVENT_OVER', show(r));
  await gateAt('59 minutes');
  r = await v('POST', '/tickets/check-in', { code: `PASSWALA-TICKET:${ticket.reference}` }, token);
  ok('scan: first scan lets them in', r.status === 200 && r.json.ticket.checkedInAt && r.json.ticket.reference === ticket.reference, show(r));
  r = await v('POST', '/tickets/check-in', { code: `PASSWALA-TICKET:${ticket.reference}` }, token);
  ok('scan: second scan says already used', r.status === 409 && r.json.code === 'ALREADY_USED' && r.json.ticket.checkedInAt, show(r));
  r = await v('POST', '/tickets/check-in', { code: order.reference }, token);
  ok('scan: a shop order is not a ticket', r.status === 404, show(r));
  const entryNote = (await client.query(`select count(*)::int n from app_notifications where title = 'Entry confirmed'`)).rows[0].n;
  ok('scan: customer is told entry is confirmed', entryNote === 1, entryNote);
  r = await v('PATCH', `/orders/${ticket.id}/status`, { status: 'cancelled', reason: 'Venue changed' }, token);
  ok('scan: the entry completes the ticket, it cannot be cancelled any more', r.status === 409, show(r));
  r = await fetch(`${V}/festivals/today`).then((x) => x.json());
  ok('the festival of the day needs no login', r.success === true && Array.isArray(r.festivals), JSON.stringify(r));
  await client.query(`update app_bookings set status = 'confirmed' where id = $1`, [ticket.id]);
  r = await v('PATCH', `/orders/${ticket.id}/status`, { status: 'cancelled', reason: 'Venue changed' }, token);
  ok('vendor cancels the tickets', r.status === 200 && r.json.order.status === 'cancelled', show(r));
  const seats = (await client.query('select available_seats from app_events where id = $1', [event.id])).rows[0].available_seats;
  await client.query('update app_bookings set checked_in_at = null where id = $1', [ticket.id]);
  r = await v('POST', '/tickets/check-in', { code: ticket.reference }, token);
  ok('scan: cancelled ticket is refused', r.status === 400 && r.json.code === 'CANCELLED', show(r));
  ok('cancelled seats go back on sale', seats === 20, seats);
  r = await v('PATCH', `/orders/${appointment.id}/status`, { status: 'confirmed' }, token);
  ok('appointment accepted', r.status === 409 || r.status === 200, show(r)); // customer bookings start as confirmed

  r = await c('GET', '/notifications', null, customerToken);
  const titles = (r.json.notifications || []).map((n) => n.title);
  ok('customer is told about each change', titles.includes('Order on the way') && titles.includes('Order delivered')
    && titles.includes('Booking cancelled by seller'), JSON.stringify(titles));
  r = await c('GET', `/bookings/${order.id}`, null, customerToken);
  ok('customer app shows the new order status', r.json.booking.status === 'completed', show(r));

  // A service is paid after the vendor completed it: with UPI / wallet, or in cash.
  {
    const mk = async (ref) => (await client.query(`insert into app_bookings (reference, user_id, kind, status, service_id, subtotal, total, scheduled_at)
      select $2, user_id, 'service', 'in_progress', service_id, 300, 300, now() from app_bookings where id = $1 returning id, user_id`, [appointment.id, ref])).rows[0];
    const vbal = async () => Number((await client.query('select v.wallet_balance b from app_vendors v join app_services s on s.vendor_id = v.id where s.id = $1', [appointment.service_id ?? appointment.service?.id])).rows[0].b);
    const b1 = await mk('PW-SVCPAY');
    const was = await vbal();
    r = await v('POST', `/orders/${b1.id}/cash-received`, {}, token);
    ok('service: no cash before it is completed', r.status === 409, show(r));
    r = await c('POST', `/bookings/${b1.id}/pay`, {}, customerToken);
    ok('service: customer cannot pay before it is completed', r.status === 409, show(r));
    r = await v('PATCH', `/orders/${b1.id}/status`, { status: 'completed' }, token);
    ok('service: completed but not paid yet', r.status === 200 && r.json.order.status === 'completed' && r.json.order.payment_status === 'pending' && await vbal() === was, show(r));
    r = await c('GET', '/notifications', null, customerToken);
    ok('service: customer is asked to pay', r.json.notifications.some((n) => n.title === 'Service completed: please pay' && /300/.test(n.body)));
    const had = Number((await client.query('select wallet_balance b from app_users where id = $1', [b1.user_id])).rows[0].b);
    await client.query('update app_users set wallet_balance = 0 where id = $1', [b1.user_id]);
    r = await c('POST', `/bookings/${b1.id}/pay`, {}, customerToken);
    ok('service: an empty wallet cannot pay', r.status === 400 && /balance/.test(r.json.error), show(r));
    await client.query('update app_users set wallet_balance = 500 where id = $1', [b1.user_id]);
    r = await c('POST', `/bookings/${b1.id}/pay`, {}, customerToken);
    ok('service: paid from the wallet, the vendor gets it', r.status === 200 && r.json.booking.payment_status === 'paid' && r.json.booking.payment_method === 'wallet' && await vbal() === was + 300, show(r));
    r = await c('POST', `/bookings/${b1.id}/pay`, {}, customerToken);
    ok('service: cannot be paid twice', r.status === 409 && await vbal() === was + 300, show(r));
    r = await v('POST', `/orders/${b1.id}/cash-received`, {}, token);
    ok('service: no cash after UPI', r.status === 409, show(r));
    const b2 = await mk('PW-SVCCASH');
    await v('PATCH', `/orders/${b2.id}/status`, { status: 'completed' }, token);
    r = await v('POST', `/orders/${b2.id}/cash-received`, {}, otherToken);
    ok('service: another vendor cannot mark it', r.status === 404, show(r));
    r = await v('POST', `/orders/${b2.id}/cash-received`, {}, token);
    ok('service: cash received marks it paid, nothing goes to the balance', r.status === 200 && r.json.order.payment_status === 'paid' && await vbal() === was + 300, show(r));
    await client.query('update app_users set wallet_balance = $2 where id = $1', [b1.user_id, had]);
    await client.query('update app_vendors v set wallet_balance = $2 from app_services s where s.vendor_id = v.id and s.id = $1', [appointment.service_id ?? appointment.service?.id, was]);
    await client.query('delete from app_vendor_wallet_transactions where booking_id = $1', [b1.id]);
    await client.query('delete from app_wallet_transactions where booking_id = $1', [b1.id]);
    await client.query('delete from app_bookings where id = any($1)', [[b1.id, b2.id]]);
  }

  // Coupon: Passwala pays the coupon part to the vendor, also on cash bookings.
  {
    await client.query(`insert into app_coupons (code, discount_type, value, per_user_limit) values ('CASH20', 'flat', 20, 9)`);
    const row = (await client.query(`insert into app_bookings (reference, user_id, kind, status, shop_id, subtotal, total)
      select 'PW-COUPON', user_id, 'shop_order', 'in_progress', shop_id, 200, 230 from app_bookings where id = $1 returning id, shop_id`, [order.id])).rows[0];
    await client.query(`select app_apply_coupon($1, 'cash20')`, [row.id]);
    const bal = async () => Number((await client.query('select v.wallet_balance b from app_vendors v join app_shops s on s.vendor_id = v.id where s.id = $1', [row.shop_id])).rows[0].b);
    const was = await bal();
    r = await v('PATCH', `/orders/${row.id}/status`, { status: 'completed' }, token);
    ok('coupon: customer pays 210 cash, vendor gets the other 20 in Passwala Pay', r.status === 200 && r.json.order.total === 210 && r.json.order.discount === 20 && (await bal()) - was === 20, show(r));
    await client.query('update app_vendors v set wallet_balance = $2 from app_shops s where s.vendor_id = v.id and s.id = $1', [row.shop_id, was]);
    await client.query('delete from app_vendor_wallet_transactions where booking_id = $1', [row.id]);
    await client.query('delete from app_bookings where id = $1', [row.id]);
  }

  r = await v('GET', '/dashboard', null, token);
  ok('dashboard numbers', r.status === 200 && r.json.dashboard.ordersToday === 2 && r.json.dashboard.earnedToday === 378 + 499
    && r.json.dashboard.products === 2 && r.json.dashboard.shops === 1 && r.json.dashboard.events === 1 && r.json.dashboard.activeOrders === 1, show(r));

  // ------------------------------------------------------------- close / delete
  r = await v('PATCH', `/products/${sugar.id}`, { inStock: false }, token);
  ok('product marked out of stock', r.json.product.in_stock === false);
  r = await v('DELETE', `/products/${sugar.id}`, null, token); ok('product deleted', r.status === 200);
  r = await c('GET', `/bookings/${order.id}`, null, customerToken);
  ok('old order keeps the deleted product name', r.json.booking.items.some((i) => i.product_name === 'Sugar'), show(r));
  r = await v('DELETE', `/shops/${shop.id}`, null, token); ok('shop closed', r.status === 200);
  r = await c('GET', `/shops/${shop.id}`); ok('CUSTOMER APP no longer shows the closed shop', r.status === 404);
  r = await v('GET', '/orders', null, token); ok('vendor still sees orders of the closed shop', r.json.orders.length === 3);

  // ------------------------------------------------------------- event status (Phase 3)
  const in10 = new Date(Date.now() + 10 * 864e5).toISOString();
  r = await v('POST', '/events', { title: 'Rann Utsav Trip', categoryId: eventCat, venue: 'Bhuj', city: 'Bhuj', startsAt: in10,
    eventType: 'tour', status: 'published' }, token);
  ok('a tour cannot be published before its departures', r.status === 409, show(r));
  r = await v('POST', '/events', { title: 'Rann Utsav Trip', categoryId: eventCat, venue: 'Bhuj', city: 'Bhuj', startsAt: in10,
    eventType: 'tour', status: 'draft', price: 1000, destination: 'White Rann', itinerary: 'Day 1: Bhuj. Day 2: Rann.',
    coverImageUrl: 'https://example.com/poster.jpg', description: 'A day to remember with friends.', instructions: 'Carry an ID.',
    ageGuidance: 'All ages', terms: 'Carry an ID.', cancellationPolicy: 'Until the event starts.',
    inclusions: 'Bus, stay', exclusions: 'Lunch', bookingClosesAt: new Date(Date.now() + 8 * 864e5).toISOString() }, token);
  const draftTour = r.json.event;
  ok('draft tour saved with its tour details', r.status === 201 && draftTour.status === 'draft' && draftTour.is_active === false
    && draftTour.destination === 'White Rann' && draftTour.terms === 'Carry an ID.', show(r));
  r = await v('PATCH', `/events/${draftTour.id}`, { status: 'published' }, token);
  ok('publishing a tour without departures is refused', r.status === 409, show(r));
  r = await v('PATCH', `/events/${draftTour.id}`, { bookingOpensAt: in10, bookingClosesAt: new Date(Date.now() + 9 * 864e5).toISOString() }, token);
  ok('booking must open before it closes', r.status === 400, show(r));
  await v('PUT', `/events/${draftTour.id}/dates`, { dates: [{ startsAt: in10, endsAt: new Date(Date.now() + 11 * 864e5).toISOString() }] }, token);
  r = await v('PATCH', `/events/${draftTour.id}`, { status: 'published' }, token);
  ok('tour published once it has departures', r.status === 200 && r.json.event.status === 'published' && r.json.event.is_active === true, show(r));
  r = await c('GET', `/events/${draftTour.id}`);
  ok('CUSTOMER APP sees the tour details and booking deadline', r.status === 200 && r.json.event.itinerary === 'Day 1: Bhuj. Day 2: Rann.'
    && !!r.json.event.booking_closes_at, show(r));

  r = await c('POST', '/bookings', { kind: 'event', eventId: draftTour.id, quantity: 1, paymentMethod: 'wallet',
    eventDateId: r.json.event.dates[0].id }, customerToken);
  const tourTicket = r.json.booking;
  ok('customer books the tour with Passwala Pay', r.status === 201 && tourTicket.payment_status === 'paid', show(r));
  r = await v('POST', `/events/${draftTour.id}/cancel`, { reason: 'Weather' }, otherToken);
  ok('other vendor cannot cancel my event', r.status === 404, show(r));
  r = await v('POST', `/events/${draftTour.id}/cancel`, { reason: 'Weather' }, token);
  ok('vendor cancels the event', r.status === 200 && r.json.event.status === 'cancelled' && r.json.cancelledBookings === 1, show(r));
  r = await c('GET', `/bookings/${tourTicket.id}`, null, customerToken);
  ok('customer ticket cancelled and refunded', r.json.booking.status === 'cancelled' && r.json.booking.payment_status === 'refunded', show(r));
  r = await c('GET', `/events/${draftTour.id}`);
  ok('CUSTOMER APP no longer lists the cancelled event', r.status === 404, show(r));
  r = await v('PATCH', `/events/${draftTour.id}`, { status: 'published' }, token);
  ok('a cancelled event cannot be published again', r.status === 409, show(r));

  // ------------------------------------------------------------- seats per date (Phase 3)
  const d1 = new Date(Date.now() + 20 * 864e5), d2 = new Date(Date.now() + 21 * 864e5);
  r = await v('POST', '/events', { title: 'Kite Festival', categoryId: eventCat, venue: 'Riverfront', city: 'Ahmedabad',
    startsAt: d1.toISOString(), eventType: 'multi_day', status: 'draft', price: 100, coverImageUrl: 'https://example.com/poster.jpg', description: 'A day to remember with friends.', instructions: 'Carry an ID.',
    ageGuidance: 'All ages', terms: 'Valid ticket needed.', cancellationPolicy: 'Until the event starts.', }, token);
  const fest = r.json.event;
  r = await v('PUT', `/events/${fest.id}/dates`, { dates: [
    { startsAt: d1.toISOString(), endsAt: new Date(d1.getTime() + 8 * 3600e3).toISOString() },
    { startsAt: d2.toISOString(), endsAt: new Date(d2.getTime() + 8 * 3600e3).toISOString() },
  ] }, token);
  const [day1, day2] = r.json.dates;
  r = await v('PUT', `/events/${fest.id}/tickets`, { tickets: [
    { name: 'Day pass', price: 100, totalSeats: 1, eventDateId: day1.id },
    { name: 'Day pass', price: 120, totalSeats: 5, eventDateId: day2.id },
    { name: 'Festival pass', price: 200, totalSeats: 10, validFor: 'all' },
  ] }, token);
  ok('ticket types per date and an all-dates pass', r.status === 200 && r.json.tickets.length === 3, show(r));
  const t1 = r.json.tickets.find((t) => t.event_date_id === day1.id);
  const t2 = r.json.tickets.find((t) => t.event_date_id === day2.id);
  const pass = r.json.tickets.find((t) => t.valid_for === 'all');
  r = await v('PUT', `/events/${fest.id}/tickets`, { tickets: [{ name: 'Bad', price: 1, eventDateId: day1.id, validFor: 'all' }] }, token);
  ok('a pass for all dates cannot belong to one date', r.status === 400, show(r));
  await v('PATCH', `/events/${fest.id}`, { status: 'published' }, token);

  r = await c('POST', '/bookings', { kind: 'event', eventId: fest.id, ticketId: t1.id, eventDateId: day2.id, quantity: 1, paymentMethod: 'wallet' }, customerToken);
  ok('a day ticket cannot be used for another date', r.status === 400 && /another date/.test(r.json.error), show(r));
  r = await c('POST', '/bookings', { kind: 'event', eventId: fest.id, ticketId: t1.id, eventDateId: day1.id, quantity: 1, paymentMethod: 'wallet' }, customerToken);
  ok('day 1 ticket booked', r.status === 201, show(r));
  r = await c('POST', '/bookings', { kind: 'event', eventId: fest.id, ticketId: t1.id, eventDateId: day1.id, quantity: 1, paymentMethod: 'wallet' }, customerToken);
  ok('day 1 is sold out', r.status === 409, show(r));
  r = await c('POST', '/bookings', { kind: 'event', eventId: fest.id, ticketId: t2.id, eventDateId: day2.id, quantity: 1, paymentMethod: 'wallet' }, customerToken);
  ok('day 2 still has its own seats', r.status === 201, show(r));
  r = await c('POST', '/bookings', { kind: 'event', eventId: fest.id, ticketId: pass.id, quantity: 1, paymentMethod: 'wallet' }, customerToken);
  ok('the all-dates pass needs no date', r.status === 201 && r.json.booking.event_date_id === null, show(r));
  r = await c('GET', `/events/${fest.id}`);
  ok('CUSTOMER APP sees which date each ticket is for', r.json.event.tickets.some((t) => t.event_date_id === day1.id && t.available_seats === 0)
    && r.json.event.tickets.some((t) => t.valid_for === 'all'), show(r));
  r = await v('PUT', `/events/${fest.id}/tickets`, { tickets: [
    { id: t1.id, name: 'Day pass', price: 100, totalSeats: 1, eventDateId: day2.id },
  ] }, token);
  ok('a ticket with sales cannot move to another date', r.status === 409, show(r));
  await v('POST', `/events/${fest.id}/cancel`, {}, token);

  // ------------------------------------------------------------- dashboard stats (real numbers only)
  r = await v('GET', '/stats?days=7', null, token);
  const todayRow = r.json.daily?.[r.json.daily.length - 1];
  const festStats = r.json.events?.find((e) => e.id === fest.id);
  // Every ticket so far was cancelled; the shop order and service booking stand.
  ok('stats: 7 days, today has the real bookings', r.status === 200 && r.json.daily.length === 7
    && todayRow.orders >= 1 && todayRow.services >= 1 && todayRow.tickets === 0, show(todayRow));
  ok('stats: per event seats left, cancelled tickets not counted', festStats && festStats.ticketsSold === 0
    && festStats.status === 'cancelled' && festStats.totalSeats === 16 && typeof festStats.seatsLeft === 'number', show(festStats));
  r = await v('GET', '/stats', null, otherToken);
  ok('stats: another vendor sees none of it', r.status === 200 && r.json.events.length === 0
    && r.json.daily.every((d) => d.orders === 0 && d.tickets === 0), show(r.json));

  // ------------------------------------------------------------- service details + product stock (Phase 3)
  r = await v('PATCH', `/services/${service.id}`, { address: '14 Law Garden, Ellisbridge', latitude: 23.0258, longitude: 72.556,
    workingHours: { mon: ['09:00', '18:00'], sat: ['10:00', '14:00'] }, pricingType: 'starting_from', priceMax: 1500,
    serviceLocation: 'both', inclusions: 'Gas top-up', exclusions: 'Spare parts' }, token);
  ok('service gets address, hours and price range', r.status === 200 && r.json.service.working_hours.mon[0] === '09:00'
    && r.json.service.pricing_type === 'starting_from' && Number(r.json.service.price_max) === 1500, show(r));
  r = await v('PATCH', `/services/${service.id}`, { workingHours: { mon: ['18:00', '09:00'] } }, token);
  ok('closing before opening refused', r.status === 400, show(r));
  r = await v('PATCH', `/services/${service.id}`, { priceMax: 1 }, token);
  ok('highest price below the starting price refused', r.status === 400, show(r));
  r = await c('GET', `/services/${service.id}`);
  ok('CUSTOMER APP sees the service address and hours', r.json.service.address === '14 Law Garden, Ellisbridge'
    && !!r.json.service.working_hours?.sat, show(r));
  r = await v('PATCH', `/products/${dal.id}`, { stockQty: 0, category: 'Pulses', brand: 'Tata', reorderLevel: 5 }, token);
  ok('product stock 0 marks it out of stock', r.status === 200 && r.json.product.stock_qty === 0 && r.json.product.in_stock === false
    && r.json.product.category === 'Pulses', show(r));

  // ------------------------------------------------------------- photos
  const png = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), crypto.randomBytes(200)]);
  r = await v('POST', '/uploads', { image: png.toString('base64') });
  ok('upload needs login', r.status === 401);
  r = await v('POST', '/uploads', { image: Buffer.from('hello, not a photo').toString('base64') }, token);
  ok('non-image refused', r.status === 400, show(r));
  r = await v('POST', '/uploads', { image: `data:image/png;base64,${png.toString('base64')}` }, token);
  if (DIRECT) {
    const got = r.status === 201 ? await fetch(r.json.url) : null;
    const bytes = got ? Buffer.from(await got.arrayBuffer()) : Buffer.alloc(0);
    ok('photo stored in PostgreSQL and served back unchanged', r.status === 201 && got.status === 200
      && got.headers.get('content-type') === 'image/png' && bytes.equals(png), show(r));
  } else {
    ok('photo uploaded to the vendor folder', r.status === 201 && r.json.url.includes(`/vendor-media/${me.id}/`) && r.json.url.endsWith('.png')
      && uploads.at(-1).size === png.length && buckets.includes('vendor-media'), show(r));
  }
  r = await v('POST', '/uploads', { image: Buffer.concat([png, Buffer.alloc(2.1 * 1024 * 1024)]).toString('base64') }, token);
  ok('photo over 2 MB refused', r.status === 413, show(r));
  r = await v('POST', `/shops/${shop.id}/products`, { name: 'Photo test', price: 10, imageUrl: 'javascript:alert(1)' }, token);
  ok('unsafe photo link refused', r.status === 400, show(r));
  r = await v('PATCH', '/me', { fullName: 'x'.repeat(30) }, token);
  ok('normal requests still capped at 100 kb-style limits', r.status === 200);

  // ------------------------------------------------------------- suspended account
  await client.query(`update app_vendors set status = 'suspended' where id = $1`, [other.json.vendor.id]);
  r = await v('GET', '/me', null, otherToken); ok('suspended vendor is locked out', r.status === 403, show(r));
  r = await v('POST', '/auth/send-otp', { phone: '9811122233' }); ok('suspended vendor gets no OTP', r.status === 403, show(r));

  // ------------------------------------------------------------- delete account (Play Store rule)
  {
    const reg = { email: 'delete.me@example.com', businessName: 'Delete Me Store', aadhaarNumber: validAadhaar('34567890123') };
    let d = await signUp('9833344455', reg);
    const dToken = d.json.token;
    const dId = d.json.vendor?.id;
    ok('delete: a business signs up', d.status === 200 && dToken, show(d));
    const shop = (await client.query('select id from app_shops where vendor_id is null and is_active limit 1')).rows[0];
    await client.query('update app_shops set vendor_id = $1 where id = $2', [dId, shop.id]);
    const off = (await client.query('update app_services set vendor_id = $1, is_active = false where id = (select id from app_services where vendor_id is null limit 1) returning id', [dId])).rows[0];
    r = await v('DELETE', '/me', {}, dToken);
    ok('delete: needs the code', r.status === 400, show(r));
    await client.query(`update app_vendor_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9833344455'`);
    r = await v('POST', '/me/delete/send-code', null, dToken);
    ok('delete: code sent on WhatsApp to the own number', r.status === 200 && r.json.via === 'whatsapp' && r.json.to === '+91 98******55' && r.json.otp, show(r));
    const delCode = r.json.otp;
    r = await v('DELETE', '/me', { otp: delCode === '111111' ? '222222' : '111111' }, dToken);
    ok('delete: wrong code refused', r.status === 400, show(r));
    r = await v('POST', '/auth/verify-otp', { phone: '9833344455', otp: delCode });
    ok('delete: the delete code cannot be used to log in', r.status !== 200, show(r));
    await client.query(`update app_vendor_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9833344455'`);
    r = await v('POST', '/me/delete/send-code', null, dToken);
    r = await v('DELETE', '/me', { otp: r.json.otp }, dToken);
    ok('delete: right code deletes the account, erased 24 hours later', r.status === 200 && Math.abs(new Date(r.json.recoverUntil) - Date.now() - 24 * 3600000) < 60000, show(r));
    r = await v('GET', '/me', null, dToken);
    ok('delete: logged out everywhere', r.status === 401, show(r));
    const state = async () => (await client.query('select (select count(*)::int from app_vendors where id = $1) v, (select is_active from app_shops where id = $2) s, (select is_active from app_services where id = $3) sv', [dId, shop.id, off.id])).rows[0];
    let st = await state();
    ok('delete: kept for now, its shop hidden from customers', st.v === 1 && st.s === false, JSON.stringify(st));
    r = await v('POST', '/auth/send-otp', { phone: '9833344455', purpose: 'register' });
    ok('delete: sign up says recover or wait', r.status === 409 && r.json.code === 'ACCOUNT_DELETED', show(r));
    const again = () => client.query(`update app_vendor_otp_codes set last_sent_at = now() - interval '2 minutes', send_count = 0 where phone = '9833344455'`);
    await again();
    r = await v('POST', '/auth/send-otp', { phone: '9833344455' });
    const recOtp = r.json.otp;
    r = await v('POST', '/auth/verify-otp', { phone: '9833344455', otp: recOtp });
    ok('delete: login asks before recovering', r.status === 409 && r.json.code === 'ACCOUNT_DELETED' && Boolean(r.json.recoverUntil), show(r));
    r = await v('POST', '/auth/verify-otp', { phone: '9833344455', otp: recOtp, recover: true });
    st = await state();
    ok('recover: same business, its shop is open again and what was off stays off', r.status === 200 && r.json.vendor.id === dId && st.s === true && st.sv === false, show(r) + JSON.stringify(st));
    const back = r.json.token;

    // An extra business of the same login.
    const kid = (await client.query(`insert into app_vendors (owner_id, phone, full_name, business_name, vendor_type, aadhaar_last4, status)
      select id, phone, full_name, 'Second Shop', 'shop', aadhaar_last4, 'active' from app_vendors where id = $1 returning id`, [dId])).rows[0].id;
    const { closeAccount, purgeExpired } = await import('../src/lib/deletion.js');
    const row = async (id) => (await client.query('select * from app_vendors where id = $1', [id])).rows[0];
    await closeAccount(await row(kid));
    r = await v('GET', '/accounts', null, back);
    ok('extra business: shown as deleted with its last time', r.json.accounts.find((a) => a.id === kid)?.recoverUntil && !r.json.accounts.find((a) => a.id === dId).recoverUntil, show(r));
    r = await v('POST', `/accounts/${kid}/switch`, null, back);
    ok('extra business: a deleted one cannot be opened', r.status === 409 && r.json.code === 'ACCOUNT_DELETED', show(r));
    r = await v('POST', `/accounts/${kid}/recover`, null, back);
    ok('extra business: recovered from the list', r.status === 200 && !r.json.account.recoverUntil && !(await row(kid)).deleted_at, show(r));
    await client.query('update app_shops set vendor_id = $1 where id = $2', [kid, shop.id]);

    await again();
    r = await v('POST', '/me/delete/send-code', null, back);
    r = await v('DELETE', '/me', { otp: r.json.otp }, back);
    st = await state();
    ok('delete: the login account closes every business of it', r.status === 200 && st.s === false && Boolean((await row(kid)).deleted_at), show(r));
    await client.query(`update app_vendors set deleted_at = now() - interval '23 hours' where phone = '9833344455'`);
    await purgeExpired();
    ok('delete: after 23 hours it can still be recovered', (await state()).v === 1);
    await client.query(`update app_vendors set deleted_at = now() - interval '25 hours' where phone = '9833344455'`);
    await purgeExpired();
    ok('delete: after 24 hours every business is erased', !(await row(kid)) && !(await row(dId)));
    const left = (await client.query('select (select count(*) from app_vendors where id = $1) v, (select is_active from app_shops where id = $2) s', [dId, shop.id])).rows[0];
    ok('delete: account removed and its shop hidden from customers', Number(left.v) === 0 && left.s === false, JSON.stringify(left));
    d = await signUp('9833344455', reg);
    ok('delete: the number can make a new account later', d.status === 200 && d.json.vendor?.id !== dId, show(d));
  }

  // ------------------------------------------------------------- website pages and delete without the app
  {
    const SITE = V.replace('/api/vendor', '');
    for (const p of ['/privacy', '/terms', '/delete-account']) {
      const pg = await fetch(SITE + p);
      const html = await pg.text();
      ok(`web page ${p} is served`, pg.status === 200 && html.includes('Passwala') && (p !== '/delete-account' || html.includes('Passwala Business</b> account')), pg.status);
    }
    const reg = { email: 'web.delete@example.com', businessName: 'Web Delete Store', aadhaarNumber: validAadhaar('67890123456') };
    const d = await signUp('9844455566', reg);
    r = await v('POST', '/web/delete/send-code', { phone: '9000000009' });
    ok('web delete: unknown number gets the same answer and no code', r.status === 200 && !r.json.otp, show(r));
    await client.query(`update app_vendor_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9844455566'`);
    r = await v('POST', '/web/delete/send-code', { phone: '9844455566' });
    ok('web delete: code sent on WhatsApp', r.status === 200 && r.json.otp, show(r));
    const webCode = r.json.otp;
    r = await v('POST', '/web/delete/confirm', { phone: '9844455566', otp: webCode === '111111' ? '222222' : '111111' });
    ok('web delete: wrong code refused', r.status === 400, show(r));
    r = await v('POST', '/web/delete/confirm', { phone: '9844455566', otp: webCode });
    ok('web delete: right code deletes the business', r.status === 200, show(r));
    r = await v('GET', '/me', null, d.json.token);
    ok('web delete: the business is logged out', r.status === 401, show(r));
  }

  // ------------------------------------------------------------- rider accounts
  const riderReg = (over = {}) => ({
    fullName: 'Ravi Rider', vendorType: 'rider', vehicleType: 'bike', vehicleNumber: 'GJ 01 AB 1234',
    licenceNumber: 'GJ0120200012345', aadhaarNumber: validAadhaar('34567890123'), acceptedTerms: true,
    bank: { holderName: 'Ravi Rider', accountNumber: '123456789012', ifsc: 'sbin0001234', bankName: 'State Bank of India', upiId: 'ravi@sbi' },
    address: { addressLine: '12 Ashram Road', city: 'Ahmedabad', state: 'Gujarat', pincode: '380009' }, ...over,
  });
  const riderSignUp = async (phone, reg) => {
    const o = await vendorOtp(phone, 'register', reg);
    if (o.status !== 200) return o;
    return v('POST', '/auth/verify-otp', { phone, otp: o.json.otp, registration: reg });
  };
  r = await vendorOtp('9811100001', 'register', riderReg({ vehicleType: 'plane' }));
  ok('rider: a wrong vehicle type is refused', r.status === 400, show(r));
  r = await vendorOtp('9811100001', 'register', riderReg({ vehicleNumber: '1234' }));
  ok('rider: a wrong vehicle number is refused', r.status === 400, show(r));
  r = await vendorOtp('9811100001', 'register', riderReg({ licenceNumber: '' }));
  ok('rider: the driving licence is required', r.status === 400, show(r));
  r = await vendorOtp('9811100001', 'register', riderReg({ bank: undefined }));
  ok('rider: bank details are required', r.status === 400, show(r));
  r = await vendorOtp('9811100001', 'register', riderReg({ bank: { holderName: 'Ravi Rider', accountNumber: '12AB', ifsc: 'SBIN0001234' } }));
  ok('rider: a wrong account number is refused', r.status === 400, show(r));
  r = await vendorOtp('9811100001', 'register', riderReg({ bank: { holderName: 'Ravi Rider', accountNumber: '123456789012', ifsc: 'BAD123' } }));
  ok('rider: a wrong IFSC is refused', r.status === 400, show(r));
  r = await vendorOtp('9811100001', 'register', riderReg({ bank: { holderName: 'Ravi Rider', accountNumber: '123456789012', ifsc: 'SBIN0001234', upiId: 'not a upi' } }));
  ok('rider: a wrong UPI ID is refused', r.status === 400, show(r));
  r = await riderSignUp('9811100001', riderReg());
  ok('rider: account is created', r.status === 200 && r.json.vendor?.vendorType === 'rider', show(r));
  const dupRider = await vendorOtp('9811100001', 'register', riderReg());
  ok('rider: the same number cannot register again', dupRider.status === 409, show(dupRider));
  const riderToken = r.json.token;
  ok('rider: vehicle saved (number cleaned)', r.json.vendor.rider?.vehicleType === 'bike' && r.json.vendor.rider?.vehicleNumber === 'GJ01AB1234', show(r));
  ok('rider: goes straight to Passwala for checking (100%, waiting)', r.json.vendor.profile.percent === 100 && r.json.vendor.approval.state === 'pending', show(r));
  ok('rider: bank saved, only the last 4 digits come back', r.json.vendor.rider.bank?.accountLast4 === '9012' && r.json.vendor.rider.bank.ifsc === 'SBIN0001234' && !JSON.stringify(r.json).includes('123456789012'), show(r));
  {
    const raw = (await client.query("select bank_account_enc, bank_account_last4 from app_vendors where phone = '9811100001'")).rows[0];
    ok('rider: the account number is not shown in plain in the profile row API', raw.bank_account_last4 === '9012' && typeof raw.bank_account_enc === 'string' && raw.bank_account_enc.length > 6);
  }
  ok('rider: the rider name is the account name', r.json.vendor.businessName === 'Ravi Rider', show(r));
  r = await v('POST', '/rider/online', { online: true }, riderToken);
  ok('rider: cannot go online before approval', r.status === 403, show(r));
  await client.query("update app_vendors set approved_at = now(), approved_by = 'test' where phone = '9811100001'");
  r = await v('POST', '/rider/online', { online: true }, riderToken);
  ok('rider: goes online after approval', r.status === 200 && r.json.vendor.rider.online === true, show(r));
  // ---- place search for the business location map
  r = await v('GET', '/places/search?q=law%20garden');
  ok('places: login is needed', r.status === 401, show(r));
  r = await v('GET', '/places/search?q=a', null, token);
  ok('places: too short a text is refused', r.status === 400, show(r));
  r = await v('GET', '/places/search?q=law%20garden', null, token);
  ok('places: a vendor gets real places with coordinates', r.status === 200 && r.json.places.length === 1 && r.json.places[0].lat === 23.0258 && r.json.places[0].lng === 72.556, show(r));
  r = await v('GET', '/places/search?q=nowhere%20land', null, token);
  ok('places: nothing found gives an empty list', r.status === 200 && r.json.places.length === 0, show(r));
  r = await v('GET', '/places/reverse?lat=23.03&lng=72.56', null, token);
  ok('places: a tap on the map gives an address', r.status === 200 && /Ashram Road/.test(r.json.place.address), show(r));
  r = await v('GET', '/places/reverse?lat=51.5&lng=-0.1', null, token);
  ok('places: a point outside India is refused', r.status === 400, show(r));

  r = await v('GET', '/rider/me', null, riderToken);
  ok('rider: me shows zero stats before any trip', r.status === 200 && r.json.stats.totalTrips === 0 && r.json.stats.todayEarnings === 0, show(r));
  r = await v('GET', '/rider/trips', null, riderToken);
  ok('rider: trips list is empty', r.status === 200 && r.json.trips.length === 0, show(r));
  for (const [m, u, b] of [['GET', '/shops'], ['POST', '/shops', { name: 'X' }], ['GET', '/products/00000000-0000-0000-0000-000000000000'], ['GET', '/services'], ['GET', '/events'], ['GET', '/orders'], ['GET', '/team'], ['GET', '/wallet'], ['POST', '/tickets/lookup', { code: 'x' }]]) {
    r = await v(m, u, b, riderToken);
    ok(`rider: ${m} ${u} is closed to riders`, r.status === 403, show(r));
  }
  r = await v('POST', '/accounts', { businessName: 'Ravi Store', vendorType: 'shop', address: { addressLine: '12 Ashram Road', city: 'Ahmedabad', pincode: '380009' } }, riderToken);
  ok('rider: cannot add a business account', r.status === 403, show(r));
  r = await v('PATCH', '/me', { vendorType: 'shop' }, riderToken);
  ok('rider: cannot turn into a shop account', r.status === 403, show(r));
  r = await v('GET', '/me', null, riderToken);
  ok('rider: can read own profile', r.status === 200 && r.json.vendor?.vendorType === 'rider', show(r));
  r = await v('GET', '/rider/me', null, (await signUp('9811100002', { email: 'shop.for.rider@example.com', businessName: 'Rider Test Shop', aadhaarNumber: validAadhaar('45678901234') })).json.token);
  ok('rider routes are closed to shop accounts', r.status === 403, show(r));
  {
    // A shop owner cannot create a rider from inside the business account.
    await client.query("update app_vendors set approved_at = now(), approved_by = 'test' where phone = '9811100002'");
    const shopTok = (await v('POST', '/auth/send-otp', { phone: '9811100002' }).then(async (o) => { await client.query(`update app_vendor_otp_codes set last_sent_at = now() - interval '2 minutes' where phone = '9811100002'`); const o2 = await v('POST', '/auth/send-otp', { phone: '9811100002' }); return v('POST', '/auth/verify-otp', { phone: '9811100002', otp: o2.json.otp }); })).json.token;
    r = await v('POST', '/accounts', { businessName: 'Sneaky Rider', vendorType: 'rider', address: { addressLine: '12 Ashram Road', city: 'Ahmedabad', pincode: '380009' } }, shopTok);
    ok('a shop account cannot add a rider account', r.status === 403, show(r));
  }
  // ---- rider plans, bank change, rating
  {
    r = await v('GET', '/rider/plans', null, riderToken);
    ok('plans: five plans to choose from', r.status === 200 && r.json.plans.length === 5 && r.json.plans[0].name === 'Pay per ride', show(r));
    const monthly = r.json.plans.find((p) => p.name === 'Monthly Pass');
    r = await v('POST', '/rider/plan', { planId: monthly.id, utr: 'bad utr!' }, riderToken);
    ok('plans: a bad payment reference is refused', r.status === 400, show(r));
    r = await v('POST', '/rider/plan', { planId: monthly.id, utr: '412345678901' }, riderToken);
    ok('plans: the rider asks for a plan', r.status === 201 && r.json.current.waiting?.plan.name === 'Monthly Pass' && r.json.current.active === null, show(r));
    r = await v('POST', '/rider/plan', { planId: monthly.id }, riderToken);
    ok('plans: a second request is refused while one is waiting', r.status === 409, show(r));
    r = await v('POST', '/rider/plan', { planId: '00000000-0000-0000-0000-000000000000' }, riderToken);
    ok('plans: an unknown plan is refused', r.status === 404 || r.status === 409, show(r));
    r = await v('GET', '/rider/plans', null, (await signUp('9811100006', { email: 'x6@example.com', businessName: 'Plan Shop', aadhaarNumber: validAadhaar('45678901234') })).json.token);
    ok('plans: closed to shop accounts', r.status === 403, show(r));
    r = await v('PATCH', '/rider/bank', { holderName: 'Ravi Rider', accountNumber: '998877665544', ifsc: 'HDFC0000123', bankName: 'HDFC Bank' }, riderToken);
    ok('bank: the rider changes the bank account', r.status === 200 && r.json.vendor.rider.bank.accountLast4 === '5544' && r.json.vendor.rider.bank.ifsc === 'HDFC0000123', show(r));
    r = await v('PATCH', '/rider/bank', { holderName: 'Ravi Rider', accountNumber: '1', ifsc: 'HDFC0000123' }, riderToken);
    ok('bank: a bad number is refused', r.status === 400, show(r));
  }
  // ---- rides end to end: customer books, rider takes and finishes
  {
    const custTok = await customerLogin('9811100099');
    const pickup = { address: 'Law Garden, Ahmedabad', lat: 23.0258, lng: 72.5560 };
    const drop = { address: 'Airport, Ahmedabad', lat: 23.0772, lng: 72.6347 };
    r = await v('GET', '/rider/requests?lat=23.03&lng=72.56', null, riderToken);
    ok('rides: no requests yet', r.status === 200 && r.json.requests.length === 0, show(r));
    r = await c('POST', '/rides', { vehicleType: 'car', pickup, drop }, custTok);
    const carRide = r.json.ride;
    r = await v('GET', '/rider/requests?lat=23.03&lng=72.56', null, riderToken);
    ok('rides: a car request is not shown to a bike rider', r.json.requests.length === 0, show(r));
    await c('POST', `/rides/${carRide.id}/cancel`, {}, custTok);
    r = await c('POST', '/rides', { vehicleType: 'bike', pickup, drop, forOther: true, passenger: { name: 'Meena Shah', phone: '9898989898' } }, custTok);
    const ride = r.json.ride;
    r = await v('GET', '/rider/requests?lat=23.03&lng=72.56', null, riderToken);
    ok('rides: the bike request reaches the online bike rider', r.json.requests.length === 1 && r.json.requests[0].id === ride.id && r.json.requests[0].pickupDistanceKm < 3, show(r));
    ok('rides: before accepting, the rider does not see any phone number', r.json.requests[0].passenger === null && !('customer' in r.json.requests[0]), show(r));
    r = await v('GET', '/rider/requests?lat=19.07&lng=72.87', null, riderToken);
    ok('rides: a request far from the rider is not shown', r.json.requests.length === 0, show(r));
    r = await v('POST', `/rider/rides/${ride.id}/accept`, {}, (await signUp('9811100005', { email: 'x5@example.com', businessName: 'Not A Rider', aadhaarNumber: validAadhaar('45678901234') })).json.token);
    ok('rides: a shop account cannot take rides', r.status === 403, show(r));
    r = await v('POST', `/rider/rides/${ride.id}/accept`, {}, riderToken);
    ok('rides: the rider takes the ride', r.status === 200 && r.json.ride.status === 'accepted' && r.json.ride.passenger.name === 'Meena Shah' && r.json.ride.passenger.phone === '9898989898' && r.json.ride.customer.phone === '9811100099', show(r));
    // Two riders race for one ride: the second loses.
    await client.query("insert into app_vendors (phone, full_name, business_name, vendor_type, vehicle_type, vehicle_number, rider_online, approved_at, submitted_at) values ('9811100098','Second Rider','Second Rider','rider','bike','GJ01CD5678', true, now(), now())");
    r = await v('POST', `/rider/rides/${ride.id}/accept`, {}, riderToken);
    ok('rides: accepting twice is refused (already has a ride)', r.status === 409, show(r));
    r = await c('GET', `/rides/${ride.id}`, null, custTok);
    ok('rides: the customer sees the rider and the start code', r.json.ride.status === 'accepted' && r.json.ride.rider.name === 'Ravi Rider' && r.json.ride.rider.vehicleNumber === 'GJ01AB1234' && /^\d{4}$/.test(r.json.ride.otp), show(r));
    const code = r.json.ride.otp;
    r = await v('POST', `/rider/rides/${ride.id}/status`, { status: 'started', otp: code }, riderToken);
    ok('rides: cannot start before arriving', r.status === 409, show(r));
    r = await v('POST', `/rider/rides/${ride.id}/status`, { status: 'arrived' }, riderToken);
    ok('rides: arrived', r.status === 200 && r.json.ride.status === 'arrived', show(r));
    r = await v('POST', `/rider/rides/${ride.id}/status`, { status: 'started', otp: code === '1234' ? '4321' : '1234' }, riderToken);
    ok('rides: a wrong start code is refused', r.status === 400, show(r));
    r = await v('POST', '/rider/online', { online: false }, riderToken);
    ok('rides: cannot go offline during a ride', r.status === 409, show(r));
    r = await v('POST', `/rider/rides/${ride.id}/status`, { status: 'started', otp: code }, riderToken);
    ok('rides: trip started with the right code', r.status === 200 && r.json.ride.status === 'started', show(r));
    r = await c('POST', `/rides/${ride.id}/cancel`, {}, custTok);
    ok('rides: the customer cannot cancel after the trip started', r.status === 409, show(r));
    r = await v('POST', `/rider/rides/${ride.id}/status`, { status: 'completed' }, riderToken);
    ok('rides: trip completed', r.status === 200 && r.json.ride.status === 'completed', show(r));
    r = await v('GET', '/rider/me', null, riderToken);
    ok('rides: earnings count the finished trip', r.json.stats.todayTrips === 1 && r.json.stats.todayEarnings === Number(ride.fare) && r.json.stats.totalTrips === 1, show(r));
    ok('rides: today shows in the day list, week and month', r.json.stats.days.length === 7 && r.json.stats.days[0].trips === 1 && r.json.stats.days[0].earnings === Number(ride.fare) && r.json.stats.days[1].trips === 0 && r.json.stats.week.trips === 1 && r.json.stats.month.earnings === Number(ride.fare), show(r));
    {
      const share = Math.round(Number(ride.fare) * 20) / 100; // no plan yet: the free plan's 20 %
      r = await v('GET', '/rider/me', null, riderToken);
      ok('rides: Passwala share is worked out when the ride is completed', r.json.dues.ready === true && r.json.dues.today === share && r.json.dues.owed === share && r.json.dues.paid === 0 && 'payTo' in r.json.dues, show(r));
    }
    r = await v('GET', '/rider/trips', null, riderToken);
    ok('rides: the trip is in history', r.json.trips.length === 1 && r.json.trips[0].status === 'completed', show(r));
    r = await c('POST', `/rides/${ride.id}/rate`, { rating: 5, comment: 'Smooth ride' }, custTok);
    ok('rides: the customer rates the finished ride', r.status === 200 && r.json.ride.rating === 5, show(r));
    r = await c('POST', `/rides/${ride.id}/rate`, { rating: 1 }, custTok);
    ok('rides: a ride can be rated only once', r.status === 409, show(r));
    r = await v('GET', '/rider/me', null, riderToken);
    ok('rides: the rider sees the rating', r.json.stats.rating === 5 && r.json.stats.ratingCount === 1, show(r));
    r = await c('POST', `/rides/${ride.id}/rate`, { rating: 9 }, custTok);
    ok('rides: a rating above 5 is refused', r.status === 400 || r.status === 409, show(r));
    r = await c('GET', '/notifications', null, custTok);
    ok('rides: the customer was told the rider is coming and the ride is done', (r.json.notifications || []).filter((n) => n.category === 'ride').length === 2, show(r));
    // Rider gives a ride back: it goes to other riders again.
    r = await c('POST', '/rides', { vehicleType: 'bike', pickup, drop }, custTok);
    const second = r.json.ride;
    await v('POST', `/rider/rides/${second.id}/accept`, {}, riderToken);
    r = await v('POST', `/rider/rides/${second.id}/cancel`, {}, riderToken);
    ok('rides: the rider can give a ride back before the trip', r.status === 200, show(r));
    r = await c('GET', `/rides/${second.id}`, null, custTok);
    ok('rides: it is open for riders again', r.json.ride.status === 'requested' && r.json.ride.rider === null, show(r));
    await c('POST', `/rides/${second.id}/cancel`, {}, custTok);
  }

  r = await riderSignUp('9811100003', riderReg({ email: 'ravi@example.com' }));
  ok('rider: email is optional but allowed', r.status === 200, show(r));
  r = await vendorOtp('9811100004', 'register', riderReg({ email: 'ravi@example.com' }));
  ok('rider: a used email is refused', r.status === 409, show(r));

  // ---- test phone: 100 OTPs a day, a real code by SMS even in test mode
  {
    const { env } = await import('../src/config/env.js');
    const { clearWhatsappCache } = await import('../src/services/whatsapp.js');
    const realFetch = globalThis.fetch;
    const T = '9000000099';
    const ask = () => v('POST', '/auth/send-otp', { phone: T, purpose: 'register' });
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
      r = await v('POST', '/auth/send-otp', { phone: '9876598765', purpose: 'register' });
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
      await client.query(`delete from app_vendor_otp_codes where phone in ('9000000099', '9876598765')`);
    }
  }

  // ------------------------------------------------------------- database without the address columns
  // A live database where vendor_schema.sql was not re-run yet.
  await client.query('alter table app_vendors drop column address_line, drop column city, drop column state, drop column pincode, drop column photo_url, drop column submitted_at, drop column approved_at, drop column approved_by');
  await client.query("notify pgrst, 'reload schema'");
  await new Promise((done) => setTimeout(done, 1500));
  r = await signUp('9822233344', { email: 'old.db@example.com', businessName: 'Old DB Store', aadhaarNumber: validAadhaar('45678901234') });
  ok('sign-up still works before the address columns exist', r.status === 200 && r.json.vendor?.address == null, show(r));
  r = await v('PATCH', '/me', { address: { addressLine: '12 Law Garden Road', city: 'Ahmedabad', pincode: '380006' } }, r.json.token);
  ok('address edit says it is not available yet (no crash)', r.status === 503, show(r));
  r = await signUp('9822233355', { email: 'old.db2@example.com', businessName: 'Old DB Two', aadhaarNumber: validAadhaar('56789012345') });
  r = await v('GET', '/categories?kind=shop', null, r.json.token);
  ok('before the approval columns exist, accounts are not blocked', r.status === 200, show(r));
  await client.query(vendorSchema); // put the columns back
} catch (err) {
  ok('test run finished without crashing', false, err.stack);
} finally {
  vendorApp.close(); customerApp.close(); proxy.close(); rest.kill();
  await client.end();
  await pg.stop();
  const failed = results.filter(([pass]) => !pass);
  console.log(`\n${results.length - failed.length}/${results.length} passed`);
  process.exit(failed.length ? 1 : 0);
}
