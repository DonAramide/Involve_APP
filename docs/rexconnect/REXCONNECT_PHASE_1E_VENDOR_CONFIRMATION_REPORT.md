# RexConnect Phase 1E — Vendor Confirmation Reconciliation

**Date:** 2026-11-17  
**Branch / worktree:** `feat/rexconnect-iso-tcp` @ `C:\dev\_wt_invify_rexconnect`  
**Baseline commit:** `47de10a6` (Phase 1A–1C implementation remains uncommitted working tree — preserved)  

---

## Final verdict

# `VENDOR_PROTOCOL_CONFIRMATION_RECORDED_PRODUCTION_ACCESS_BLOCKED`

Protocol pattern is recorded as owner-confirmed NIBSS-equivalent.  
Production access, sandbox access, and live host I/O remain **blocked**.

This is **not** independent byte-level host certification.  
This is **not** authorization to connect, inject secrets, purchase, or deploy.

---

## 1. Owner / GA-Accelerex confirmations recorded

| # | Confirmation | Documentation effect |
|---|---|---|
| 1 | Production credentials were supplied | Treat material as **PRODUCTION only** |
| 2 | Host connectivity follows existing NIBSS arrangement | Distinct RexConnect IP/port; same arrangement class |
| 3 | Transport follows NIBSS | Reuse NIBSS transport pattern via Quasar/`iso_tcp` |
| 4 | TLS follows NIBSS | Map to NIBSS TLS posture; keep explicit verify policy |
| 5 | Certificate trust follows NIBSS | Do **not** weaken verification |
| 6 | Key exchange follows NIBSS (TMK/TSK/TPK/parameters) | Reference `MposKeyExchangeService` 9A/9B/9G/9C — not executed |
| 7 | ISO8583 dialect follows NIBSS | Prefer NIBSS path over legacy RexConnect-only builders |
| 8 | Message framing follows NIBSS | Reuse NIBSS/Quasar framing |
| 9 | Response-code handling follows NIBSS | Reuse existing mappers |
| 10 | Components combined with XOR | Already in `rexconnect-key-crypto` |
| 11 | Key representation 32 characters | Enforced locally |
| 12 | Combined KCV six characters | Enforced locally |

---

## 2. Documents updated

| File | Change |
|---|---|
| `REXCONNECT_PHASE_1B_VENDOR_EVIDENCE.md` | Checklist reconciled; production vs sandbox called out |
| `REXCONNECT_ISO_DIALECT_COMPARISON.md` | Dialect decision → follow NIBSS (owner-confirmed) |
| `REXCONNECT_PHASE_1B_QUASAR_COMPATIBILITY.md` | Compatibility matrix updated for Phase 1E |
| `REXCONNECT_PHASE_1B_READINESS_DECISION.md` | Protocol gates recorded closed; access still blocked |
| `REXCONNECT_PHASE_1D_SANDBOX_PREFLIGHT_REPORT.md` | Sandbox remains blocked; production creds ≠ sandbox |

---

## 3. Implementation architecture (no second engine)

Reference the existing tested **NIBSS** path for:

- Key exchange sequence  
- XOR + KCV  
- TLS / TCP framing  
- ISO8583 / MAC / DE55  
- Response parsing / transaction lifecycle  

Keep **independent** RexConnect:

- `hostCode = rexconnect`  
- Own IP, port, TLS flags, terminal/merchant profile, vault refs, activation state  

Do **not** copy NIBSS production IP/port/CTMK into RexConnect.  
Preserve SEC-RC-01…04 remediations. Live purchases remain disabled.

---

## 4. Production credentials — handling rules

Supplied RexConnect credentials are **production**.

| Forbidden | Required |
|---|---|
| STAGING IntegrationVault | Future **PRODUCTION** vault only, under separate auth |
| Source control / fixtures / reports / chat / logs | Owner-controlled injection via approved ops |
| Retrieval or injection in Phase 1E | Wait for production onboarding authorization |

Phase 1D vault probe already showed **no** `rexconnect` service and no STAGING keys — leave it that way for production material.

---

## 5. Future production provisioning procedure (not executed)

When separately authorized:

1. Confirm production endpoint IP/port in RexConnect host config (never NIBSS defaults).  
2. Set `tlsMode` / `sslEnabled` to match NIBSS TLS pattern; set **explicit** `tlsRejectUnauthorized` (prefer `true`; only set `false` with written security decision).  
3. Register IntegrationVault service `rexconnect`, environment **`PRODUCTION`** only.  
4. Add credentials `keyComponent1`, `keyComponent2`, `kcvExpected` via approved ops (not chat).  
5. Run presence probe + XOR/KCV verify **without printing secrets**.  
6. Keep `REXCONNECT_ALLOW_PRODUCTION_KEYS` gated until connectivity auth.  
7. Only then authorize controlled production key-exchange / connectivity tests — still fail closed on KCV/TLS/config errors.  
8. Never dual-write the same production secrets into STAGING.

---

## 6. Sandbox status

| Item | Status |
|---|---|
| Sandbox credentials | **Not confirmed** |
| Sandbox endpoint | **Not confirmed** |
| Invented sandbox config | **Forbidden** |
| Sandbox connectivity | **Blocked** |

---

## 7. Security preservation

| Control | Status |
|---|---|
| SEC-RC-01 post-merge validation | Kept |
| SEC-RC-02 no device IP/port for RexConnect | Kept |
| SEC-RC-03 vault + KCV verify path | Kept (production secrets not loaded this phase) |
| SEC-RC-04 explicit TLS verify | Kept — not weakened |
| Live purchase / host I/O | Blocked |

---

## 8. Explicit non-actions this phase

- No TCP connection, TLS handshake, key exchange, ISO8583 transmission  
- No production or sandbox purchase  
- No staging/production deploy, migration, restart  
- No Mode B modification  
- No production secret retrieval or injection  
- Phase 1A–1C worktree changes preserved (not reset)

---

## Stop

Await **separate production onboarding and connectivity authorization**.
