# RexConnect Phase 1A Implementation Report

**Verdict:** `PHASE_1A_IMPLEMENTATION_COMPLETE`  
**Date:** 2026-11-16  
**Authorization:** Option A · Option 2 · Isolated POS ISO TCP foundation only  
**Scope:** Non-network configuration, hostCode registration, fail-closed gates, tests, design docs  

---

## 1. Baseline selection

| Item | Value |
|---|---|
| Branch | `feat/rexconnect-iso-tcp` |
| Worktree | `C:\dev\_wt_invify_rexconnect` |
| Exact base commit | `47de10a6c7faf03620efe927400e0491aface657` |
| Base message | `fix(staging): omit customers.status from broadcast audience query` |
| Why selected | Clean tip containing current POS routing, Quasar `iso_tcp` / `executeIsoCardTransaction`, attempt persistence, and tenant-scoped POS routing after Mode B staging FA. Mode B staging branch was **not** used as the implementation baseline; Mode B worktree (`C:\dev\_wt_invify_staging_mode_b`, same commit) remains untouched by these code changes. |
| Isolation | Dedicated Git worktree + feature branch. No reset/clean/stash of other dirty trees. No push, deploy, migration, or host traffic. |

---

## 2. Architecture confirmation

- **Option A** — Direct POS → Invify `PosService` → Quasar ISO TCP → RexConnect ISO8583 host.
- **Option 2** — Dedicated `hostCode = rexconnect` (never reuse `nibss`).
- **Rejected** — Banking `PaymentProviderAdapter` / fabricated REST API.

Purchase transmission remains **blocked** until `BLK-RC-TLS` and `BLK-RC-ISO-DIALECT` are cleared by separate authorization.

---

## 3. Files created / modified

### Created

| File | Purpose |
|---|---|
| `invify-backend/src/services/rexconnect-host.ts` | Host identity helpers, TLS normalize/validate, fail-closed asserts, vault service id, client redaction |
| `invify-backend/test/rexconnect-host.test.ts` | Phase 1A unit + NIBSS/Mode-B isolation regression suite |
| `docs/rexconnect/REXCONNECT_PHASE_1_IMPLEMENTATION_REPORT.md` | This report |
| `docs/rexconnect/REXCONNECT_TLS_AND_TRANSPORT_REPORT.md` | TLS / transport findings (`BLK-RC-TLS`) |
| `docs/rexconnect/REXCONNECT_ISO_DIALECT_COMPARISON.md` | ISO dialect evidence (`BLK-RC-ISO-DIALECT`) |

### Modified

| File | Change |
|---|---|
| `invify-backend/src/types/pos.types.ts` | `PosHostCode` + `POS_HOST_CODES` include `rexconnect`; `rexconnectConfig` profile (secret refs only) |
| `invify-backend/src/services/pos.service.ts` | Default inactive RexConnect host; sanitize/redact; activation fail-closed; `processTransaction` live-purchase block; `hostFromCardMode` Option-2 identity |
| `invify-backend/src/services/pos-host-endpoint.ts` | Explicit comment: NIBSS IP/port defaults only when NIBSS selected |
| `invify-admin/src/pages/PosGatewayPage.vue` | RexConnect host card, editor (TLS mode + profile + secret refs), routing select allow-lists |

---

## 4. HostCode implementation

- Constant / type: `rexconnect` (`REXCONNECT_HOST_CODE`).
- Distinct from `nibss` in types, default routing hosts, admin UI, and endpoint resolution.
- Default host row: **inactive**, empty IP, port `0`, `tlsMode: 'unspecified'`, empty secret refs — no hardcoded host IP/port/keys.
- Activation / selection as active or failover host requires `assertRexConnectHostConfigOrThrow` (IP, port, terminal, merchant, location, currency, explicit TLS, all three secret refs).
- Live purchase path calls `assertRexConnectLivePurchaseAllowed()` → always throws in Phase 1A citing both blockers.

---

## 5. Configuration model

Server-side `rexconnectConfig`:

| Field | Notes |
|---|---|
| `terminalId` | Required for activation |
| `merchantId` | Card acceptor ID |
| `acceptorLocation` | Required |
| `currencyCode` | Required (no invented default in code) |
| `tlsMode` | `unspecified` \| `plain_tcp` \| `tls` — never inferred from port |
| `keyComponent1SecretRef` | Vault credential key name |
| `keyComponent2SecretRef` | Vault credential key name |
| `kcvSecretRef` | Vault credential key name / protected KCV reference |

Device-facing / admin API responses use `sanitizeRoutingConfigForClient` + `redactRexConnectConfigForClient` (strips accidental plaintext key/KCV fields; keeps ref names only).

Arbitrary device-supplied connection settings are not accepted as host authority — routing remains server/tenant config driven.

---

## 6. Secret-reference design

- Reuses existing **IntegrationVaultService** pattern (`getDecryptedCredential` / `addCredential` / `service_identifier`).
- Service identifier reserved: `REXCONNECT_VAULT_SERVICE_ID = 'rexconnect'`.
- Config stores **refs only**; owner retains control of credential values.
- Phase 1A does **not** inject sandbox or production secrets.
- No key components in Git, `.env.example`, chat, logs, or fixtures.
- No invented XOR / ZMK / TEK/TSK combination procedure — deferred until GA/Accelerex compatibility confirmation.

---

## 7. NIBSS regression

- Default NIBSS host registration preserved.
- `resolvePosHosts` still applies `DEFAULT_NIBSS_IP` / port **only** when NIBSS is selected.
- Selecting `rexconnect` does **not** inherit NIBSS production IP.
- Existing POS secret remediation + `pos.service` suites re-run green (see §9).

---

## 8. Security / fail-closed behaviour

- Missing config or secret refs → activation rejected.
- `tlsMode=unspecified` → fail closed (`BLK-RC-TLS`).
- `tlsMode=tls` + `sslEnabled=false` → `TLS_CONFLICT` (no TLS→plaintext fallback).
- `tlsMode=plain_tcp` + `sslEnabled=true` → `TLS_CONFLICT`.
- Live RexConnect purchase → blocked before Quasar/host socket.
- Transport/HTTP success alone does not mark Approved (existing webhook/outcome mapping preserved; covered by unit assertion).
- Tenant isolation preserved via existing tenant routing profiles; preferred RexConnect still cannot transmit in Phase 1A.

---

## 9. Test results

Command (worktree backend, local jest via junctioned `node_modules`):

```text
jest --runInBand test/rexconnect-host.test.ts
→ 15 passed

jest --runInBand test/pos.service.test.ts test/pos-secrets.remediation.test.ts
→ 33 passed
```

Coverage relative to authorization checklist:

| Requirement | Covered |
|---|---|
| `rexconnect` hostCode registration | Yes |
| Existing `nibss` regression | Yes |
| Host allow-list / activation validation | Yes |
| Tenant routing isolation + no transmit | Yes |
| Missing host configuration | Yes |
| Missing secret references | Yes |
| Secret redaction | Yes |
| TLS mode validation / invalid rejection / no insecure fallback | Yes |
| Processor/host selection isolation | Yes |
| No false Approved from transport success | Yes |
| No Mode B configuration changes | Yes (Mode B worktree code untouched; identity test) |
| Existing Quasar ISO TCP behaviour | Untouched path; live RexConnect call never reached |
| POS attempt state-machine | Webhook mapping regression; no new Approved shortcut |

No fabricated RexConnect host response fixtures implying certification.

---

## 10. Remaining vendor blockers

| ID | Status | Required before next phase |
|---|---|---|
| `BLK-RC-TLS` | Open | Explicit GA/Accelerex confirmation: plain TCP vs TLS (and cert posture) |
| `BLK-RC-ISO-DIALECT` | Open | Official RexConnect ISO field specification or signed technical confirmation |

Also explicitly **out of scope / blocked**: status enquiry, reversal, refund, host idempotency, RexConnect-specific webhook verification, online key exchange, settlement API as live host proof, production host support, sandbox/production traffic, deploy/restart/migrations.

---

## 11. Explicit non-actions confirmation

- No live TCP / ISO / HTTPS traffic to RexConnect or any payment host for this work.
- No deploy, service restart, or migration.
- No Mode B staging commit/env changes; no production backend/port/DB/DNS/credentials/real-money activation.
- No secret values requested, printed, or committed.
- Phase 1A complete ≠ RexConnect connectivity or transaction certification.

---

## 12. Purchase integration design (boundary only)

Intended path when later authorized:

1. Tenant/admin configures `rexconnect` host (IP/port/TLS/profile/secret refs).
2. Device presents card via existing POS purchase entry.
3. `PosService.determineRoute` may select `rexconnect`.
4. After gates clear: reuse Quasar `executeIsoCardTransaction` with `transport.type = iso_tcp`, host/port/ssl from validated config, fields/packed ISO per **confirmed** dialect.
5. Approval only from validated host/Quasar card outcomes / webhooks — never TCP connect success alone.

Until gates clear, step 4 throws and no attempt is forwarded to Quasar for RexConnect.

---

**Stop:** Phase 1A only. Await separate authorization for TLS connectivity, purchase transmission, sandbox testing, reversal/enquiry, or production.
