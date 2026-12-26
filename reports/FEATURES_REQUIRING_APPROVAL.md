# Decisions that need your approval

1. **Turn buying on in Near Shop?** `FeatureFlags.showBuying = false` hides the cart, checkout and "Add to Cart". Your brief describes Product → Cart / Buy Now → Checkout. The flow works on the server (stock, pending orders, vendor accept), so switching it on is one line, but it's a product decision.
2. **Delete Rides/Rider, Movies and Community?** They're off (`FeatureFlags`) and unrelated to the three services. Deleting the code would shrink both apps, but it can't be undone easily. Keep switched off, or delete?
3. **Delete the unused images** listed in EXISTING_ASSETS_REUSE_REPORT.md? `movie_pathaan_banner.png` in particular is a real film's artwork. Or reuse the vendor 3D empty-state images instead?
4. **Compress the large PNGs to WebP** (about 10 MB across the two APKs)? The artwork should be checked by eye after converting.
5. **Product variants** (size/colour with their own price and stock): needs new database columns or a table.
6. **Release settings:** `OTP_TEST_MODE` must be off before real users.
7. **Push and build:** the changes from 23 Dec (bottom bar on every page, back buttons removed on root pages, shop radar map, brand colours, Home rails and greeting, vendor event dashboard, cleanup, test fixes) are local only. Say when to push and build the APKs.
