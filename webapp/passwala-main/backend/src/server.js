// Starts the Passwala App API.
import { env } from './config/env.js';
import { createApp } from './app.js';
import { startPurgeTimer } from './lib/deletion.js';
import { startFulfilTimer } from './payments/fulfil.js';
import { startPastEventsTimer } from './lib/past-events.js';

const server = createApp().listen(env.port, '0.0.0.0', () => {
  console.log(`✅ Passwala App API on http://localhost:${env.port}/api/app/health`);
});

// The phone apps' server does these jobs already, on the same database. Set
// RUN_TIMERS=true only when this is the one server that runs.
if (process.env.RUN_TIMERS === 'true') {
  startPurgeTimer(); // erases accounts deleted more than 24 hours ago
  startPastEventsTimer(); // completes tickets of past events (pays the organiser)
  startFulfilTimer(); // books / pays what an admin-approved UPI payment was for
}

// Finish open requests before exiting (Render sends SIGTERM on deploy).
for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => server.close(() => process.exit(0)));
}
