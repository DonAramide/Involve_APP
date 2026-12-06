# Invify Stock — Advanced UOM, Packaging & Fractional Selling

**Status:** PLAN READY — not implemented, not deployed  
**Audit basis:** existing single-unit integer inventory (Flutter Drift + Supabase `items` / `invoice_items` + POS deduct)  
**Confirmed product model:** (1) Admin unit catalog → (2) Product UOM config → (3) Invoice/POS quantity & sell-by-amount

---

## 1. Repository audit (summary)

### Current state

| Layer | Fact |
|--------|------|
| Stock UI | `lib/features/stock/presentation/widgets/item_form_dialog.dart` — integer stock only (`allowDecimal: false`) |
| Item model | `stockQty: int`, `price`/`costPrice: double` — **no unit field** |
| Drift | `items.stock_qty INTEGER`; `invoice_items.quantity INTEGER` |
| Cloud | `public.items.stock_qty INTEGER`; `invoice_items.quantity INTEGER`, `unit_price NUMERIC(12,2)` (= money, not UOM) |
| Deduction | Flutter `InvoiceRepositoryImpl.saveInvoice` decrements `stock_qty` for `type==product`; POS `pos.service.ts` also decrements on approved txs |
| Long-press | Cart badge only → integer qty dialog; **no** sell-by-amount |
| Purchases | Stock Up / `stock_increments` (integer) — no PO/UOM |
| Admin | Products/Stock adapters — flat qty + “Unit Price” = selling price |
| UOM code | **None** in applied migrations or app code |
| Permissions | Mobile: system password; API: `catalog.*` RBAC |

### Must preserve

1. Existing `stock_qty` meaning for legacy products (treat as base units with factor 1).
2. Historical `invoice_items.quantity` + `unit_price` unchanged in meaning for old rows.
3. Product vs service behaviour (services skip stock deduct; sentinel stock).
4. Catalog bulk-sync locks (devices may update stock, not published price/name).
5. Local int IDs + cloud UUID/`sync_id` mapping.
6. No automatic production deploy; no deletion of products/movements; no payment-rail changes.

### Gap

No measurement categories, units, product conversions, fractional qty, sell-by-amount, conversion snapshots, or packaging prices.

---

## 2. Architecture & data-model proposal

### Three layers (confirmed)

```
┌─────────────────────────────────────────────────────────────┐
│ 1. Admin: Inventory Settings → Units of Measurement         │
│    Categories on/off · unit catalog · fractional/precision  │
│    · permissions (catalog.uom.manage)                       │
└───────────────────────────┬─────────────────────────────────┘
                            │ constrains available options
┌───────────────────────────▼─────────────────────────────────┐
│ 2. Product setup                                            │
│    Measurement category · Base stock unit · Selling units   │
│    · product-specific conversions · base & override prices  │
└───────────────────────────┬─────────────────────────────────┘
                            │ snapshots on each line
┌───────────────────────────▼─────────────────────────────────┐
│ 3. Invoice / POS                                            │
│    Sell by quantity (incl. fractional) · Sell by amount     │
│    Deduct/restore in base · preserve original unit + factor │
└─────────────────────────────────────────────────────────────┘
```

### Canonical rule

**One base stock unit per product.** Every inbound/outbound quantity is converted to base and stored as **decimal base quantity** using exact decimal arithmetic (not IEEE double for money/qty math).

### Logical entities (Supabase + mirrored Drift where needed)

| Entity | Purpose |
|--------|---------|
| `measurement_categories` | Platform seed of 10 categories (not including Price) |
| `measurement_units` | Platform + tenant-custom units; abbr, precision, `allows_fractional`, `is_active` |
| `tenant_measurement_category_settings` | Per-tenant enable/disable of categories |
| `tenant_measurement_unit_settings` | Per-tenant enable/disable/rename/override precision |
| `product_measurement_profiles` | Per-item: category_id, base_unit_id, sell_by_amount_eligible, default precision |
| `product_selling_units` | Per-item selling unit rows: unit_id, conversion_to_base, allows_fractional, min_qty, precision, optional `unit_price`, optional `cost_price` |
| `product_unit_conversion_versions` | Immutable version rows when conversion/price rules change |
| Line snapshots (columns on movements / invoice lines) | `selling_unit_id`, `entered_qty`, `conversion_to_base`, `base_qty`, `unit_price`, `conversion_version_id` |

### Compatibility strategy

| Existing column | After UOM |
|-----------------|-----------|
| `items.stock_qty` INTEGER | **Compatibility policy (mandatory):** Until mobile + POS UOM cutover, **do not** dual-write `stock_qty = round(stock_qty_base)`. Legacy clients must continue to sell/deduct only against the integer `stock_qty` balance. Fractional `stock_qty_base` (Phase B+) is inert for legacy deductors. A product is either **legacy-integer mode** (no fractional selling; integer ledger only) or **UOM mode** (after mobile/POS support). Overselling via rounded leftover is forbidden. |
| `invoice_items.quantity` INTEGER | Add nullable snapshot columns in later phases; legacy lines unchanged. |
| `unit_price` | Remains **money per entered selling unit** on the line |

**Default for existing products:** category = General/Retail, base unit = Piece (`pc`), single selling unit Piece @ 1:1, fractional off, sell-by-amount off. Zero behaviour change until merchant configures UOM **and** clients support UOM mode.

### Single stock deduction authority (Phase A unchanged)

Documented existing paths (must not be modified in Phase A):

1. **Flutter invoice save** — `InvoiceRepositoryImpl.saveInvoice` decrements `items.stock_qty` for `type == product`.
2. **POS approved cloud txn** — `pos.service.ts` decrements `items.stock_qty` and writes `INVENTORY_DEDUCTED` audit.

Later phases must introduce **one** authoritative transactional deduction operation (base-unit aware) and route both paths through it to prevent double deduction. Phase A does not change either path.

### Conversion & dimension rules

- Same-dimension conversions use product (or catalog default) factors (kg↔g, L↔ml).
- Packaging (carton/pack/dozen/gross) **always product-specific**.
- Cross-dimension (L↔kg) **forbidden** unless an explicit product density/conversion rule exists.
- Changing a conversion creates a **new version**; old invoice/stock lines keep their snapshotted factor.

### Pricing engine

1. Base-unit list price (`price` on item = price per base unit by default).
2. Optional `product_selling_units.unit_price` override.
3. If no override: `line_price = base_price × (entered_qty in base) / 1` i.e. proportional from base.
4. Sell-by-amount: `qty_base = amount / price_per_base` (exact decimal), then confirm.
5. Cost/margin from cost per base (and optional unit cost overrides).

### Stock ledger

Authoritative balance = sum of normalized base movements (or `stock_qty_base` maintained transactionally with row lock).

Movement types: initial, purchase/stock-up, sale, sale return, purchase return, adjust, damage, transfer, count.

Each movement stores: original unit, entered qty, factor, base qty, version id, actor, tenant.

### Invoice/POS UX

- Tap → add by quantity (unit picker if multiple selling units).
- Long-press **or** ⋮ menu on eligible weight/volume items → Sell by Amount sheet (budget → calculated qty → confirm).
- Server (or authoritative local inventory service offline) validates conversion, precision, min qty, and stock sufficiency in **base**.

### Permissions

| Permission | Action |
|------------|--------|
| `catalog.uom.manage` | Enable categories/units, custom units, precision |
| `catalog.uom.configure_product` | Set product base/selling units & conversions |
| `catalog.price.override` | Line/unit price overrides (optional; reuse/extend existing cost/price locks) |

Mobile continues password gate for stock edits until finer ACL is wired; API enforces `catalog.uom.*`.

---

## 3. Migration plan

### Naming

- **Phase A (done):** `20261206000000_uom_measurement_catalog_phase_a.sql`
- Later: `…_uom_product_profiles.sql`, `…_uom_transaction_snapshots.sql`

### Steps

1. **Phase A:** Create catalog + tenant settings tables; seed 10 categories + complete unit catalog; RLS; **do not** alter `items` / invoices / POS.
2. Categories default **enabled** when no tenant override row exists.
3. **Phase B+:** product profiles / selling units / conversion versions.
4. **Phase B+ stock:** add `stock_qty_base` only under legacy-integer compatibility policy (**no** `stock_qty = round(stock_qty_base)` dual-write for legacy sellers).
5. **Phase C+:** invoice/stock movement snapshot columns.
6. **Rollback Phase A:** drop the four new UOM tables only.

### Flutter Drift

New schema version mirroring cloud columns needed offline; sync payload extended in catalog bulk-sync without allowing devices to rewrite conversion versions after web publish (align with existing price lock policy).

### Deploy restriction

Migrations applied to **staging first** only after explicit approval. No production apply in this workstream unless separately authorized.

---

## 4. Implementation plan (phased)

| Phase | Scope | Primary surfaces |
|-------|--------|------------------|
| A | Catalog seed + tenant settings API + Admin “Units of Measurement” page | `invify-backend`, `invify-admin` |
| B | Product profile API + Flutter `ItemFormDialog` UOM section + Admin product form | Flutter stock, admin ProductsAdapter |
| C | Decimal base stock + movement snapshots + stock-up/returns/POS deduct paths | Drift, `inventory.service`, `pos.service`, invoice repo |
| D | Pricing engine (base + overrides) + margin helpers | shared calc module (Dart + TS twin or single formula doc + dual impl) |
| E | Invoice/POS: unit picker, fractional qty, sell-by-amount + long-press/⋮ | `create_invoice_page.dart` |
| F | Reports/receipts show unit labels; low-stock on base | stock history, inventory report, print |
| G | Tests (20 categories from brief) + acceptance checklist | backend Jest + Flutter tests |

### Shared calculation module (required)

Implement once as pure functions in:

- `invify-backend/src/services/uom/` (authoritative for API/POS)
- `lib/features/stock/domain/uom/` (offline parity)

Functions: `toBase`, `fromBase`, `qtyFromAmount`, `lineTotal`, `assertCompatibleDimension`, `roundQty(precision)`.

Use decimal library (`decimal.js` / `decimal` Dart) — **no raw double** for qty×price.

### Out of scope for v1 (explicit)

- Automatic density L↔kg without product rule
- Rewriting historical lines when ratios change
- Making Price a measurement category
- Changing Paystack/payment behaviour
- Auto production deploy

### Seed catalog (Phase A)

Authoritative seed lives in `invify-backend/src/services/uom/uom-seed.ts` (10 categories, complete unit/abbreviation catalog; Price excluded). Migration embeds the same seed.

---

## 5. Risk assessment

| Risk | Impact | Mitigation |
|------|--------|------------|
| Integer→decimal stock breaks sync/clients | High | **No round dual-write.** Legacy-integer mode until mobile/POS UOM; UOM mode gated |
| Double-rounding money errors | High | Decimal math; store money as minor units or NUMERIC; tests for 0.3 kg / ₦600 |
| POS + Flutter double deduct | High | Keep single deduct path semantics; base-qty only; concurrency tests with row locks |
| Conversion edit rewrites history | High | Immutable versions + line snapshots |
| Incompatible unit mix (ml on kg product) | Medium | Dimension codes on units; server reject |
| Offline/online formula drift | High | Shared test vectors for Dart and TS |
| Catalog publish locks vs device stock | Medium | Extend lock policy: devices update `stock_qty_base` only, not conversions |
| Admin/mobile UX complexity | Medium | Progressive disclosure; defaults Piece |
| Large migration on `invoice_items` | Medium | Additive columns + backfill; staged rollout |
| Missing full seed list | Low/Med | Draft seed + replace before release freeze |

---

## 6. Acceptance mapping

| Criterion | Plan coverage |
|-----------|----------------|
| Admin configure categories | Phase A |
| Add Product reflects enabled categories | Phase B |
| Unit selection follows category | Phase B |
| Multiple selling units + product conversions | Phase B/C |
| Stock accurate in base | Phase C |
| Fractional + sell-by-amount | Phase E |
| Invoice/receipt units & prices | Phase E/F |
| Returns restore correctly | Phase C |
| History immutable | Phase C versions |
| Existing products keep working | Backfill Piece 1:1 |
| Tests | Phase G |

---

## 7. Implementation readiness verdict (pre-code)

**UOM_IMPLEMENTATION_BLOCKED** until implementation starts — plan and audit complete.

After code lands, expected interim verdict: **UOM_IMPLEMENTATION_PARTIAL** until Flutter + admin + migrations + the 20 test themes pass on staging.

**Not** production-ready from local tests alone.

---

## 8. Next action

1. Confirm or supply the authoritative unit seed list.  
2. Authorize Phase A coding (schema + admin settings + API) in this worktree without deploy.  
3. Implement B→G with tests; report files, migration names, results, blockers.
