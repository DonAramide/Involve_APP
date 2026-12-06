# UOM F2 — Debug APK Test Package Report

**Status:** Ready for manual testing  
**Scope:** Packaging / verification only — no F3, no Phase B, no deploy, no production services

---

## 1. Artifact

| Item | Value |
|------|--------|
| Deliverable APK | `C:\dev\_wt_invify_full_release\dist\uom-f2-testing\invify-uom-f2-debug.apk` |
| SHA-256 file | `C:\dev\_wt_invify_full_release\dist\uom-f2-testing\invify-uom-f2-debug.apk.sha256` |
| SHA-256 | see `invify-uom-f2-debug.apk.sha256` |
| Note | Includes SQLite UPSERT fix, decimal qty keypad, nested-dialog validation (no hidden SnackBars) |
| Build type | **DEBUG** |
| Source of package | Fresh rebuild (see §3), copied from `build/app/outputs/flutter-apk/app-debug.apk` |

Checksum file contents:

```text
c2059ab1d73809277154e388a5718201ae943abac9e22867c308d0504eb5cc23  invify-uom-f2-debug.apk
```

---

## 2. Existing APK verification (pre-rebuild)

Both files from the F2 gate build were present:

| File | Present | Notes |
|------|---------|--------|
| `build/app/outputs/flutter-apk/app-debug.apk` | Yes | Prior F2 smoke build (~10:41 local) |
| `build/app/outputs/flutter-apk/invify-v1.0.5-2026-12-06.apk` | Yes | Same payload as app-debug at that time |

**Environment of that prior APK:** built as  
`flutter build apk --debug -t lib/main.dart` **without** dart-defines → runtime defaults to **`APP_ENV=development` / `API_TARGET=local` / LAN** (`http://192.168.1.193:3004`).  
**Not production**, but unsuitable for hosted Phase A UOM catalog testing.

---

## 3. Rebuild for manual test package

Rebuilt **without code changes** for a clear non-production hosted target:

```text
flutter build apk --debug -t lib/main.dart --dart-define-from-file=config/app_targets/staging.local.json
→ √ Built build\app\outputs\flutter-apk\app-debug.apk
```

Then copied to `dist/uom-f2-testing/invify-uom-f2-debug.apk` and hashed.

---

## 4. Build configuration

| Field | Value |
|-------|--------|
| Application ID / package | `com.invify.invoice_app` |
| App label | Invify |
| versionName | `1.0.5` |
| versionCode / build number | `52` (`pubspec.yaml`: `1.0.5+52`) |
| Build type | **DEBUG** |
| minSdk / targetSdk (aapt) | 24 / 36 |

---

## 5. Environment / API target (packaged APK)

| Field | Value |
|-------|--------|
| Dart-define file | `config/app_targets/staging.local.json` |
| `APP_ENV` | **staging** |
| `API_TARGET` | **staging** |
| API base URL | **`https://staging.invify.org`** |
| Supabase URL | Staging project (`…rpcjelhacmkhzguljdgi…supabase.co`) |
| Connects to production API (`api.invify.org`)? | **No** (active target is staging) |
| Production credentials packaged? | **No** (staging publishable key only via dart-define file) |

Note: debug kernel snapshots may still contain multi-environment host **literals** used by `AppConfig` safety validators (including production-host strings for fail-closed checks). Active runtime destination is controlled by the staging dart-defines above.

---

## 6. Code-level test safeguards (manual checklist)

These are present in the F2 codebase packaged into this APK. Device confirmation is for the tester.

| Safeguard | Code evidence | Manual check |
|-----------|---------------|--------------|
| F1 Units of Measurement settings page | Stock app bar → `UnitsOfMeasurementPage` (password-gated) | Open Stock → Units |
| Add Product shows UOM section | `ItemFormDialog` + `ProductUomFormSection` (“Enable Units of Measurement”) | Add product → enable UOM |
| Edit Product loads saved UOM | Profile load via `ProductUomLocalRepository.getProfile` | Edit UOM-enabled product |
| Selling units / conversions save locally | Drift `product_uom_profiles` / `product_selling_units` | Save and reopen |
| Pending-cloud-sync indicator | Banner: “Local profile — pending cloud sync…” | Visible when UOM enabled |
| Legacy products unchanged | UOM off by default; integer stock fields remain | Add product without enabling UOM |
| Integer `stock_qty` unchanged | Schema still INTEGER; no fractional dual-write | Stock list qty for legacy items |
| Fractional invoice/POS | **Out of scope — do not test / do not enable** | Skip |

---

## 7. Restrictions observed

- No new features in this packaging step  
- No F3 / Phase B / migration apply / deploy  
- No production API packaging for this test APK  
- No live financial transaction testing requested or performed  

---

## 8. Stop

Package ready. **Awaiting manual testing feedback.**

Install:

```text
adb install -r dist\uom-f2-testing\invify-uom-f2-debug.apk
```

Or copy `dist\uom-f2-testing\invify-uom-f2-debug.apk` to the device.
