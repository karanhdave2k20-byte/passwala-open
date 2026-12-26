# Performance report

## Changes made with performance in mind
- **Shop radar map:**
  - The card map can't be moved: no pan or zoom gestures inside the scrolling page, and only one tile layer.
  - The sweep is a single `RotationTransition` over a decorated circle, with no repaint of the map.
  - The pulsing dot is one `AnimatedBuilder` on a small marker.
  - Both controllers are disposed.
- **Images:**
  - Event posters, shop photos and service photos use `PassNetImage` with `cacheWidth` (260–1080 px depending on size), so large uploads aren't decoded at full size.
  - Missing images draw a gradient instead of loading a placeholder file.
- **Vendor dashboard:** the count-ups are one-shot `TweenAnimationBuilder`s, with no repeating animations.
- **Home:** the shop and service rails are lazy horizontal `ListView`s, capped at 8 items each.
- **Events hub:**
  - Four requests run in parallel (upcoming, trending, recent, past).
  - The banner auto-advance timer is cancelled in `dispose`.
- **Server-side:** stock is taken in one database function and the event list is filtered in SQL, so the app never downloads everything to filter it.

## Measured
- **Release APK sizes** (22 Dec build): customer 75.6 MB, vendor 91.6 MB.
- **Images:** about 10 MB of that is large PNG artwork (see EXISTING_ASSETS_REUSE_REPORT.md). Converting to WebP is the biggest available saving.

## Not measured
- No frame-time profiling on a device: no phone is connected here. Recommended first check on a low-end phone: scrolling Near Shops with the radar map visible, and the Events hub banner.
