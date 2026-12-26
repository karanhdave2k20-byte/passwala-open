// Starts the Passwala Business (vendor) API.
import { env } from './config/env.js';
import { createApp } from './app.js';
import { startApprovalTimer } from './lib/auto-approval.js';
import { startPurgeTimer } from './lib/deletion.js';

const server = createApp().listen(env.port, '0.0.0.0', () => {
  console.log(`✅ Passwala Business API on http://localhost:${env.port}/api/vendor/health`);
});

// The phone apps' server does these jobs already, on the same database. Set
// RUN_TIMERS=true only when this is the one server that runs.
if (process.env.RUN_TIMERS === 'true') {
  startPurgeTimer(); // erases accounts deleted more than 24 hours ago
  startApprovalTimer(); // opens accounts that waited 30 minutes and tells them
}

// Finish open requests before exiting (Render sends SIGTERM on deploy).
for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => server.close(() => process.exit(0)));
}
