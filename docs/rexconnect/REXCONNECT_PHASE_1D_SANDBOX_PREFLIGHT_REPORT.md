# RexConnect Phase 1D — Sandbox Preflight Report

**Date:** 2026-11-16 (reconciled **Phase 1E** 2026-11-17)  
**Phase:** Pre-flight only — **no** TCP, TLS handshake, key exchange, ISO transmit, purchase, deploy, migration, or restart  

---

## Phase 1E reconciliation note

GA/Accelerex owner confirmation records that RexConnect **protocol** follows NIBSS (TLS, ISO, framing, key exchange, XOR/KCV). That does **not** create a sandbox:

- Supplied credentials are explicitly **production**.
- **No** RexConnect sandbox credentials or sandbox endpoint have been confirmed.
- Do **not** invent sandbox config; do **not** inject production secrets into STAGING vault.

Sandbox connectivity remains blocked. See `REXCONNECT_PHASE_1E_VENDOR_CONFIRMATION_REPORT.md`.

---

## Final verdict (sandbox track)

# `BLOCKED_SANDBOX_CREDENTIALS`

Secondary blockers also open (do not clear this phase alone):

- **Endpoint:** no sandbox endpoint confirmed → `BLOCKED_ENDPOINT_CONFIRMATION`
- **TLS (sandbox cert probe):** not applicable without sandbox; production TLS follow-NIBSS is protocol-confirmed but live handshake unauthorized

This is **not** authorization for sandbox or production connectivity.

---

## 1. Implementation verification

| Check | Result |
|---|---|
| Branch | `feat/rexconnect-iso-tcp` |
| Worktree | `C:\dev\_wt_invify_rexconnect` |
| Git HEAD commit | `47de10a6c7faf03620efe927400e0491aface657` (baseline; Phase 1A–1C changes remain **uncommitted** working tree) |
| Phase 1C implementation present | Yes — `rexconnect-host.ts`, `rexconnect-key-crypto.ts`, `rexconnect-key-vault.ts`, POS/admin wiring |
| SEC-RC-01 post-merge activation | **Present** — `assertRexConnectRoutingSelectionOrThrow` |
| SEC-RC-02 device IP/port override | **Present** — `resolveRexConnectTransportEndpoint` |
| SEC-RC-03 vault + XOR/KCV | **Present** — `assertRexConnectVaultKeysVerifiedOrThrow` / crypto module |
| SEC-RC-04 TLS verify policy | **Present** — explicit `tlsRejectUnauthorized` required when `tlsMode=tls` |
| NIBSS defaults / behaviour | **Unchanged** — NIBSS host row + `applyNibssHostDefaults` / `DEFAULT_NIBSS_*` still NIBSS-only |
| Mode B worktree | `staging/mode-b-release-20261116` @ `47de10a6` — **no RexConnect code changes** |
| Production | Untouched |

### Regression re-run (local)

```text
jest --runInBand test/rexconnect-key-crypto.test.ts test/rexconnect-host.test.ts
                 test/pos.service.test.ts test/pos-secrets.remediation.test.ts
→ Test Suites: 4 passed
→ Tests: 57 passed
```

---

## 2. Sandbox credentials (IntegrationVault)

Presence probe (metadata only — **no secret values printed**):  
`scripts/_rexconnect_vault_presence_probe.ts`

| Item | Status |
|---|---|
| Designed refs | `keyComponent1`, `keyComponent2`, `kcvExpected` under service `rexconnect`, env `STAGING` |
| Vault reachable | **Yes** |
| `service_identifier=rexconnect` | **Not found** |
| `keyComponent1` STAGING present | **No** |
| `keyComponent2` STAGING present | **No** |
| `kcvExpected` STAGING present | **No** |
| PRODUCTION keys present | **No** (and not used) |
| Local XOR + KCV against vault material | **Not performed** — components absent; activation would fail closed |
| Synthetic crypto suite | **PASS** (non-secret vectors only) |

**Fail-closed:** Activation requiring vault verify cannot succeed until owner injects sandbox components via approved ops path (not chat/git).

→ Primary verdict: **`BLOCKED_SANDBOX_CREDENTIALS`**

---

## 3. Sandbox endpoint confirmation

| Item | Status |
|---|---|
| Owner/vendor material | Single RexConnect IP + TCP port labels exist (values omitted) |
| Explicit “sandbox” vs “production” label | **Missing** in available evidence |
| Default routing host IP/port for `rexconnect` | Empty / `0` (inactive) — no hardcoded NIBSS IP copied |
| Inference from IP/port | **Forbidden** by policy — not done |

→ Would block as **`BLOCKED_ENDPOINT_CONFIRMATION`** even after credentials land.

---

## 4. TLS preflight

| Item | Status |
|---|---|
| NIBSS reference transport | `sslEnabled: true` on NIBSS host defaults; Quasar `iso_tcp` supports `ssl` + `tls_reject_unauthorized` |
| Owner “same pattern as NIBSS” | Supports intending TLS for RexConnect, but does **not** replace an explicit sandbox cert policy |
| Sandbox certificate inspection | **Not done** — would require TLS handshake (forbidden in Phase 1D) |
| Configured `tlsMode` on default RexConnect host | `unspecified` |
| Configured `tlsRejectUnauthorized` | `null` (fails closed if activation attempted under `tls`) |
| Insecure TLS→plaintext fallback | Still rejected by validators |

→ Would block as **`BLOCKED_TLS`** until: explicit sandbox TLS mode + `tlsRejectUnauthorized` decision, and (when authorized) cert validation evidence from a controlled handshake.

---

## 5. Key-exchange readiness (vs NIBSS sequence)

NIBSS reference: `MposKeyExchangeService.performKeyExchange`

| Step | Code | NIBSS | RexConnect Phase 1D |
|---|---|---|---|
| ZMK = XOR(comp1, comp2) | `buildZmk` / `rexconnect-key-crypto` | Verified | **Locally implemented**; vault-backed verify pending secrets |
| Combined KCV (6 hex) | Encrypt zeros / owner confirm | Pattern | **Locally implemented** |
| 9A TMK download | Network mgt | Implemented on device path | Owner: “same pattern” — **live sequence not executed**; byte-level host identity still wants sandbox confirmation |
| 9B TSK | Network mgt | Implemented | Same — **not executed** |
| 9G TPK | Network mgt | Implemented | Same — **not executed** |
| 9C Parameters + MAC | Network mgt | Implemented | Same — **not executed** |
| Live socket / SSL channel | `PostChannel` + optional SSL | Used for NIBSS | **Blocked** (`BLK-RC-SANDBOX`) |

**Owner-confirmed contract coverage:** dual components, XOR, 32-char key, 6-char KCV, same payment/key-exchange **pattern** as NIBSS.  

**Still requiring explicit sandbox authorization / confirmation before live steps:** opening TCP/TLS to the host, executing 9A/9B/9G/9C against RexConnect, and treating responses as certified.

---

## 6. Checklist to reach `READY_FOR_EXPLICIT_SANDBOX_CONNECTIVITY_AUTHORIZATION`

1. Inject sandbox `keyComponent1` / `keyComponent2` / `kcvExpected` into IntegrationVault (`rexconnect` / `STAGING`) via approved ops; re-run presence + XOR/KCV verify **without** printing secrets.  
2. Owner/vendor written confirmation that the configured IP:port is **sandbox** (not production).  
3. Set explicit RexConnect `tlsMode` and `tlsRejectUnauthorized` for sandbox; document cert expectation (full verify preferred).  
4. Separate written authorization to clear `BLK-RC-SANDBOX` for connectivity / key-exchange testing only.

---

## 7. Explicit non-actions this phase

- No TCP connection or port probe  
- No TLS handshake / certificate fetch  
- No ISO8583 / key-exchange / purchase  
- No deployment, migration, service restart  
- No Mode B or production changes  
- No secret values printed or requested in chat  

---

## Stop

Await **explicit sandbox connectivity authorization** after credentials, endpoint labeling, and TLS policy are cleared.
