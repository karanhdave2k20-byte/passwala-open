// Runs both web apps on this PC with their own test database (folder .local).
// No real data, no real messages, no real money. Stop with Ctrl+C.
//   node run.mjs
import { spawn } from 'child_process';
import fs from 'fs';
import path from 'path';
import { fileURLToPath, pathToFileURL } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const DATA = path.join(HERE, '.local', 'db');
const PG_PORT = 54360;
const { default: EmbeddedPostgres } = await import(
  pathToFileURL(path.join(HERE, 'vendor/backend/node_modules/embedded-postgres/dist/index.js')).href);

const first = !fs.existsSync(path.join(DATA, 'PG_VERSION'));
const pg = new EmbeddedPostgres({
  databaseDir: DATA, user: 'postgres', password: 'pw', port: PG_PORT, persistent: true,
  initdbFlags: ['--encoding=UTF8', '--locale=C'], onLog() {},
  postgresFlags: ['-c', 'listen_addresses=127.0.0.1'],
});
if (first) await pg.initialise();
await pg.start();
if (first) await pg.createDatabase('app');
const db = pg.getPgClient('app');
await db.connect();
for (const n of ['main', 'vendor', 'admin']) await db.query(fs.readFileSync(path.join(HERE, '..', 'database', `${n}_database.sql`), 'utf8'));
if (first) await db.query(fs.readFileSync(path.join(HERE, 'passwala-main/backend/test/sql/test_seed.sql'), 'utf8'));
await db.end();

const servers = [['passwala-main', 5050], ['vendor', 5070]].map(([app, port]) => {
  const child = spawn(process.execPath, ['src/server.js'], {
    cwd: path.join(HERE, app, 'backend'), stdio: 'inherit',
    env: {
      ...process.env, PORT: String(port), NODE_ENV: 'development',
      DATABASE_URL: `postgres://postgres:pw@127.0.0.1:${PG_PORT}/app`, DATABASE_SSL: 'false',
      SUPABASE_URL: '', SUPABASE_SECRET_KEY: '',
      JWT_SECRET: 'only-for-this-pc-only-for-this-pc-only-for-this-pc',
      BANK_DATA_KEY: 'only-for-this-pc-only-for-this-pc-only-for-this-pc',
      WHATSAPP_PROVIDER: 'mock', OTP_TEST_MODE: 'true', OTP_TEST_CODE: '123456', EMAIL_CODES_VIA: 'server', SMTP_HOST: '', BREVO_API_KEY: '',
      PAYMENTS_SANDBOX: 'true', RUN_TIMERS: 'true', VENDOR_AUTO_APPROVE_MINUTES: '1',
    },
  });
  child.on('exit', (code) => { console.log(`${app} stopped (${code})`); stop(); });
  return child;
});

let stopping = false;
async function stop() {
  if (stopping) return;
  stopping = true;
  servers.forEach((s) => s.kill());
  await pg.stop().catch(() => {});
  process.exit(0);
}
process.on('SIGINT', stop);
process.on('SIGTERM', stop);

console.log('\nPasswala:          http://localhost:5050\nPasswala Business: http://localhost:5070\nLogin code (OTP):  123456\n');
