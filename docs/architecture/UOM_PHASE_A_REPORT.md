# Invify UOM — Phase A Completion Report

**Verdict: `UOM_PHASE_A_PASS`**

Stopped for review. **No Phase B. No migration apply. No deploy. No stock/invoice/POS/payment changes.**

---

## Persistent store

| Concern | Implementation |
|--|--|
| Live controller | `UomController` → `UomService.getLive()` → **`SupabaseUomStore` only** |
| Memory store | Tests only (`UomService.useForTests` / `MemoryUomStore`) |
| Unavailable DB / missing tables | **`503` + `UOM_PERSISTENCE_UNAVAILABLE`** — no silent memory fallback |
| Category / unit / custom settings | Upserted into `tenant_measurement_*` / `measurement_units` (tenant-owned customs) |
| Multi-instance consistency | Shared Supabase tables (once migration applied) |
| Tenant isolation | Actor `tenantId` must match; customs filtered by `tenant_id`; system units `tenant_id IS NULL` |
| System catalog protection | CHECK `(is_system AND tenant_id IS NULL) OR (NOT is_system AND tenant_id IS NOT NULL)`; deactivate requires tenant-owned non-system |

---

## Migration review (`20261206000000_uom_measurement_catalog_phase_a.sql`)

| Check | Status |
|--|--|
| Four tables | Yes |
| PKs / FKs to tenants & categories/units | Yes |
| Unique system `(category_id, code)` / tenant `(tenant_id, category_id, code)` | Yes |
| Indexes on tenant settings | Yes |
| RLS enabled | Yes |
| System/custom ownership CHECK | Yes |
| Seed idempotency (`ON CONFLICT` upsert categories; units `DO NOTHING`) | Yes |
| Alters `items` / `invoice_items` / `stock_qty` | **No** |
| Applied to staging/prod | **No** (per authorization) |

Also includes `unit_type` (`discrete` \| `continuous`) for recommended discrete/continuous typing.

---

## Seed catalog

See `UOM_PHASE_A_SEED_COMPARISON.md`.

- **10** categories, **149** units  
- 0 missing vs supplied list  
- 0 abbreviation mismatches  
- TS seed ≡ SQL seed (automated)

---

## API behaviour (tested)

| Operation | Covered |
|--|--|
| GET settings | Yes |
| Enable/disable category | Yes |
| Enable-all / disable-all | Yes |
| Enable/disable unit + rename overrides + fractional/precision | Yes |
| Add / deactivate custom unit | Yes |
| Restart reload (shared persistent store instance) | Yes |
| Two-tenant isolation | Yes |
| Unauthorized role (cashier) | Yes |
| Persistence failure | Yes → 503 / `UOM_PERSISTENCE_UNAVAILABLE` |

---

## Builds & tests

| Gate | Result |
|--|--|
| Backend `tsc --noEmit` | **PASS** |
| Backend `uom-phase-a` | **10/10 PASS** |
| Backend `catalog-phase1` regression | **PASS** |
| Admin production `vite build` | **PASS** |
| Admin `uom-settings-phase-a` + sample suites | **PASS** |
| Full admin jest | **179 pass / 1 fail** — `hmo-finance-analytics-ui.test.ts` appearance assertion (pre-existing unrelated dirty worktree; **not** introduced by Phase A UOM files) |

---

## Changed-file inventory (Phase A hardening)

```
invify-backend/src/services/uom/uom-seed.ts
invify-backend/src/services/uom/uom-expected-catalog.ts
invify-backend/src/services/uom/uom-types.ts
invify-backend/src/services/uom/uom-store.ts
invify-backend/src/services/uom/uom.service.ts
invify-backend/src/services/uom/supabase-uom-store.ts
invify-backend/src/controllers/uom.controller.ts
invify-backend/src/routes/inventory.routes.ts
invify-backend/src/catalog/catalog-permissions.ts
invify-backend/scripts/generate-uom-migration-seed.cjs
invify-backend/supabase/migrations/20261206000000_uom_measurement_catalog_phase_a.sql
invify-backend/test/uom-phase-a.test.ts
invify-admin/src/api/index.js
invify-admin/src/router/routes.js
invify-admin/src/pages/inventory/UnitsOfMeasurementPage.vue
invify-admin/src/adapters/inventory/UnitsOfMeasurementAdapter.vue
invify-admin/tests/uom-settings-phase-a.test.ts
docs/architecture/UOM_ADVANCED_IMPLEMENTATION_PLAN.md
docs/architecture/UOM_PHASE_A_REPORT.md
docs/architecture/UOM_PHASE_A_SEED_COMPARISON.md
```

---

## Remaining risks

1. **Migration not applied** — live UOM APIs correctly return **503** until the Phase A migration is applied to a database.  
2. **RLS policies are permissive SELECT** (service role writes expected via backend) — tighten for direct client access in a later hardening pass if needed.  
3. Unrelated admin HMO appearance test failure remains in the dirty worktree.  
4. Product UOM / stock / POS still Phase B+.

---

## Deduction paths (unchanged)

1. Flutter invoice save → integer `stock_qty`  
2. POS approved txn → integer `stock_qty` + audit  

Compatibility policy remains: **no** `stock_qty = round(stock_qty_base)` dual-write for legacy clients.

---

## Final verdict

**UOM_PHASE_A_PASS**

Awaiting authorization before Phase B.
