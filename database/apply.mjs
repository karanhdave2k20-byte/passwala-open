// Runs the Passwala database files against your Neon database.
// No pasting into the SQL editor: this reads the files and runs them.
//
//   cd "passwala apk"
//   set DATABASE_URL=postgresql://...your Neon connection string...   (Windows cmd)
//   $env:DATABASE_URL="postgresql://..."                              (PowerShell)
//   node database/apply.mjs                run all three files (main, vendor, admin)
//   node database/apply.mjs main           only main_database.sql
//   node database/apply.mjs vendor admin   only those
//
// Every file is safe to run again: nothing is dropped, existing data stays.
// The connection string is read from the environment only and is never saved.
import fs from 'fs';
import path from 'path';
import { createRequire } from 'module';
import { fileURLToPath } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(HERE, '..', 'passwala', 'backend', 'package.json'));
const pg = require('pg');

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('DATABASE_URL is not set. Set it to your Neon connection string first (see the top of this file).');
  process.exit(1);
}

const ORDER = ['main', 'vendor', 'admin'];
const wanted = process.argv.slice(2).filter(Boolean);
const bad = wanted.filter((w) => !ORDER.includes(w));
if (bad.length) {
  console.error(`Unknown: ${bad.join(', ')}. Use: ${ORDER.join(', ')}`);
  process.exit(1);
}
const todo = ORDER.filter((n) => !wanted.length || wanted.includes(n));

const ssl = process.env.DATABASE_SSL === 'false' ? false : { rejectUnauthorized: false };
const client = new pg.Client({ connectionString: url, ssl });
await client.connect();
let failed = false;
try {
  for (const name of todo) {
    const file = path.join(HERE, `${name}_database.sql`);
    const sql = fs.readFileSync(file, 'utf8');
    process.stdout.write(`${name}_database.sql ... `);
    try {
      await client.query('begin');
      await client.query(sql);
      await client.query('commit');
      console.log('OK');
    } catch (e) {
      await client.query('rollback').catch(() => {});
      failed = true;
      console.log('FAILED (nothing from this file was saved)');
      console.error(`  ${e.message}${e.position ? ` (at character ${e.position})` : ''}`);
      break;
    }
  }
  if (!failed) {
    const r = await client.query(
      `select
         to_regclass('public.app_rides') is not null as rides,
         to_regclass('public.app_rider_plans') is not null as rider_plans,
         (select count(*) from public.app_rider_plans) as plans`
    ).catch(() => null);
    if (r) console.log('Check:', r.rows[0]);
  }
} finally {
  await client.end();
}
process.exit(failed ? 1 : 0);
