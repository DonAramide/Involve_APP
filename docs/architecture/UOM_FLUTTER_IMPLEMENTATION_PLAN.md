# Invify UOM — Flutter Mobile Implementation Plan

**Status:** PLAN ONLY — no Flutter coding in this deliverable  
**Depends on:** Phase A backend/Admin (`UOM_PHASE_A_PASS`)  
**Out of scope until separately authorized:** invoice stock deduction, POS sell-by-amount / fractional selling  
**Restrictions:** no migration apply, no deploy

---

## 1. Current Flutter baseline (audit)

| Area | Today |
|------|--------|
| Product form | `lib/features/stock/presentation/widgets/item_form_dialog.dart` — image, name, barcode, product category, **integer** stock, min stock, price, cost; `allowDecimal: false` |
| Entity | `Item.stockQty: int`, `price`/`costPrice: double` — **no UOM fields** |
| Drift | `Items.stockQty` INTEGER; schemaVersion **100** (`app_database.dart`) |
| Categories UI | `manage_categories_page.dart` (product categories, not measurement) |
| Settings | `settings_page.dart` / stock toolbar — no Units of Measurement screen |
| Sync | Items push/pull via `sync_repository_impl.dart` + `web_cloud_sync_service.dart` / inventory bulk-sync; local int PK + `syncId` |
| Permissions | Stock mutations often **system-password** gated; no `catalog.uom.manage` client check yet |

Phase A APIs to consume (not hardcode):

- `GET /api/inventory/uom/settings`
- `PATCH /api/inventory/uom/categories/:id`
- `POST /api/inventory/uom/categories/enable-all`
- `PATCH /api/inventory/uom/units/:id`
- `POST /api/inventory/uom/units/custom`
- `POST /api/inventory/uom/units/:id/deactivate`

---

## 2. Flutter architecture

### Layers

```
Presentation
  UnitsOfMeasurementPage (settings)
  ItemFormDialog (+ UOM section)
  widgets: SearchableUnitPicker, SellingUnitsEditor, ConversionHint

Domain
  entities: MeasurementCategory, MeasurementUnit, ProductUomProfile, ProductSellingUnit
  usecases: GetUomSettings, SaveProductWithUom, RefreshUomCatalog

Data
  UomRemoteDataSource  → HTTP Phase A APIs
  UomLocalDataSource   → Drift cache tables
  UomRepositoryImpl    → online-first with cache; never ship hardcoded production catalog
  ItemRepositoryImpl   → extend save/load with UOM profile (Phase F-Product)
```

### Feature modules (proposed paths)

| Path | Role |
|------|------|
| `lib/features/stock/domain/uom/` | Pure entities + conversion helpers (decimal-safe; shared rules with backend later) |
| `lib/features/stock/data/uom/` | Drift tables, DAOs, remote/local sources, repository |
| `lib/features/stock/presentation/uom/` | Settings page + form widgets |
| `lib/features/stock/presentation/widgets/item_form_dialog.dart` | Extend existing dialog |

### Modes (must match Phase A compatibility policy)

| Mode | When | Flutter behaviour |
|------|------|-------------------|
| **Legacy-integer** | Product has no UOM profile (or feature flag off) | Existing form: integer `stockQty`; no fractional selling |
| **UOM-configured** | Product has base unit + selling units saved | Show UOM section; qty fields labeled with base unit; store base qty as decimal locally **without** changing invoice/POS deduct yet |

Until invoice/POS authorization: even UOM-configured products **continue to deduct via existing integer path only if those flows are touched** — this plan **does not change** deduction. Product form may capture UOM config and sync it; selling still uses current integer behaviour until Phase E mobile POS work is authorized.

---

## 3. Inventory Settings — Units of Measurement

### Entry points

1. **Stock Management** app bar / overflow: “Units of Measurement” (beside Manage Categories).  
2. **Settings** (retail): Inventory subsection link when user can manage catalog.

### Behaviour

- On open: `GET /api/inventory/uom/settings` (auth + tenant from existing API client).
- Cache successful payload in Drift (`uom_categories_cache`, `uom_units_cache`, `uom_tenant_*_cache`, `fetched_at`, `catalog_version`/`etag` if backend adds one later).
- UI mirrors Admin: enable/disable categories, unit toggles, fractional/precision overrides, custom unit create (if `catalog.uom.manage` or equivalent staff capability).
- **States:** loading spinner; error with retry (show last cache age if any); empty if API returns zero enabled categories.
- **No hardcoded 149-unit list in production UI.** Cache is a copy of server data only.
- Offline settings **view**: read-only from cache with banner “Offline — showing cached catalog”. Mutations queue to outbox or require online (recommend: **mutations require online** for Phase A settings to avoid conflicting tenant configs).

### Permissions

- Map backend `catalog.uom.manage` / role into existing staff/session claims when available.
- If mobile cannot yet read fine-grained catalog ACL: gate mutate behind current **system password** + online check; view allowed for stock managers. Document gap until JWT claims expose `catalog.uom.manage`.

---

## 4. Updated Add/Edit Product form design

Preserve existing fields; insert **Measurement configuration** after product category (products only; hide for services).

### Layout (scrollable `SingleChildScrollView` + responsive width)

```
[ existing: image, name, barcode, product category ]

── Measurement configuration ──
Measurement category     [ searchable dropdown — enabled categories only ]
Base stock unit          [ searchable dropdown — units in category + enabled ]
Stock quantity           [ decimal if base allows fractional else integer ]  · suffix abbr
Min stock alert          [ same precision rules ] · suffix abbr

── Selling units ──
[ + Add selling unit ]
  for each:
    Unit (searchable)
    Conversion: 1 {selling} = [n] {base}
    Example chip: “1 ctn = 24 pc”
    Fractional allowed [toggle if permitted]
    Min sell qty (optional)
    Precision (optional)
    Unit price override (optional)
    Remove

── Pricing ──
Price per {base unit}    [ existing selling price, relabeled ]
Cost per {base unit}     [ existing cost, relabeled ]
```

### UX rules

- Long lists → **searchable** bottom sheet / `Autocomplete` (not raw DropdownButton with 25+ items).
- Changing measurement category clears incompatible selling units after confirm.
- Packaging units (carton/pack) require **explicit** conversion factor (no silent 1).
- Same-dimension defaults (kg↔g, L↔ml) may suggest factor but remain editable.
- Cross-dimension blocked in UI with message (server will also reject in later phases).
- Small phones: full-screen dialog or route instead of cramped `AlertDialog`; large tablets: constrained max-width ~560dp centered.
- Validation examples shown under conversion field.

### Legacy products

- Edit without UOM profile: form works exactly as today.
- Optional “Enable units for this product” expands UOM section; defaults category General/Retail, base Piece, 1:1.

---

## 5. Drift schema proposal (next schemaVersion ≥ 101)

Additive only — do not delete `stock_qty` INTEGER.

### New tables

| Table | Purpose |
|-------|---------|
| `uom_categories_cache` | Server categories (`sync_id` UUID text, code, name, sort, dimension, enabled for tenant) |
| `uom_units_cache` | Server units + tenant overrides resolved or raw + overrides |
| `uom_settings_meta` | `fetched_at`, `tenant_id`, `source_hash` |
| `product_uom_profiles` | `item_id` FK, `category_sync_id`, `base_unit_sync_id`, `uom_mode`, `conversion_version`, `updated_at` |
| `product_selling_units` | `item_id`, `unit_sync_id`, `conversion_to_base` (TEXT decimal), `allows_fractional`, `precision`, `min_qty`, `unit_price` nullable, `sort_order` |

### Items column additions (optional in same migration)

| Column | Type | Notes |
|--------|------|-------|
| `stock_qty_base` | REAL/TEXT decimal | Nullable; null ⇒ legacy-integer mode |
| `uom_profile_sync_id` | TEXT | Cloud profile id when available |

**Compatibility:** While invoice/POS unchanged, keep writing integer `stock_qty` as today for legacy readers. Do **not** implement `stock_qty = round(stock_qty_base)` dual-write for selling. If UOM qty is fractional, either (a) block save until POS phase, or (b) store profile + keep integer stock as whole-base floor for display only with warning — **recommend (a)** for products that enable fractional until POS authorized.

### Outbox

Extend `OutboxTable` (or parallel) with ops: `uom.settings.patch`, `item.uom.upsert` for online replay.

---

## 6. API integration plan

| Client | Calls |
|--------|--------|
| `UomApi` (dio/http existing stack) | Phase A endpoints under `/api/inventory/uom/*` |
| Product create/update | **Phase B backend** required for persisting profiles to cloud (`product_measurement_*`). Until Phase B API exists, Flutter may save UOM profile **local-only** + flag `pending_cloud_uom=true`, or block “Enable UOM” with “Server update required”. |

**Dependency call-out:** Full product UOM sync needs **Phase B backend** (product profiles). This Flutter plan assumes Phase B APIs land before or with Flutter product persistence. Settings UI can ship against Phase A alone.

Auth: reuse existing token / tenant headers. Map 403 / 503 (`UOM_PERSISTENCE_UNAVAILABLE`) to user-visible errors.

---

## 7. Offline & synchronization plan

### Catalog cache

1. Online open Settings/Product form → refresh catalog if cache older than TTL (e.g. 24h) or force-pull.  
2. Persist full enabled snapshot + `source_hash` (hash of settings payload).  
3. Product form uses **cache only if** `source_hash` matches last successful pull **or** user is offline; if online and hash mismatch, refresh before save.

### Stale conversion protection

- Each local `product_selling_units` row stores `conversion_to_base` + `conversion_version` / `captured_at`.  
- On catalog refresh, **do not** rewrite product conversion factors automatically.  
- Flag products if referenced unit disabled: show warning; keep historical factors.  
- When Phase C+ invoice lines exist: snapshot factors on the line (out of scope now).

### Offline product create

- Allowed in legacy-integer mode always.  
- UOM mode offline: allow only if catalog cache present and complete for selected category; queue `item.uom.upsert` outbox; on sync conflict, server wins for catalog, merge product factors by `updated_at`.

### Pending sync

- Show sync badge on Stock when `pending_cloud_uom`.  
- Fail closed on 503 persistence errors (retry).

---

## 8. Testing plan (Flutter)

| Suite | Coverage |
|-------|----------|
| `uom_repository_test.dart` | Parse settings DTO; cache round-trip; offline read; no hardcoded catalog fallback |
| `product_uom_validation_test.dart` | Conversion required for carton; kg/g suggestion; cross-dimension reject; fractional precision |
| `item_form_uom_widget_test.dart` | Category→unit filtering; searchable picker; legacy path unchanged; service hides UOM |
| `uom_settings_page_test.dart` | Loading/error/empty; toggle calls repository |
| Golden / screen | Phone 360×640, 412×915; tablet 800×1280 — form scroll + picker |

Device-size verification checklist (manual):

- [ ] Pixel-class small phone: dialog scrollable, primary actions visible  
- [ ] Large phone: conversion editor usable  
- [ ] Tablet landscape: form not overly stretched  
- [ ] Landscape phone: no overflow

---

## 9. Implementation phases (Flutter-only coding later)

| Step | Deliverable | Backend dependency |
|------|-------------|--------------------|
| **F0** | This plan (done) | Phase A |
| **F1** | Drift cache tables + `UomRepository` + Settings page (read/mutate online) | Phase A APIs |
| **F2** | ItemFormDialog UOM UI + local profile tables + validation | Phase A catalog; **Phase B** to persist cloud profiles |
| **F3** | Sync/outbox for profiles + stale-hash guards | Phase B APIs |
| **F4** | Widget/repo tests + device-size QA | — |
| **F5** | Invoice/POS (separate authorization) | Phase C–E |

---

## 10. Risks

| Risk | Mitigation |
|------|------------|
| Phase B APIs not ready | Ship F1 settings first; gate F2 cloud persist |
| Integer vs decimal Drift | Keep INTEGER `stock_qty`; additive `stock_qty_base`; no round dual-write for legacy sell |
| Hardcoded catalog creep | Lint/test fails if production path uses seed constants |
| Password-only ACL | Temporary; align with `catalog.uom.manage` when claims available |
| Form complexity on small screens | Full-screen route + searchable pickers |
| Sync rewriting conversions | Versioned product factors; never auto-replace from catalog refresh |

---

## 11. Explicit non-goals (this plan)

- Changing `InvoiceRepositoryImpl` stock deduction  
- POS long-press sell-by-amount  
- Applying Supabase migrations or deploying  
- Replacing Admin Phase A

---

## 12. Stop point

**Flutter implementation plan complete.**  
No Flutter UOM coding started. Awaiting authorization to implement **F1** (settings + catalog cache against Phase A APIs).
