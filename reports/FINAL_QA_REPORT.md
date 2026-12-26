# Final QA report — 23 Dec 2026

## Static analysis
- `flutter analyze lib test`: customer app **no issues**; vendor app **no issues**.

## Automated tests
| Suite | Result |
|-------|--------|
| Customer app widget/unit tests (no server) | **144 pass**; 10 fail, all integration tests that need the test server |
| Customer app integration tests (with the local test server) | **14 / 16 pass**; 2 sign-in tests fail (see FUNCTIONAL_BUGS_FIXED.md) |
| Vendor app | **151 pass** (2 skipped by their authors) |
| Customer backend e2e | **192 / 192** (22 Dec) |
| Vendor backend e2e | **269 / 269** (22 Dec) |
| Admin backend e2e | **197 / 197** (22 Dec) |

The integration tests can be repeated:
```
cd passwala/backend
$env:SERVE="1"; $env:PAYMENTS_SANDBOX="true"; node test/e2e.mjs
# in another terminal:
cd passwala
flutter test test/customer_fixes_test.dart test/location_test.dart test/auth_profile_test.dart test/location_suggest_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:54332
```

## Visual check
- **Near Shops radar card:** rendered to a screenshot in a test at 360×780. Layout is OK, with no overflow. The radar was centred after a fix and the name label widened.

## Not done
- Nothing checked on a real phone. No release build of the 23 Dec changes (needs your permission).

## Open issues
1. **Sign Up at 360×780:** a tap lands on another widget. Possible small-phone overlap; check on a device.
2. **Sign-in test ends with a pending timer:** probably the test harness; not resolved.
3. **OTP test mode** must be off before release.
4. **Large PNG assets** not compressed.
5. **Not yet redesigned:** splash, onboarding, profile/settings/wallet screens and the shop/service vendor dashboards.

## Update — second pass, 23 Dec
- **Sign Up on small phones: not a bug.** At 360×780 the checkbox and Create Account button are fully visible, and a tap at the button's centre reaches the button (checked with a rendered screenshot and a hit test). The earlier warning came from the test tapping during a page transition.
- **New vendor endpoint `GET /stats?days=N`** (read-only, no database change):
  - Returns bookings per day (orders / service bookings / tickets / revenue).
  - Returns, per event, tickets sold, revenue and seats left.
  - Cancelled bookings are not counted, and another vendor sees nothing of it.
  - Vendor backend **272/272**.
- **Vendor dashboards:**
  - Event: a "Tickets sold · last 14 days" chart and "Seats by event" (sold, seats left, fill bar).
  - Shop: "Orders · last 14 days".
  - Service: "Bookings · last 14 days".
  - All real data, with honest empty states.
  - Vendor app **151 pass**.
- **Customer animations:**
  - Event posters fly from the card into the event page (Hero, with unique tags per card).
  - After a confirmed payment, a booking-success animation with the booking ID and "View ticket": a circle pops in, a check draws itself, dots burst.
  - The event booking integration test passes with the new screen.
- **Still not redesigned:** splash, onboarding, profile, settings and wallet layouts (they have the brand colours). Splash and onboarding already have their own animated art; a deeper redesign of these screens is the next step.
