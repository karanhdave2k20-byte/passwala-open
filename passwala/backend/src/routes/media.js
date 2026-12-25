// GET /media/:id?w=480 : photos of shops, services and events, made small.
// The photos are uploaded through the vendor server (table app_media). They are
// served from here so that a customer never waits for that server to wake up,
// and never downloads a full phone photo for a small card.
import express from 'express';
import { db } from '../config/supabase.js';
import { fail, handle } from '../lib/http.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const VENDOR_PHOTO = /^https?:\/\/[^/]+\/api\/vendor\/media\/([0-9a-f-]{36})$/i;
const WIDTHS = [480, 1080]; // only these, so nobody can fill the memory with sizes
const KEEP_BYTES = 40 * 1024 * 1024;

// Without sharp (a host it has no build for) photos are sent as they are.
const sharp = await import('sharp').then((m) => m.default, () => null);
if (sharp) { sharp.cache(false); sharp.concurrency(1); } // small server: little memory
else console.warn('⚠️  sharp is missing: photos are not made smaller.');

const kept = new Map(); // "id:width" → { type, data }, oldest first
let keptBytes = 0;
const making = new Map(); // "id:width" → promise, so a photo is made once
let queue = Promise.resolve(); // one resize at a time

function keep(key, photo) {
  kept.set(key, photo);
  keptBytes += photo.data.length;
  for (const [k, p] of kept) {
    if (keptBytes <= KEEP_BYTES) break;
    kept.delete(k);
    keptBytes -= p.data.length;
  }
}

async function make(id, width) {
  const r = await db.pool.query('select content_type, data from app_media where id = $1', [id]);
  if (!r.rowCount) return null;
  const original = { type: r.rows[0].content_type, data: r.rows[0].data };
  if (!sharp) return original;
  const job = queue.then(() => sharp(original.data).rotate()
    .resize({ width, withoutEnlargement: true }).webp({ quality: 78 }).toBuffer());
  queue = job.catch(() => {});
  try {
    const data = await job;
    return data.length < original.data.length ? { type: 'image/webp', data } : original;
  } catch (err) {
    console.error('photo resize:', err.message);
    return original;
  }
}

const router = express.Router();

router.get('/media/:id', handle(async (req, res) => {
  if (!db.pool || !UUID.test(req.params.id)) fail(404, 'Photo not found.');
  const id = req.params.id.toLowerCase();
  const width = Number(req.query.w) > 0 && Number(req.query.w) <= WIDTHS[0] ? WIDTHS[0] : WIDTHS[1];
  const key = `${id}:${width}`;
  let photo = kept.get(key);
  if (photo) {
    kept.delete(key); // used now: moves to the end of the line
    kept.set(key, photo);
  } else {
    if (!making.has(key)) {
      making.set(key, make(id, width)
        .then((p) => { if (p) keep(key, p); return p; })
        .finally(() => making.delete(key)));
    }
    photo = await making.get(key);
  }
  if (!photo) fail(404, 'Photo not found.');
  res.set({
    'Content-Type': photo.type,
    'Cache-Control': 'public, max-age=31536000, immutable', // a new photo gets a new id
    'Cross-Origin-Resource-Policy': 'cross-origin',
  });
  res.send(photo.data);
}));

/**
 * For app.set('json replacer'): every vendor photo address in an answer points
 * to this server, so older app versions get the small photos too.
 */
export function photoReplacer(base) {
  if (!base || !db?.pool) return undefined;
  return (key, value) => {
    const m = typeof value === 'string' && value.length < 200 && VENDOR_PHOTO.exec(value);
    return m ? `${base}/api/app/media/${m[1]}` : value;
  };
}

export default router;
