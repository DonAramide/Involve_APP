# Institution White-Label Branding — Release Readiness

**Date (UTC):** 2026-11-18  
**Deploy branch:** `feat/institution-white-label-branding`  
**Base SHA:** `92db03a8a9839fc40857b2539aca6e75131a8ac6` (current staging RexConnect lineage)  
**Gate after branding-only port:** `READY_FOR_STAGING_BUILD` (staging cutover still pending evidence)

---

## 1. Completeness

| Item | Status |
| --- | --- |
| `/admin/institute` | Implemented + `/admin/agents` redirect |
| `/admin/agents/commissions` | Preserved |
| HEX picker + manual HEX | `InstitutionBrandIdentityFields.vue` |
| Persist branding | `agent_profiles.regulatory_metadata.branding` |
| Dashboard theming | `AgentLayout` + `useInstituteBranding` |
| Tenant isolation | Session agent only; client institution id ignored |
| Light/Dark/System | `useInstituteAppearance` + brand CSS vars |
| Migration | PREPARED only — **do not apply** for this release |

## 2. Automated tests on this branch

| Suite | Result |
| --- | --- |
| `invify-backend/test/institution-branding.test.ts` | **5/5 passed** |
| `invify-admin/tests/institution-branding-ui.test.ts` | **3/3 passed** |

## 3. Isolation from unrelated WIP

Branding ported onto clean `92db03a8` worktree `C:\dev\_wt_invify_branding`.  
Unrelated WIP in `Involve_APP_health` / `_wt_invify_rexconnect` was **not** included.

## 4. Remaining before production

1. Commit branding-only SHA (if not yet recorded below).
2. Build staging artifacts + deploy `/srv/invify/staging/releases/...`.
3. Complete staging acceptance evidence / screenshots.
4. Production blocked until staging accepted.

## 5. Migration

`docs/institute/20261118000000_institution_branding_columns.PREPARED.sql` — not in `supabase/migrations`; runtime uses metadata JSON.
