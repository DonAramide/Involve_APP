# RexConnect Production Rollback Plan

**Date:** 2026-11-17  
**Scope:** Undo a production deploy of inactive RexConnect code without disrupting NIBSS or Mode B  

---

## 1. Triggers

- Deploy health checks fail  
- Unexpected RexConnect activation or routing selection  
- Secret leakage / vault misconfiguration  
- NIBSS regression after release  
- Owner abort during cutover window  

---

## 2. Immediate containment (first 5 minutes)

1. Ensure `activeHost` is **not** `rexconnect`.  
2. Ensure RexConnect host `isActive=false` and removed from failover preference if accidentally enabled.  
3. Confirm `REXCONNECT_ALLOW_PRODUCTION_KEYS` is unset/false.  
4. Do **not** open investigative TCP to RexConnect.  
5. Preserve logs (without printing secrets).

---

## 3. Application rollback

1. Identify previous known-good production release SHA (pre-RexConnect).  
2. Redeploy that SHA via the standard production release procedure.  
3. Verify `/livez`, `/readyz`, POS history path, and NIBSS/express_pay routing.  
4. Confirm Mode B staging paths untouched.

If only admin UI shipped RexConnect cards: roll admin artifact to previous build independently if backend already safe.

---

## 4. Configuration rollback

| Item | Action |
|---|---|
| `pos_routing_configs` | Restore prior encrypted config version if RexConnect row was activated |
| IntegrationVault `rexconnect` | If PRODUCTION creds were injected under separate auth: rotate/disable per security ops — **do not** dump values |
| Env flags | Clear `REXCONNECT_ALLOW_PRODUCTION_KEYS` |

---

## 5. Verification after rollback

| Check | Pass criteria |
|---|---|
| Production health | livez/readyz OK |
| NIBSS / prior active host | Transactions path healthy (no RexConnect selection) |
| Sanitized routing GET | No unexpected RexConnect activation |
| Mode B | Unchanged |
| No live RexConnect I/O | Confirmed |

---

## 6. Communication

Notify owner with: rolled-back SHA, time UTC, trigger, NIBSS status, confirmation that secrets were not printed.
