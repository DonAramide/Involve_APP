# UOM Flutter F2 — Pre-Implementation Findings

**Date:** 2026-12-06  
**Status:** Inspection complete — proceeding with **local/UI foundation only**

---

## Backend API dependency

| Capability | Status |
|---|---|
| Phase A catalog/settings (`/api/inventory/uom/*`) | **Present** (F1 consumes) |
| Product UOM profile / selling-unit cloud APIs | **Missing** — no routes, controllers, or Phase B migrations |
| Inventory `ItemDTO` / bulk-sync UOM fields | **Absent** |

**Decision:** Implement local Drift profiles + product form UI. Mark every saved profile `pendingCloudSync=true`. Do **not** invent HTTP endpoints or claim cloud sync. No new outbox ops without a verified contract.

---

## Current Flutter baseline

| Area | Finding |
|---|---|
| `Item` / `Items.stockQty` | `int` / SQLite `INTEGER` — must remain unchanged |
| `ItemFormDialog` | `AlertDialog`; stock `allowDecimal: false`; services hide stock |
| Item repository | Local CRUD only; no UOM APIs |
| Sync | Peer/delta + bulk-sync exist for items; **no** UOM profile fields |
| Drift | `schemaVersion` **101**; additive `_safeCreateTable` / `_safeAddColumn` |
| F1 cache | Tenant-scoped category/unit cache usable for pickers |
| Money/decimal | App uses `double` + `CurrencyFormatter.roundMoney`; **no** general Decimal package |
| Feature flags | No UOM feature flag |

---

## F2 implementation plan (authorized scope)

1. Additive Drift **102**: `product_uom_profiles`, `product_selling_units` (TEXT decimals).
2. Domain validation + exact decimal string helpers (no `REAL` for factors/qty).
3. Local profile repository (tenant-scoped); save atomically with item when possible.
4. Expandable UOM section in `ItemFormDialog` (products only); catalog via F1 repo.
5. Fractional config is **setup only** — no invoice/POS/deduction changes.
6. Pending-sync banner; never show “synced to cloud”.
7. Tests + report; stop after F2.

## Stop conditions checked

| Condition | Assessment |
|---|---|
| Product model can host profile? | Yes — sidecar tables by `item_id` + `tenant_id` |
| Backend profile API missing? | Yes — **documented; local-only** |
| Destructive migration needed? | No — additive 101→102 |
| Exact decimal possible? | Yes — TEXT + validated decimal strings / scaled ints |
| Tenant isolation? | Yes — `tenant_id` on profile rows |
| Would break stock/invoice? | Avoided — `stock_qty` INTEGER untouched; no TX path changes |
