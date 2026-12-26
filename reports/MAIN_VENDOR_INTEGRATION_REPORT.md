# Main ↔ Vendor integration report

Both apps use the same Neon database. The vendor backend writes to `app_shops`, `app_products`, `app_services`, `app_events` and their dates and tickets. The customer backend reads them and writes `app_bookings`, which the vendor reads.

Verified with the backend end-to-end suites (real Postgres, both APIs on the same database):

| Flow | Result |
|------|--------|
| Vendor creates shop → adds products → customer sees the shop and products | pass |
| Customer orders → order is pending → vendor accepts → in progress → completed (cash marked paid) | pass |
| Product stock: an order takes it, the last piece makes it out of stock, cancel (customer, vendor or admin) returns it | pass |
| Vendor service with address, hours, price range → customer sees them; booking outside hours refused; at the provider's place no address is needed | pass |
| Service booking pending → vendor accepts → vendor reschedules → customer notified | pass |
| Vendor event draft → dates → tickets → published → customer sees it with tour details and deadline | pass |
| Per-date seats, all-dates pass, booking window, online-only payment | pass |
| Vendor cancels event → customer ticket cancelled and refunded, event hidden | pass |
| Vendor sees ticket type, session and check-in status; QR check-in only once | pass |
| Admin features an event → customer sees `is_featured` | pass |

**Latest runs:** customer backend 192/192, vendor backend 269/269, admin backend 197/197 (22 Dec, after the last backend change; no backend code changed on 23 Dec).

**App-level integration** (Flutter app ↔ the real test server), customer app: 14 / 16 pass, including the event booking and Near Shops flows. The 2 sign-in tests are in FUNCTIONAL_BUGS_FIXED.md.

**Not verified here:** the live Render servers and real phones. The Phase 3 database migration was applied to Neon, but the new backend code was pushed in `f0aa8e3`, and the Render deploy status was not checked from here.
