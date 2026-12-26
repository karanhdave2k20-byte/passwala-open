# Passwala – QA and Deployment Report

Date: 2026-12-20. No APK or IPA was built. No secret values are printed here.

**What this audit is, and is not.** It is an automated-test run, a code review of the rider, plan, admin and auth paths, a secret scan and live health checks on the deployed APIs. It is **not** a hands-on walkthrough of every screen on a phone: no device or emulator was driven by hand, so screens, gestures, image uploads, keyboard and network-loss behaviour were **not** manually tested. Findings below are limited to what was actually run or read.

## 1. Projects inspected
| Project | Where | Deployed as |
|---|---|---|
| Customer app (Flutter) + API | `passwala/`, `passwala/backend` | Render `passwala-app-api` |
| Vendor + rider app (Flutter) + API | `vendor/`, `vendor/backend` | Render `passwala-vendor-api` |
| Admin panel + API | `admin/backend` (+ `public/`) | Render `passwala-admin` |
| PostgreSQL | `database/main|vendor|admin_database.sql` | Neon, run by hand (`database/apply.mjs`) |

Git: branch `main`, remote `origin` (GitHub). Render deploys from `main`.

## 2. Tests executed and results
| Suite | Result |
|---|---|
| Customer API end to end (`passwala/backend`) | 169 / 169 pass |
| Vendor API end to end (`vendor/backend`) | 222 / 222 pass (one new check added for daily values) |
| Admin API end to end (`admin/backend`) | 157 / 157 pass |
| Vendor app, `flutter test` | 144 pass, 2 skipped, 0 fail |
| Vendor app, `flutter analyze` | no issues |
| Customer app, `flutter analyze` | no issues |
| Customer app, `flutter test` with no server | 132 pass, 8 fail. The 8 are live tests that need the local test server (`API_BASE_URL`); they are not real failures |
| Customer app live tests with the local test server | `customer_fixes` 5/5, `location` 6/6, `auth_profile` 2/3 |

**Failed or unverified:** `auth_profile` → "Sign Up: shows the real number…" still fails. The test taps the terms checkbox and the tap does not hit it (Flutter warns the tap "would not hit test"), so the form never reaches the OTP screen. It fails the same way **without** my changes, so it is not a regression. Root cause not found. The terms checkbox tap target was enlarged from 24 to 44 px (usability), but the test still does not hit it, so the test failure remains unexplained. Needs a manual check on a phone: sign up with a new number and tick the terms box.

## 3. Bugs found
Total confirmed: **4** (plus 2 blocked items in section 14).

| # | Pri | Bug | Root cause | Status |
|---|---|---|---|---|
| 1 | P2 | Login screen "Continue with Google" button overflowed on narrow widths | Text in a `Row` with no `Flexible` | Fixed, verified by the live test passing |
| 2 | P2 | Same overflow on the Sign Up screen | Same | Fixed |
| 3 | P1 | Rider home showed only "today" and "total". No daily, weekly or monthly values, no cancelled count | `/rider/me` returned only two numbers | Fixed, verified by API test |
| 4 | P2 | Rider map covered by the name/earnings card (earlier) and blank when the Google key was wrong | Overlay layout, Google key restrictions | Fixed earlier; see section 11 |

## 4. Files changed in this pass
- `vendor/backend/src/routes/rider.js`: `/rider/me` now also returns `todayCancelled`, `week`, `month` and `days` (last 7 Indian days).
- `vendor/backend/test/e2e.mjs`: new check for those values.
- `vendor/lib/features/rider/presentation/screens/rider_home_screen.dart`: "Last 7 days" card in the Trips tab.
- `passwala/lib/screens/login_screen.dart`, `passwala/lib/screens/sign_up_screen.dart`: Google button overflow.

Earlier in the same session (already pushed): Google login route and app, place search (Photon with Nominatim fallback and relevance ranking), Explore tab made different from Home, vendor rider home layout and OpenStreetMap map.

## 5. Database changes
**None in this pass.** No migration was written or run.

## 6. Rider plans and daily values audit
**Plans, as written in code:**
- Tables `app_rider_plans` and `app_rider_subscriptions` exist in `vendor_database.sql`, with five seeded plans (Pay per ride, Daily, Weekly, Monthly, Quarterly Pro).
- Rider API: `GET /rider/plans` lists active plans, `POST /rider/plan` requests one. The rider pays by UPI outside the app and the admin activates it.
- Admin API: list, create, edit, delete plans, list requests, activate, reject. Create, edit and delete need the owner role.
- Activation, expiry and "waiting request" logic exist and are covered by the API tests (all pass).

**Why plans can be "missing" in production (most likely cause, not confirmed):** the plans and their seed rows only exist after `vendor_database.sql` has been run on Neon. If that file was not run after the rides/plans commit, `/rider/plans` fails or returns nothing. I could not confirm this because I have no `DATABASE_URL`. **Action for you:** run the three SQL files in order (or `node database/apply.mjs` with `DATABASE_URL` set).

**Daily values:** the only values were today and total. Now added (Indian time, UTC+5:30): per-day trips, earnings and cancelled for the last 7 days, plus week and month totals. Shown in the rider app's Trips tab.

**Not done, needs your decision:**
- `commission_percent` on a plan is stored and shown, but nothing deducts it from earnings. Payment is directly customer to rider, so I did not invent a rule.
- Plans are never auto-expired in the database (only treated as expired when `expires_at` is past). Fine for display.
- Every `/rider/me` call reads all of the rider's completed rides. Fine now; slow for a rider with thousands of trips.

## 7. Admin panel audit
- All routes below login use `requireAdmin`; plan, pricing and bank-view routes need the owner role.
- 157 API tests pass, including permissions.
- Production admin API gave 502 while asleep and 200 afterwards.
- The admin web pages were **not** opened in a browser.

## 8. UI/UX
Not audited screen by screen. Fixed: the two Google buttons, the Explore vs Home duplication, the rider home layout.

## 9. Security findings
- No `.env`, keystore, `key.properties` or `maps.properties` is tracked in git.
- A pattern scan for Google/Stripe/Razorpay keys and database URLs with passwords found only test fixtures and comments.
- Production returns 401 for protected routes with no token (customer places, vendor rider routes).
- The Google token is checked with Google and must be issued for our Web client ID.
- Not checked: Render environment variables (no access), rate limits under load, dependency CVEs.

## 10. Regression
All three API suites and the vendor app suite pass after the changes. Customer app: no new failure compared with the base commit.

## 11. Map
The vendor app now uses OpenStreetMap by default so the map always shows. Google Maps returns after the Maps key is set up for the vendor package and SHA-1, and the app is built with `--dart-define=GOOGLE_MAPS=true`. This was verified by tests only, not on a phone.

## 12. Git
Earlier commits: `eade794`, `c914533`. This pass is committed and pushed to `main` (no force push).

## 13. Deployment and production checks
| Check | Result |
|---|---|
| `passwala-app-api` health | 200 OK |
| `passwala-vendor-api` health | 200 OK |
| `passwala-admin` health | 502 at first (free plan was asleep), **200 on re-check** |
| Production has the new Google route | Yes (`/auth/google` answers 400 on empty body) |
| Protected routes without token | 401 (correct) |
| Production logs, env variables | Not checked (no Render access) |

**Mobile changes are not live.** The app changes (Google button, Explore tab, place search screen, rider home and map, rider Last 7 days card) reach users only with a new APK. API changes (Google login, place search, rider daily values) are deployed by the push.

## 14. Blocked, remaining, not fixed
- **Admin 502:** was a sleeping free-plan service. It answers 200 now. The free plan sleeps after idle time, so the first request can be slow or 502.
- **Production database:** cannot confirm the SQL files were applied. Needs `DATABASE_URL`.
- **Sign Up test failure:** root cause not found (section 2).
- **Hands-on testing:** every screen, upload, offline behaviour, keyboard, small screens, vendor event to customer sync on a real device. Not done.
- **Commission and payout rules for riders:** need your decision.
- **Render env vars:** `GOOGLE_CLIENT_ID` is set in `render.yaml`; confirm in the dashboard.

## Summary by status
- **Fixed and verified:** Google button overflow, daily/weekly/monthly rider values (API test and app tests).
- **Fixed, not verified on a device:** rider map and layout, Explore tab, place search suggestions.
- **Not fixed:** Sign Up test failure, plan commission not applied.
- **Blocked:** admin 502, production database check, Render logs.

## 15. Addendum: Passwala share (commission) — added after your decision
Decision from you: riders owe Passwala its share and pay it at the end of the day; the app only keeps the books for now (no payment gateway).
- **Database (`vendor_database.sql`, additive, safe to re-run):** `app_rides.commission_percent` and `commission_amount`; new table `app_rider_due_payments`. **Run the SQL before relying on it.**
- **When a ride is completed:** the share is saved on the ride, using the percent of the rider's active plan, otherwise the cheapest free plan (price 0, so "Pay per ride"), otherwise 0. If the database was not updated yet, the ride still completes (the share is saved in a separate step).
- **Rider app:** a card on the Trips tab: "Pay Passwala ₹X" and today's share.
- **Admin:** Rides page → "Riders owe Passwala": rider, rides, share, paid, owes, and "Record payment". A payment above what is owed is refused. Every payment is written to the audit log.
- **Tests:** vendor API 223/223, admin API 164/164, vendor app 144 pass.
- **Assumption to confirm:** a rider with no plan pays the free plan's percent (20 % in the starting data).
- **Not built:** collecting the money inside the app, reminders, blocking a rider who has not paid.

## 16. Addendum: UPI payment and evening reminder (as you chose)
- **Pay by UPI:** the rider's dues card has "Pay ₹X by UPI". It opens the rider's UPI app with Passwala's UPI ID (`PASSWALA_UPI_ID` on Render's vendor service) and the amount filled in. If there is no UPI ID set or no UPI app, the card shows where to pay. The admin still records the payment after seeing the money; nothing is automatic.
- **Reminder:** from 8 pm Indian time the card turns orange ("The day is ending. Please pay now") and the phone gets one notification a day while something is owed. It works while the app is open or in the background, **not** when the app is closed (there is no server push, as the existing notifier notes).
- **Not built, by your choice:** stopping a rider who has not paid.
- **Tests:** vendor API 223/223, vendor app 144 pass. The UPI launch and the notification were **not** tried on a phone.
- **Needs from you:** `PASSWALA_UPI_ID` must be set in Render (service `passwala-vendor-api`) and the new vendor APK built.
