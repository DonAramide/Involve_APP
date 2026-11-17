# RexConnect Production Deployment Plan

**Date:** 2026-11-17  
**Target:** Controlled production deploy of **inactive** RexConnect hostCode  
**Does not include:** secret injection, activation, live I/O, purchases, Mode B changes  

---

## 1. Preconditions (owner must authorize)

1. Explicit **production deployment authorization** for RexConnect inactive code.  
2. Git commit of Phase 1A–2 work on `feat/rexconnect-iso-tcp` → record immutable SHA.  
3. Confirm Mode B staging release remains on its own path (no shared cutover).  
4. Confirm production rollback window and on-call owner.

---

## 2. Build evidence (to capture at authorize time)

| Artifact | How |
|---|---|
| Commit SHA | `git rev-parse HEAD` after commit |
| Tree hash / tag | Optional `rexconnect-prod-prep-<UTC>` tag |
| Backend lock fingerprint | `package-lock.json` SHA256 (current prefix `B801FAAF0730CEB3`) |
| Admin build | Existing production admin build pipeline |
| Test evidence | Re-run suites in §4; attach log |

Pre-auth local evidence: **69 tests passed** (RexConnect + POS + secrets).

---

## 3. Deployment sequence (when authorized)

1. **Freeze** worktree → commit + push feature branch (or release branch cut).  
2. Build backend/admin artifacts from that SHA only.  
3. Deploy backend/admin to **production** paths using the existing production release procedure (not Mode B `/srv/invify/staging`).  
4. Ensure RexConnect host row remains **`isActive: false`**, not in `activeHost` / failover as sole live path.  
5. Do **not** set `REXCONNECT_ALLOW_PRODUCTION_KEYS=true` yet.  
6. Do **not** inject vault secrets in this deploy step unless a **separate** injection authorization exists.  
7. Production health checks (§5).  
8. Confirm NIBSS routing unchanged.  
9. Stop — await separate connectivity/activation authorization.

---

## 4. Regression gate (must pass before cutover)

```text
jest --runInBand \
  test/rexconnect-key-crypto.test.ts \
  test/rexconnect-host.test.ts \
  test/pos.service.test.ts \
  test/pos-secrets.remediation.test.ts \
  test/pos-secrets.r7-mask-preservation.test.ts
```

Optional: existing Quasar unit suites if in CI matrix for the release SHA.

---

## 5. Production health checks (post-deploy, no RexConnect traffic)

| Check | Expect |
|---|---|
| Production `/livez` / `/readyz` | 200 |
| Admin POS Gateway loads | Host card `rexconnect` visible, **disabled** |
| `GET` routing config (sanitized) | `rexconnect` present; no plaintext keys |
| Active POS host | Existing production host (e.g. NIBSS/express_pay) unchanged |
| Mode B staging | Unaffected |
| No RexConnect TCP | Confirmed by policy + live-I/O hard block |

---

## 6. Activation controls (remain off after deploy)

| Control | State after deploy |
|---|---|
| `rexconnect.isActive` | `false` |
| Live purchase / key exchange / ISO | Blocked (`BLK-RC-LIVE-IO`) |
| Vault PRODUCTION resolve | Gated (`REXCONNECT_ALLOW_PRODUCTION_KEYS`) |
| Device IP/port override | Forbidden |
| TLS verify policy | Explicit required before any future TLS use |

---

## 7. Dependency note

`npm audit --omit=dev` reported 9 low/moderate transitive issues. Do not run `npm audit fix --force` during RexConnect cutover unless separately risk-accepted.

---

## 8. Related plans

- Rollback: `REXCONNECT_PRODUCTION_ROLLBACK_PLAN.md`  
- Config checklist: `REXCONNECT_PRODUCTION_CONFIGURATION_CHECKLIST.md`  
- Readiness: `REXCONNECT_PHASE_2_PRODUCTION_READINESS_REPORT.md`
