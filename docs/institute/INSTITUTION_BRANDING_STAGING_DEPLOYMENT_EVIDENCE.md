# Institution White-Label Branding — Staging Deployment Evidence

**Verdict:** `STAGING_DEPLOYMENT_NOT_STARTED`  
**Date (UTC):** 2026-11-18  
**Readiness reference:** `docs/institute/INSTITUTION_BRANDING_RELEASE_READINESS.md`

---

## Why deployment did not start

Phase A gate `NOT_READY_FOR_DEPLOY`:

1. Branding is **not** on the live staging immutable SHA `92db03a8a9839fc40857b2539aca6e75131a8ac6`.
2. Branding remains **uncommitted** inside `Involve_APP_health`, mixed with large unrelated WIP.
3. Authorization forbids deploying unrelated POS / RexConnect / finance / VA / HMO changes with this feature.
4. No branding-only immutable commit SHA existed at audit time on the staging baseline.
5. Per release rules: do not deploy incomplete/unverified functionality; do not assume results.

A clean port worktree was opened at `C:\dev\_wt_invify_branding` (`feat/institution-white-label-branding` from `92db03a8`) to create that SHA before any cutover.

---

## Pre-deploy observations (read-only)

| Item | Evidence |
| --- | --- |
| Staging domain | `https://staging.invify.org` |
| Staging `/api/livez` | HTTP **200** |
| Staging `/api/readyz` | HTTP **200** |
| Current staging release lineage | RexConnect inactive deploy `20261117T1630Z-92db03a8` (see RexConnect staging evidence) |
| Rollback target (pre-branding) | Prior staging release / `staging/previous` → `20261116T1158Z-47de10a6` lineage |
| Production touched | **No** |
| Migration applied | **No** (N/A for metadata path) |

---

## Staging verification matrix (not executed)

| Check | Result |
| --- | --- |
| Deploy new release directory | Not started |
| Backend/admin artifact SHA256 | N/A |
| `/admin/institute` loads | Not tested on staging (feature absent on live SHA) |
| HEX picker / invalid HEX | Not tested on staging |
| Branding persistence | Not tested on staging |
| Two-institution colour isolation | Not tested on staging |
| Light/Dark/System | Not tested on staging |
| HMO / Mode B regression | Not tested post-branding (pre-state healthy) |

---

## Production

**Prohibited** while staging verdict is `STAGING_DEPLOYMENT_NOT_STARTED`.

---

## Next actions

1. Complete branding-only commit on `feat/institution-white-label-branding`.
2. Re-run branding automated tests on that SHA.
3. Build + deploy staging release; fill this evidence file with fingerprints, restart proof, screenshots, and acceptance verdict.
