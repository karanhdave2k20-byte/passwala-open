// Builds the web apps and puts them in each backend/public.
//   node build.mjs                  both
//   node build.mjs passwala-main    only the customer app
//   node build.mjs vendor           only the business app
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import zlib from 'zlib';
import { fileURLToPath } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const APPS = ['passwala-main', 'vendor'];
const asked = process.argv.slice(2);
if (asked.some((a) => !APPS.includes(a))) {
  console.error(`Use: node build.mjs [${APPS.join('|')}]`);
  process.exit(1);
}

for (const app of asked.length ? asked : APPS) {
  const dir = path.join(HERE, app);
  // Everything is served from our own address, nothing from Google's servers.
  const r = spawnSync('flutter build web --release --no-web-resources-cdn --no-wasm-dry-run', { cwd: dir, stdio: 'inherit', shell: true });
  if (r.status !== 0) process.exit(r.status ?? 1);

  const from = path.join(dir, 'build', 'web');
  const to = path.join(dir, 'backend', 'public');
  fs.rmSync(to, { recursive: true, force: true });
  fs.cpSync(from, to, {
    recursive: true,
    // Not used by this kind of build.
    filter: (f) => !/skwasm|wimp|\.symbols$|\.last_build_id$|experimental_webparagraph/.test(path.basename(f)),
  });

  let before = 0, after = 0;
  for (const name of fs.readdirSync(to, { recursive: true })) {
    const file = path.join(to, String(name));
    if (!fs.statSync(file).isFile()) continue;
    const bytes = fs.readFileSync(file);
    before += bytes.length;
    let size = bytes.length;
    if (bytes.length > 1024 && /\.(js|mjs|wasm|json|html|ttf|otf|frag|bin|svg)$|NOTICES$/.test(file)) {
      const br = zlib.brotliCompressSync(bytes, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 10, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: bytes.length } });
      if (br.length < bytes.length * 0.9) {
        fs.writeFileSync(`${file}.br`, br);
        size = br.length;
      }
    }
    after += size;
  }
  const mb = (n) => (n / 1048576).toFixed(1);
  console.log(`✅ ${app}: ${to} (${mb(before)} MB, sent as ${mb(after)} MB)`);
}
