# UOM F5-lite — Invoice POS unit display + long-press picker

**Verdict: `UOM_F5_LITE_PASS`**

## Behavior
- Product cards with an enabled local UOM profile show `price / {baseAbbr}` and `Rem: N {baseAbbr}`, plus “Hold for units”.
- **Tap** adds 1 base unit (with UOM snapshot for cart labels).
- **Long-press** opens unit list (base + selling units), qty, and price; converts to **whole integer base qty** for existing stock deduction.
- Cart shows `3 ctn (= 72 pc)` style subtitles; +/- adjusts by one selling unit when UOM is active.
- Non-whole conversions (e.g. `0.12`) are rejected with an on-sheet error.

## Out of scope (unchanged)
- Fractional sell-by-amount
- Drift `uom_meta` persistence on saved invoice lines
- Phase B cloud product UOM

## APK
`dist/uom-f2-testing/invify-uom-f2-debug.apk` (staging dart-defines)
