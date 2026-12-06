# Invify UOM — Flutter Phase F2 Completion Report

**Verdict: `UOM_FLUTTER_F2_PASS`**

Stopped for review. **No F3+. No invoice/POS fractional selling. No stock deduction changes. No Phase B backend. No migration apply. No deploy.**

Pre-findings (written before coding): `docs/architecture/UOM_FLUTTER_F2_PRE_FINDINGS.md`

---

## 1. Pre-implementation findings (summary)

| Finding | Decision |
|---|---|
| Phase B product-profile APIs **missing** | Local-only profiles; always `pending_cloud` |
| `Item.stockQty` / `items.stock_qty` INTEGER | **Unchanged** — never round fractions into it |
| Drift at schema **101** | Additive bump to **102** |
| No Decimal package in app | Implemented `DecimalQty` (normalized TEXT + BigInt scaled math) |
| Item form is `AlertDialog` | UOM section added via progressive disclosure |

---

## 2. Architecture & data-model decisions

- **Catalog:** F1 `UomRepository` / tenant cache only (no hardcoded catalog).
- **Profiles:** Sidecar Drift tables keyed by `(tenant_id, item_id)`.
- **Decimals:** TEXT storage; `DecimalQty` for parse/compare/multiply; money overrides as TEXT with 2dp minor-unit helpers for **preview only**.
- **Sync:** Every save sets `sync_state=pending_cloud` + `pending_cloud_sync=true`. UI banner states cloud API absent. **No speculative HTTP. No new outbox ops.**
- **Legacy path:** UOM off ⇒ existing integer stock form. UOM on + whole qty ⇒ may mirror into `stock_qty`. Fractional ⇒ **does not** write rounded `stock_qty`.
- **Transactions:** Fractional config is setup-only; invoice/POS/deduction code paths untouched.

---

## 3. Changed-file inventory

### New
| Path | Role |
|------|------|
| `docs/architecture/UOM_FLUTTER_F2_PRE_FINDINGS.md` | Pre-impl findings |
| `docs/architecture/UOM_FLUTTER_F2_REPORT.md` | This report |
| `lib/features/stock/domain/uom/decimal_qty.dart` | Exact decimal helper |
| `lib/features/stock/domain/uom/product_uom_entities.dart` | Profile / selling-unit drafts |
| `lib/features/stock/domain/uom/product_uom_validator.dart` | Domain validation |
| `lib/features/stock/domain/uom/product_uom_repository.dart` | Repository contract |
| `lib/features/stock/data/models/product_uom_tables.dart` | Drift tables |
| `lib/features/stock/data/uom/product_uom_local_repository.dart` | Local persistence |
| `lib/features/stock/presentation/uom/product_uom_form_section.dart` | Form UOM UI |
| `test/features/stock/product_uom_validation_test.dart` | Domain tests |
| `test/features/stock/product_uom_persistence_test.dart` | Drift persistence tests |
| `test/features/stock/item_form_uom_widget_test.dart` | Widget tests |

### Modified
| Path | Role |
|------|------|
| `lib/features/stock/data/datasources/app_database.dart` | schemaVersion **102** + migration |
| `lib/features/stock/data/datasources/app_database.g.dart` | Regenerated |
| `lib/features/stock/presentation/widgets/item_form_dialog.dart` | UOM section + save wiring |
| `lib/features/stock/presentation/bloc/stock_bloc.dart` / `stock_state.dart` | Optional profile on add/update |
| `lib/features/stock/domain/repositories/item_repository.dart` | `addItem` → `Future<int>` |
| `lib/features/stock/data/repositories/item_repository_impl.dart` | Return insert id |
| `lib/features/stock/domain/usecases/stock_usecases.dart` | Propagate return type |
| `lib/main.dart` | Wire `ProductUomLocalRepository` into `StockBloc` |

(F1 UOM files remain from prior phase.)

---

## 4. Drift schema / migration

| Check | Status |
|--|--|
| From → To | **101 → 102** |
| Style | Additive `if (from < 102) { _safeCreateTable(...) }` |
| Tables | `product_uom_profiles`, `product_selling_units` |
| Alters `items.stock_qty` | **No** |
| Applied to devices/prod | **No** |

---

## 5. Decimal representation & precision

| Value | Representation |
|--|--|
| Conversion factors | TEXT via `DecimalQty` (max 9 fractional digits) |
| Base stock / min stock / min sell | TEXT decimals |
| Price overrides | TEXT, validated ≤ 2 fractional digits (money minor ints for preview) |
| Authoritative float/REAL for factors | **Forbidden / not used** |

---

## 6. UI evidence

Widget tests cover:

- UOM **disabled by default**
- Enable → measurement section + **pending cloud** banner
- Offline catalog banner
- Phone `360×640` and tablet `800×1280` (no overflow)

Searchable category/unit pickers; confirmation dialogs before clearing conversions on category/base change; selling-unit add/remove with product-specific conversion hint (`1 ctn = N pc (this product)`).

---

## 7. API dependency findings

| API | Status |
|--|--|
| Phase A catalog/settings | Used via F1 repository |
| Phase B product profile / selling-unit cloud | **Missing** — documented; local pending only |

---

## 8. Tenant isolation evidence

Persistence tests save distinct conversions for `tenant-a` vs `tenant-b` on the same `itemId`; cross-tenant read returns null/other data only. Primary key `(tenant_id, item_id)`.

---

## 9. Offline & pending-sync behaviour

- Catalog: F1 online-first / offline cache.
- Profiles: always local; banner: “Local profile — pending cloud sync… not cloud-synchronized.”
- Never claims `synced` without Phase B.
- Catalog refresh does **not** rewrite product conversion factors.

---

## 10. Tests (commands & results)

```text
flutter test test/features/stock/product_uom_validation_test.dart \
  test/features/stock/product_uom_persistence_test.dart \
  test/features/stock/item_form_uom_widget_test.dart \
  test/features/stock/uom_repository_test.dart
→ All tests passed! (38)
```

```text
flutter test test/core/validators_test.dart
→ All tests passed!
```

Focused suites only — **not** claimed as full-repo green.

---

## 11. Flutter analysis

```text
flutter analyze [F2 paths]
→ 21 issues found — all info (prefer_const, deprecated DropdownButtonFormField.value, use_build_context_synchronously)
→ 0 errors / 0 warnings
```

---

## 12. Debug APK

```text
flutter build apk --debug -t lib/main.dart
→ √ Built build\app\outputs\flutter-apk\app-debug.apk
→ also invify-v1.0.5-2026-12-06.apk
```

---

## 13. Known limitations / blockers

1. **Phase B cloud APIs absent** — profiles remain pending indefinitely until authorized backend work.
2. **Fractional invoice/POS still blocked by design** — setup flags do not enable selling fractions.
3. Products with fractional base qty keep prior integer `stock_qty` (or 0) — list qty may not reflect fractional base until TX phases.
4. Full `ItemFormDialog` golden/screenshot not captured in CI; section covered by widget tests.
5. Peer/bulk item sync still does not carry UOM profile rows (by design until Phase B / F3).

---

## 14. Explicit safety confirmation

| Concern | Confirmed |
|--|--|
| Invoice item quantities | **Unchanged** |
| POS cart / sell-by-amount | **Unchanged** |
| Stock deduction / restoration | **Unchanged** |
| `items.stock_qty` INTEGER type | **Unchanged** |
| No dual-write `round(fractional)` into `stock_qty` | **Confirmed** |
| No deploy / no migration apply | **Confirmed** |

---

## Stop point

**F2 complete.** Awaiting review. Do not proceed to F3, invoice/POS fractional selling, backend Phase B, migration apply, or deploy without separate authorization.
