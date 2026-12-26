# Existing assets — reuse report

Scanned on 23 Dec: every file under `passwala/assets` (86 files, 11.4 MB) and `vendor/assets` (39 files, 7.3 MB), searched against the Dart code. **No asset was deleted or replaced.**

## Reused in the new work
- **`assets/images/spot_events.png`, `spot_shops.png`, `spot_pros.png`:** Explore spotlight cards (unchanged).
- **3D illustrations** (`assets/images/3d/*`, `home_hero_3d` via `Image3D`): Home fallback banner and empty states.
- **`passwala_p_logo.png`:** Home header and Near Shops header.
- **Festival pictures** (`assets/festivals/*.png`): the festival greeting card loads them by name (`'assets/festivals/$art.png'`), so the scan's "unused" flag for them is wrong.
- **Poppins fonts** (`assets/fonts/*.ttf`): used automatically by `google_fonts` from the bundled assets, so there is no download at runtime.
- **Event cards / hub / details:** they use the vendor's real event posters. When a poster is missing, they draw a brand gradient with the event-type icon, not a stock photo.

## Probably unused (please confirm before anyone deletes them)
**Customer app** (`passwala/assets/images/`):
- `app_icon.png` (586 KB): probably only used for the launcher icon build.
- `city_rides.png` (706 KB), `ride_search_banner.png` (624 KB): Rides are switched off.
- `movie_pathaan_banner.png` (200 KB): Movies are off, and it's a real film's artwork, so it shouldn't ship.
- `home_hero_banner.png`, `illustration_city_skyline.png`, `illustration_orange_skyline.png`, `illustration_onboarding_1-3.png`, `login_illustration.png`, `google_icon.png`: no reference found. Onboarding and login now draw their art in code.

**Vendor app** (`vendor/assets/images/`):
- `city_rides.png`, `city_skyline_silhouette.jpg`, `v_empty_orders.png`.
- `3d/empty_bookings.webp`, `empty_cart.webp`, `empty_notifications.webp`, `empty_search.webp`, `icon_store.webp`, `icon_ticket.webp`, `icon_wallet.webp`, `mascot_shop.webp`: good fits for the vendor empty states. **Suggestion:** use them there instead of deleting them.

## Oversized (each over 400 KB, worth compressing to WebP)
- **Customer:** `spot_events.png` 866 KB, `spot_shops.png` 720 KB, `spot_rides.png` 679 KB, `spot_pros.png` 684 KB, `signin_hero.png` 664 KB, `near_shops.png` 637 KB, `ride_search_banner.png` 624 KB, `city_rides.png` 706 KB, `app_icon.png` 586 KB.
- **Vendor:** `v_services.png` 709 KB, `v_rider.png` 699 KB, `v_events.png` 560 KB, `v_shop.png` 510 KB, `vendor_welcome_illustration.jpg` 481 KB, `vendor_growth_illustration.jpg` 427 KB.

Not compressed in this pass: there's no image tool in this environment, and re-encoding artwork should be checked by eye. Converting these to WebP at quality 85 would usually save 60–80% of APK image size.
