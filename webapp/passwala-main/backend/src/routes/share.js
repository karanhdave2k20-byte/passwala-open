// Shared links: https://<server>/e/<event id> opens the event in the Passwala
// app (Android App Links, verified by /.well-known/assetlinks.json). Without
// the app, the page shows the event with an "Open in app" button and a Play
// Store link; chat apps show its poster and title in the link preview.
import express from 'express';
import { db } from '../config/supabase.js';
import { isUuid } from '../lib/validate.js';
import { hasWebApp } from '../web.js';

const PACKAGE = 'com.passwala.passwala';
const PLAY = `https://play.google.com/store/apps/details?id=${PACKAGE}`;
// SHA-256 of the app signing certificate(s). The upload key is built in; add
// the Play App Signing key (Play Console → App integrity) in
// ANDROID_CERT_SHA256 (comma separated) once the app is on Play.
const CERTS = [
  '82:1B:E2:E8:A6:EF:F1:7E:8C:5E:13:70:7A:4D:6D:03:7F:B7:D5:47:45:95:3A:78:1B:D3:66:56:82:00:D7:93',
  ...String(process.env.ANDROID_CERT_SHA256 || '').split(',').map((s) => s.trim()).filter(Boolean),
];

const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
}[c]));

const router = express.Router();

router.get('/.well-known/assetlinks.json', (req, res) => {
  res.set('Cache-Control', 'public, max-age=3600');
  res.json([{
    relation: ['delegate_permission/common.handle_all_urls'],
    target: { namespace: 'android_app', package_name: PACKAGE, sha256_cert_fingerprints: [...new Set(CERTS)] },
  }]);
});

router.get('/e/:id', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    let event = null;
    if (isUuid(id) && db) {
      const { data } = await db.from('app_events')
        .select('id, title, description, cover_image_url, venue, city, starts_at, is_active')
        .eq('id', id).maybeSingle();
      if (data?.is_active) event = data;
    }
    const base = `${req.protocol}://${req.get('host')}`;
    const title = event ? event.title : 'Event on Passwala';
    const when = event?.starts_at
      ? new Date(event.starts_at).toLocaleString('en-IN', {
        timeZone: 'Asia/Kolkata', weekday: 'short', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit',
      })
      : '';
    const where = [event?.venue, event?.city].filter(Boolean).join(', ');
    const desc = event ? [when, where].filter(Boolean).join(' · ') : 'This event is no longer available.';
    const image = /^https:\/\//.test(event?.cover_image_url || '') ? event.cover_image_url : '';
    // Opens the app (custom scheme); falls back to the Play Store.
    const intent = `intent://event/${encodeURIComponent(id)}#Intent;scheme=passwala;package=${PACKAGE};`
      + `S.browser_fallback_url=${encodeURIComponent(PLAY)};end`;

    res.set({
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'public, max-age=300',
      'Content-Security-Policy': "default-src 'none'; img-src https: data:; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'",
    });
    res.send(`<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(title)} · Passwala</title>
<meta name="description" content="${esc(desc)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Passwala">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(desc)}">
<meta property="og:url" content="${esc(`${base}/e/${id}`)}">
${image ? `<meta property="og:image" content="${esc(image)}"><meta name="twitter:card" content="summary_large_image">` : ''}
<style>
body{margin:0;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:#F8F9FA;color:#171717}
.card{max-width:440px;margin:24px auto;background:#fff;border-radius:24px;overflow:hidden;border:1px solid #E5E5E5}
.poster{width:100%;aspect-ratio:16/10;object-fit:cover;background:linear-gradient(135deg,#FF8A24,#E55800)}
.body{padding:20px}
.brand{color:#FF6B00;font-weight:800;letter-spacing:.5px;font-size:13px}
h1{font-size:22px;margin:6px 0}
p{color:#777;margin:4px 0 0}
.btn{display:block;text-align:center;margin-top:18px;padding:14px;border-radius:14px;background:#FF6B00;color:#fff;font-weight:700;text-decoration:none}
.alt{display:block;text-align:center;margin-top:10px;color:#FF6B00;font-weight:600;text-decoration:none;font-size:14px}
</style></head><body><div class="card">
${image ? `<img class="poster" src="${esc(image)}" alt="">` : '<div class="poster"></div>'}
<div class="body"><div class="brand">PASSWALA EVENTS</div>
<h1>${esc(title)}</h1><p>${esc(desc)}</p>
${event && hasWebApp ? `<a class="btn" href="/?event=${encodeURIComponent(id)}">Open here</a>` : ''}
${event ? `<a class="btn" href="${esc(intent)}">Open in the Passwala app</a>` : ''}
<a class="alt" href="${esc(PLAY)}">Get the Passwala app</a>
</div></div></body></html>`);
  } catch (err) {
    next(err);
  }
});

export default router;
