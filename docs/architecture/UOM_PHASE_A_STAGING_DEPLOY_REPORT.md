# Invify UOM — Phase A Staging Deploy Report

**Verdict: `UOM_PHASE_A_STAGING_DEPLOY_PASS`**

Staging only. Production untouched. No migration applied on the VPS (owner-applied in Supabase before deploy).

---

## Release

| Field | Value |
|--|--|
| Release | `20261206T1532Z-uom-phase-a` |
| Path | `/srv/invify/staging/releases/20261206T1532Z-uom-phase-a` |
| Previous staging | `/srv/invify/staging/releases/20261204T2211Z-intellifin2` |
| Scope | backend + admin |
| Mode | B (`/srv/invify/staging`) |
| Migration | `20261206000000_uom_measurement_catalog_phase_a.sql` (owner-applied in Supabase) |
| Built at (UTC) | `2026-12-06T15:36:24Z` |

### Artifact digests (cutover manifest)

| Artifact | SHA-256 |
|--|--|
| backend tgz | `e51735ab3a574eda9092185022c7d3b3d5c61c785c208c194f58df3c0c1397ef` |
| admin tgz | `0f0279492e618f97fb990b91577c0d018ced08e73ba2d1390f5ade99c80475ea` |
| backend `app.js` | `0e1ac3203b908ba8db7e6cfa4f2f7b87e1257826d1972c6144039fa825192c45` |
| admin `index.html` | `7d250ced535a6026c673025b29cc2b684e86d4af500d7a47d2bb032ba6f6562f` |

---

## Cutover & restart

1. Uploaded backend/admin tarballs; extracted under the release dir; `npm ci --omit=dev` in release backend.
2. Symlink flip: `staging/previous` → intellifin2; `staging/current` → uom-phase-a.
3. Restarted **only** `invify-staging-backend.service` (via root; deploy NOPASSWD for systemctl was unavailable).
4. Start-candidate cwd resolves through `/srv/invify/staging/current/backend` → live process cwd is the UOM release.

| Check | Result |
|--|--|
| Running cwd | `/srv/invify/staging/releases/20261206T1532Z-uom-phase-a/backend` |
| Staging PID | `1322892` |
| `uom.service.js` in running tree | present |
| Staging `livez` / `readyz` | 200 / 200 |
| Production `livez` (:3005) | 200 |
| Production release dir | `production-20261205T223545Z-81f6137212e6-bannerfix` still present |
| Production unit | still active / untouched |

---

## Smoke

| Probe | Result |
|--|--|
| `GET http://127.0.0.1:3004/api/inventory/uom/settings` (no auth) | **401** `Missing or malformed Authorization header` |
| `GET https://staging.invify.org/api/inventory/uom/settings` (no auth) | **401** |
| Admin chunk | `UnitsOfMeasurementPage-DOZZSP18.js` present |
| Admin marker | `uom/settings` in `index-Te3JhRNz.js` |
| Public index assets | `assets/index-Te3JhRNz.js`, `assets/index-SeosSx6M.css` |

Unauthenticated 401 (not 404) with the process cwd on the UOM release confirms the Phase A route is loaded.

---

## Explicitly not done

- No production deploy / restart
- No new SQL apply on the VPS
- No Phase B APIs
- No invoice / POS / stock qty changes

---

## Rollback (staging only)

```bash
ln -sfn /srv/invify/staging/releases/20261204T2211Z-intellifin2 /srv/invify/staging/current
systemctl restart invify-staging-backend.service
```
