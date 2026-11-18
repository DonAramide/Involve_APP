# Full Implementation Integration Audit

**Date (UTC):** 2026-11-18  
**Scope:** Institution branding + global theme + finance analytics + interactive KPI cards + RexConnect/Mode B preservation  
**Production:** NOT authorized  
**Staging target:** `https://staging.invify.org`

---

## Executive finding

No single worktree is a clean, complete A–E release candidate. Branding-only SHA `465597c4` (and local `a5306114`) are **insufficient** for this full release.

| Feature | Best source | Branch / SHA | State | Tests | Integration status |
|---|---|---|---|---|---|
| A Institution Branding | `C:\dev\_wt_invify_branding` | `feat/institution-white-label-branding` / `465597c4` | **Complete (committed)** | Backend 5/5, Admin UI 3/3 | Base for integration |
| B Global Light/Dark/System | `C:\dev\_wt_invify_rexconnect` (dirty WIP) | HEAD `92db03a8` + dirty | **Complete as dirty WIP** | `theme-appearance.test.ts` (untracked) | Must curated-port |
| C Finance Analytics UI | `C:\dev\Involve_APP_health` (dirty WIP) | HEAD `4cdfc54a` + dirty | **Complete as dirty WIP** | `hmo-finance-analytics-ui.test.ts` | Must curated-port |
| D Interactive KPI Cards | `C:\dev\_wt_invify_rexconnect` (dirty WIP) | HEAD `92db03a8` + dirty | **Complete as dirty WIP** | KPI admin + backend tests (untracked) | Must curated-port |
| E RexConnect inactive | `_wt_invify_rexconnect` / branding tip | `92db03a8` ⊂ `465597c4` | **Complete (committed)** | `rexconnect-host.test.ts` | Preserve |
| Existing HMO / Mode B | Mode B → RexConnect lineage | `47de10a6` → `92db03a8` | Deployed baseline | Existing suites | Preserve |

---

## Staging baseline lineage

```
47de10a6  staging/mode-b-release-20261116
    ↓
92db03a8  feat/rexconnect-iso-tcp  (BLK-RC-LIVE-IO, inactive)
    ↓
465597c4  feat/institution-white-label-branding
```

**Integration base SHA (approved):** `465597c48884edd60ea071306dc1f3922f9ec3b7`

Parallel / wrong bases (do not use as release tip):
- `a5306114` — branding on `4869b673` (no RexConnect)
- `4cdfc54a` — VA routing tip (no Mode B / RexConnect ancestry)
- Dirty `Involve_APP_health` wholesale (~248 files) — excluded

---

## Source paths to curated-include

### A — Branding (already in base `465597c4`)
- `invify-backend/src/modules/agent-portal/services/institution-branding.ts`
- `invify-admin/src/pages/admin/components/InstitutionBrandIdentityFields.vue`
- `invify-admin/src/composables/useInstituteBranding.js`
- Route `/admin/institute` + `/admin/agents` redirect

### B — Global theme (from `_wt_invify_rexconnect` dirty)
- `invify-admin/src/components/ThemeAppearanceSelector.vue`
- `invify-admin/src/composables/useOperatorPreferences.js` (appearance)
- Layout wiring: `MainLayout.vue`, `AgentLayout.vue`, `TenantLayout.vue`
- `invify-admin/tests/theme-appearance.test.ts`
- Coexist with institution branding CSS vars; do not invert colours

### C — Finance analytics (from `Involve_APP_health` dirty only)
- `invify-admin/src/pages/agent/components/HmoFinanceAnalyticsPanel.vue`
- `AgentDashboardPage.vue` wiring
- Backend `GET /api/agent/finance-analytics` (+ controller/read-model if present)
- `invify-admin/tests/hmo-finance-analytics-ui.test.ts`
- Keep `FEE_ORCHESTRATION_LIVE=false`, `FEATURE_REAL_MONEY_PAYOUTS=false`

### D — Interactive KPI cards (from `_wt_invify_rexconnect` dirty)
- `HmoInstitutionPortalView.vue` (12 cards)
- `HmoKpiDetailDrawer.vue`
- Backend `kpi-details` route/controller/service
- Tests: `hmo-kpi-interactive-cards.test.ts`, `hmo-kpi-details.test.ts`

### E — RexConnect (already in base)
- `invify-backend/src/services/rexconnect-host.ts` (`BLK-RC-LIVE-IO`)
- Do not activate; do not inject production keys

---

## Explicitly excluded

- Wholesale `Involve_APP_health` dirty (Flutter/Android/school-gate/monetisation/APKs)
- Wholesale `Involve_APP` / `_wt_invify_release_2026` dirty
- `_wt_invify_branding_local` as base (wrong ancestry)
- Deploy artifact folders (`_branding_staging_deploy`, `_rexconnect_*`, `_mode_b_deploy`)
- Optional branding-column SQL auto-apply
- Production paths / production DB / production restart

---

## Conflicts / risks

1. **Two theme systems:** institute `useInstituteAppearance` vs global `ThemeAppearanceSelector` / operator prefs — integrate with one appearance owner + branding CSS vars.
2. **KPI vs Finance split** across dirty trees on different bases — curated port onto `465597c4` only.
3. **Duplicate branding** untracked in health — ignore once base is branding tip.
4. Live staging may already be on branding release `20261118T0500Z-465597c4`; full release must produce a **new** immutable SHA after B/C/D integration.

---

## Integration plan

1. Create branch `release/full-implementation-staging` from `465597c4` in a clean worktree.
2. Curated-port B (theme) + D (KPI) from rexconnect dirty tree.
3. Curated-port C (finance analytics) from health dirty tree.
4. Resolve conflicts deliberately; preserve RexConnect + Mode B + branding.
5. Build + run automated tests locally.
6. Record local acceptance; only then staging deploy.
7. Production remains untouched.

---

## Gate

| Gate | Status |
|---|---|
| Blind merge of dirty health | **Forbidden** |
| Branding-only deploy as “full release” | **Forbidden** |
| Ready to start curated integration from `465597c4` | **Yes** |
| Ready for staging deploy | **No** until B/C/D integrated + local acceptance |
