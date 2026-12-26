// The web app: the files in public/ (made by webapp/build.mjs), sent from the
// same address as the API. Without them this server is only the API.
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import express from 'express';

const PUBLIC = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'public');
export const hasWebApp = fs.existsSync(path.join(PUBLIC, 'index.html'));

// The names of these files stay the same after an update: the browser must ask
// each time if they changed (the answer is a short "no" when they did not).
const ASK_EACH_TIME = /(^|\/)(index\.html|manifest\.json|version\.json|[^/]*\.js|AssetManifest[^/]*|FontManifest\.json)$/;

const router = express.Router();

if (hasWebApp) {
  // The build leaves a smaller copy (.br) next to large files.
  const packed = new Set(
    fs.readdirSync(PUBLIC, { recursive: true }).map((f) => `/${String(f).replaceAll('\\', '/')}`).filter((f) => f.endsWith('.br')),
  );

  router.use((req, res, next) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') return next();
    const file = req.path === '/' ? '/index.html' : req.path;
    if (packed.has(`${file}.br`)) {
      res.vary('Accept-Encoding');
      if (req.acceptsEncodings('br')) {
        res.locals.webFile = file;
        req.url = `${file}.br`;
      }
    }
    next();
  });

  router.use(express.static(PUBLIC, {
    index: 'index.html',
    redirect: false,
    setHeaders(res, full) {
      const br = res.locals.webFile && full.endsWith('.br');
      const name = (br ? full.slice(0, -3) : full).replaceAll('\\', '/');
      if (br) {
        res.type(path.extname(name));
        res.set('Content-Encoding', 'br');
      }
      res.set({
        'Cache-Control': ASK_EACH_TIME.test(name) ? 'no-cache' : 'public, max-age=86400',
        // The map pictures (OpenStreetMap) are refused without the site's address.
        'Referrer-Policy': 'strict-origin-when-cross-origin',
        'Content-Security-Policy': "frame-ancestors 'none'; base-uri 'self'; object-src 'none'",
        'Permissions-Policy': 'camera=(self), geolocation=(self), microphone=()',
      });
    },
  }));
}

export default router;
