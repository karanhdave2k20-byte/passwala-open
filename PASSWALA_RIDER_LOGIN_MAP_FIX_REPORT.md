# Passwala – Rider Login, Map and Location Search Fix Report

Date: 2026-12-20. No APK or IPA was built. No secret values are printed here.

**What was and was not tested.** Everything below was tested with automated tests (Flutter widget tests, the API test suites against a real local PostgreSQL) and by reading the code. **Nothing was tried on a real phone**, so the real Google/OSM map drawing, the Android location permission dialog, GPS and UPI/notification behaviour are **not** verified on a device. The place search was tested against a fake place server, not against the live Photon/OpenStreetMap services from the test run; those two were only checked by calling them directly once.

## 1. "Join as Rider" in the Vendor App
- **Where:** `vendor/lib/features/onboarding/presentation/screens/vendor_get_started_screen.dart` (the login / create-account screen) had an outlined button "Join as a Rider" (key `join-as-rider`) that opened the rider sign-up form.
- **Why:** the rider sign-up had been added to the vendor login page as a shortcut.
- **Fix:** the button and its import were removed. The vendor login page now offers only Login with phone, Login with email and Create account (vendor). Rider screens were not touched.
- **Check:** test `vendor login screen has no Join as a Rider` passes.

## 2. Rider registration flow
- **Before:** on the first screen the user picks Shop / Services / Events / **Rider**. Choosing Rider and Continue opened the sign-up form directly, with no way to log in as an existing rider.
- **After:** Rider → new screen **RiderGetStartedScreen** with **Create account** (opens the rider sign-up form directly, no login first) and **Login with phone / Login with email** for riders who already have an account. Login uses the same screens as before; the server decides the account is a rider and the app then opens the rider home (`openDashboardFor`).
- **Not changed:** the rider sign-up fields, validations, OTP, approval flow.
- **API and database (verified by the existing and new API tests):** rider sign-up creates a record with `vendor_type = rider`; a rider is not created as a vendor; the same number cannot register twice (HTTP 409, new check added); wrong vehicle, licence, bank, UPI inputs are refused; riders are closed out of shop routes; the admin sees and activates a rider.
- **Tests:** 4 new widget tests (`vendor/test/rider_entry_test.dart`): Welcome → Rider → Create account and Login shown, new rider is not sent to a login page, Create account opens the registration form, Login opens phone and email login.

## 3. Customer app map not displaying
- **Cause (most likely, not provable without your Cloud console):** the app drew Google Maps on Android. Google shows a blank grey map when the Maps key is not allowed for the app (Maps SDK for Android off, or package name / SHA-1 not added to the key). There is no error callback, so it cannot be detected in the app.
- **Fix:** the map is now OpenStreetMap by default (needs no key, always draws). Google Maps is used only when the app is built with `--dart-define=GOOGLE_MAPS=true`, after the key is set up. Same change in the vendor app (earlier).
- **Not verified on a phone.**

## 4. Customer app location search
- **Cause:** the location picker used the phone's own geocoder (the `geocoding` plugin), which does not work on many phones, and it searched only after pressing Enter, with no suggestions.
- **Fix (`passwala/lib/widgets/location_picker_sheet.dart`):** suggestions appear while typing (from 2 letters, 350 ms pause, newest answer wins) from the real place search on the server (Photon, then OpenStreetMap Nominatim). Tapping a suggestion saves its real latitude, longitude, area, city, state and pincode as the app's location. The search button still works and falls back to the phone's own geocoder if the server search is not available. "No place found" is shown for unknown names.
- **Tests:** `location_suggest_test.dart` (typing shows suggestions, picking saves coordinates, unknown place message) and the existing location and ride tests pass against the local test server.
- **Note:** the picker is a bottom sheet with no map in it; the ride screens move their map to the chosen place.

## 5. Vendor app map audit
- **Found (P1):** the business location screen was **not a real map**. It drew a picture, "simulated" coordinates from how far the pin was dragged, and the search box did nothing. The coordinates were never sent to the server either, so customers never saw a distance for vendor shops.
- **Fixed:** `vendor_map_location_screen.dart` now uses the real map with a marker: search with suggestions, tap the map to move the pin (address looked up), "my location" button with clear messages when GPS is off or permission is denied, the pin's latitude and longitude are saved on Confirm. The vendor API got `GET /places/search` and `GET /places/reverse` (login needed, rate limited) using the same place service as the customer API. When the vendor saves the shop, the confirmed pin is now sent as `latitude` and `longitude` (the shop table and API already had these fields).
- **Tests:** 3 new widget tests (`map_location_test.dart`) and 6 new API checks.
- **Limit:** the confirmed pin is kept in the app draft; if the app is restarted before the shop is saved, the pin must be set again. Editing the location later goes through the same screen.

## 6. Rider app map audit
- The rider home already uses the real map: own position, pickup and drop markers, route line, ride requests sorted by distance.
- **Fixed:** when location is off or permission is denied the rider saw nothing. A clear message now shows in the bottom panel.
- **Not implemented, left as is:** the rider's position is **not** sent to the server while on a ride (the customer cannot watch the rider live). It is used only to sort requests. This needs a decision and backend work; I did not add it.

## 7. API and database changes
- New vendor API routes `/places/search`, `/places/reverse`. No database change in this report's work.
- Earlier work (separate): Passwala share per ride needs `vendor_database.sql` to be run (see the QA report).

## 8. Files changed
Vendor app: `vendor_get_started_screen.dart`, `vendor_welcome_screen.dart`, new `rider_get_started_screen.dart`, `vendor_map_location_screen.dart`, `vendor_shop_setup_screen.dart`, `vendor_api.dart`, `pass_map.dart`, `rider_home_screen.dart`.
Vendor API: new `routes/places.js`, `services/places.js`, `routes/index.js`, `middleware/rateLimits.js`.
Customer app: `location_picker_sheet.dart`, `pass_map.dart`.
Tests: `rider_entry_test.dart`, `map_location_test.dart`, `location_suggest_test.dart`, `vendor/backend/test/e2e.mjs`.

## 9. Tests executed
| Suite | Result |
|---|---|
| Vendor API | 230 / 230 pass |
| Vendor app | 151 pass, 2 skipped |
| Vendor app analyze, customer app analyze | no issues |
| Customer live tests (location, location_suggest, rides, customer_fixes) with the local test server | all pass |
| Customer `auth_profile` | 2 of 3 pass; "Sign Up" test still fails (it also failed before any change; the terms checkbox tap does not land in the test, cause not found) |

## 10. Journeys
| Journey | Result |
|---|---|
| A. Vendor login has no Join as Rider | Passed (test) |
| B. Rider → Create account → registration → API/database | Screen flow passed (test); API creation, duplicate refusal and validation passed (API tests). Full on-device run not done |
| C. Rider → Login → dashboard | Login screens open (test); login routing to the rider home covered by existing tests. Not run on a device |
| D. Customer map loads, current location | Map switched to OpenStreetMap; **not verified on a phone** |
| E. Customer location search → suggestion → save | Passed (test with the test server) |
| F. Vendor business location → pin → save coordinates → edit | Passed (widget test and API checks); sending latitude/longitude with the shop is covered by code, not by an end-to-end test |
| G. Rider map, permission, markers | Existing tests pass; location message added; **not verified on a phone**; live tracking not implemented |
| H. Logout → restart → role | Existing logout and role tests pass; not run on a device |

## 11. Remaining issues and what is needed
- Verify on a phone: maps, location permission dialogs, GPS, sign-up terms checkbox.
- To use Google Maps again: in Google Cloud, enable Maps SDK for Android on the key, add each app's package name and SHA-1 to the key, and build with `GOOGLE_MAPS=true`.
- Place search relies on the free Photon and OpenStreetMap services (fair-use limits). A paid provider (e.g. Google Places) needs a server-side key and your approval.
- Rider live tracking: not built.
- Sign Up test failure: cause not found.
- These changes reach users only with new apps; the API change (vendor places routes) is deployed by the push.
