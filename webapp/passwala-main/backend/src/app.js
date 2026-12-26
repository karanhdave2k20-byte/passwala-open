// Builds the Express app (no listening here, so tests can reuse it).
import './config/env.js';
import express from 'express';
import { securityHeaders } from './middleware/security.js';
import { errorHandler, notFound } from './middleware/errors.js';
import api from './routes/index.js';
import pages from './routes/pages.js';
import web from './web.js';
import share from './routes/share.js';
import { photoReplacer } from './routes/media.js';
import { env } from './config/env.js';

export function createApp() {
  const app = express();
  app.disable('x-powered-by');
  // Behind one proxy (Render), so the real client IP is used for rate limits.
  app.set('trust proxy', 1);
  app.set('json replacer', photoReplacer(env.publicBaseUrl));

  app.use(securityHeaders);
  // The raw bytes are kept for webhooks: their signature is over the exact body.
  app.use(express.json({ limit: '100kb', verify: (req, res, buf) => { req.rawBody = buf; } }));

  app.use('/api/app', api);

  app.use(pages); // /privacy, /terms, /delete-account (Play Store links)
app.use(share); // /e/<event id> shared links + /.well-known/assetlinks.json
  app.use(web); // the web app itself
  app.get('/', (req, res) => res.json({ name: 'Passwala App API', status: 'online' }));
  app.use(notFound);
  app.use(errorHandler);
  return app;
}
