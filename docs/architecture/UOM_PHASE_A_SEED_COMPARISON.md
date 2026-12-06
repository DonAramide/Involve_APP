# UOM Phase A — Seed Comparison Report

**Source of truth:** supplied Invify unit list (10 categories)  
**Seed module:** `invify-backend/src/services/uom/uom-seed.ts`  
**SQL:** `20261206000000_uom_measurement_catalog_phase_a.sql` (generated from the same TS seed)  
**Expected fixture:** `uom-expected-catalog.ts`

| Category | Expected | Seeded | Missing | Abbr mismatches | Notes |
|--|--:|--:|--|--|--|
| General / Retail Units | 25 | 25 | none | none | |
| Weight / Mass Units | 7 | 7 | none | none | Metric Ton → `tonne` |
| Liquid / Volume Units | 16 | 16 | none | none | |
| Length / Distance Units | 10 | 10 | none | none | |
| Area Units | 9 | 9 | none | none | `mm²`/`cm²`/`m²`/`km²` preserved |
| Construction / Building Materials | 20 | 20 | none | none | Cement Bag kept distinct from Bag |
| Food / Agricultural Units | 19 | 19 | none | none | Spec listed Bunch×2 & Basket×2 → deduped; Tubber→Tuber |
| Packaging / Wholesale Units | 18 | 18 | none | none | |
| Automotive / Spare Parts Units | 12 | 12 | none | none | |
| Services / Time-Based Units | 13 | 13 | none | none | |
| **Total** | **149** | **149** | **0** | **0** | Price excluded |

Normalization applied (valid units retained):

- Food duplicate Bunch / Basket rows collapsed to one each.
- Food `Tubber` spelling corrected to `Tuber` (abbr `tuber`); `Tub` retained.

SQL ↔ TypeScript identity verified by automated test (`SQL migration seed stays identical to TypeScript seed`).
