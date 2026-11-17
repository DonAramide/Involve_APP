# RexConnect Phase 1B — Vendor Evidence Matrix

**Date:** 2026-11-16 (reconciled **Phase 1E** 2026-11-17)  
**Branch / worktree:** `feat/rexconnect-iso-tcp` @ `C:\dev\_wt_invify_rexconnect`  
**Base:** `47de10a6` (Phase 1A preserved)  
**Rule:** Document verified evidence only. Secret **values** omitted.  
**Phase 1E:** Owner confirms GA/Accelerex — RexConnect uses the **same integration pattern as tested NIBSS**. This is **owner-provided vendor confirmation**, not independent byte-level host certification or live testing.

---

## 1. Evidence corpus inspected

| Artifact | Location | Nature |
|---|---|---|
| Connectivity email screenshot | `C:\dev\invify\GA Document\REXCONNECT  credentials.png` (owner-held, not git) | Labels: dual key components, combined KCV, RexConnect IP, TCP port |
| **Phase 1E owner confirmation** | Owner ↔ GA/Accelerex | Explicit: same pattern as NIBSS for transport/TLS/certs/key exchange/ISO/framing/responses; XOR; 32-char key; 6-char KCV; **credentials are production** |
| RexConnect onboarding form | `...\GA Document\Rexconnect Onboarding Form.pdf` | Filled PDF / annotations (IIPS identity) |
| PTSP / third-party scope PDFs | GA Document folder | Partnership / PTSP scope |
| Accelerex NDA | GA Document folder | Legal |
| Legacy Android / NIBSS key-exchange code | `MposKeyExchangeService`, packagers | **Reference implementation** for the confirmed NIBSS pattern |
| Settlement template | `NIBSS_REXCONNECT` | File-matching only |

---

## 2. Required evidence checklist (Phase 1E reconciled)

| Topic | Status | Verified statement (non-secret) | Remaining gap |
|---|---|---|---|
| Sandbox host address | **Not confirmed** | No sandbox endpoint supplied | Keep sandbox blocked |
| Production host address | **Owner-confirmed (values secret)** | Production credentials/host material supplied to owner | Live connect needs separate production auth |
| TCP port | **Owner-confirmed pattern** | Follows NIBSS arrangement; distinct RexConnect IP/port | Do not copy NIBSS IP/port into RexConnect config |
| Plain TCP vs TLS | **Owner-confirmed → follow NIBSS** | Transport/TLS follow existing NIBSS | Map to Invify NIBSS `sslEnabled`/Quasar `ssl` — **no live handshake yet** |
| Certificate requirements | **Owner-confirmed → follow NIBSS** | Certificate trust follows NIBSS | Keep explicit `tlsRejectUnauthorized`; do not weaken |
| ISO8583 message specification | **Owner-confirmed → follow NIBSS** | Dialect follows NIBSS (not legacy RexConnect-only builders) | No byte-level host certification claimed |
| Message framing | **Owner-confirmed → follow NIBSS** | Framing follows NIBSS | Reuse NIBSS/Quasar framing path |
| MTI / processing / DEs / DE55 / MAC | **Owner-confirmed → follow NIBSS** | Same pattern as tested NIBSS ISO path | Reuse; keep host-specific config isolated |
| Key provisioning | **Owner-confirmed** | Key1 ⊕ Key2 (XOR); 32-char representation | Production secrets never in STAGING vault |
| KCV verification | **Owner-confirmed** | Combined KCV is **six** characters | Local crypto implemented; production verify only when authorized |
| Key exchange | **Owner-confirmed → follow NIBSS** | TMK / TSK / TPK / parameter download (9A/9B/9G/9C pattern) | **Not executed** live |
| Transaction response codes | **Owner-confirmed → follow NIBSS** | Response handling follows NIBSS | Reuse existing mappers |
| Timeouts / reversals | **Unchanged / blocked** | Not part of Phase 1E confirmation set | Still blocked unless separately specified |

---

## 3. What Phase 1E confirmation does **and does not** prove

### Proves (owner ↔ GA/Accelerex)

- RexConnect integrates like the **existing tested NIBSS** payment path (connectivity, TLS, certs, key exchange, ISO dialect, framing, responses).
- Dual components XOR → 32-char key; combined KCV length 6.
- Supplied credentials are **production** credentials.

### Does **not** prove / authorize

- Independent Invify lab certification or byte-level capture against the live RexConnect host.
- Sandbox credentials or sandbox endpoint (none confirmed).
- Permission to inject production secrets, open TCP/TLS, run key exchange, or purchase.
- Permission to place production secrets in STAGING vault, git, fixtures, reports, chat, or logs.

**Protocol gates (dialect/TLS/key pattern):** recorded as **owner-confirmed NIBSS-pattern**.  
**Access gates:** production connectivity and sandbox remain **BLOCKED** pending separate authorization.

---

## 4. Key-component provisioning investigation (owner-clarified)

### 4.1 Verified owner facts

| Fact | Status |
|---|---|
| Two **separate** cryptographic key components were supplied (Key 1, Key 2) | **Confirmed by owner** |
| A **combined KCV** reference/value accompanies those components | **Confirmed by owner** |
| Actual component/KCV **values** | Owner-held only — **never** requested in chat, committed, logged, or written into reports |

### 4.2 Phase 1E owner-confirmed crypto (still no live production use)

| Question | Status | Notes |
|---|---|---|
| Combination algorithm | **Owner-confirmed: XOR** | Same as NIBSS/`buildZmk` / `ISOUtil.hexor` |
| Key representation length | **Owner-confirmed: 32 hex characters** | Matches NIBSS-pattern components |
| Combined KCV length | **Owner-confirmed: 6 characters** | Matches field53 KCV slice pattern |
| KCV calculation method | **Follow NIBSS reference** | Local `calculateCombinedKcv6` mirrors EncryptKey(zeros) truncated to 6 |
| Key exchange steps | **Owner-confirmed: follow NIBSS** | TMK / TSK / TPK / parameters — not executed in this phase |
| Production vs sandbox secrets | **Production credentials only supplied** | Never inject into STAGING vault; no sandbox material confirmed |

### 4.3 Designed IntegrationVault references (names only — no values)

Reuse `IntegrationVaultService` with dedicated RexConnect service identity and **environment-scoped** credentials. Routing config stores **refs only**.

| Purpose | Designed vault `service_identifier` | Designed credential key name | Routing profile field |
|---|---|---|---|
| Key component 1 | `rexconnect` (`REXCONNECT_VAULT_SERVICE_ID`) | `keyComponent1` | `rexconnectConfig.keyComponent1SecretRef` → `keyComponent1` |
| Key component 2 | `rexconnect` | `keyComponent2` | `rexconnectConfig.keyComponent2SecretRef` → `keyComponent2` |
| Expected combined KCV | `rexconnect` | `kcvExpected` | `rexconnectConfig.kcvSecretRef` → `kcvExpected` |

**Environment separation (mandatory):**

| Environment | Vault `environment` | Rule |
|---|---|---|
| Sandbox / staging injection | `STAGING` (or vault equivalent used for non-prod) | Never read production RexConnect credentials |
| Production | `PRODUCTION` | Never inject or resolve until separately authorized; never cross-use sandbox components |

Optional future hardening (not implemented): distinct service ids `rexconnect:sandbox` / `rexconnect:production` if platform policy requires stronger isolation than env enum alone.

### 4.4 Fail-closed activation policy (design — enforce when crypto procedure is authorized)

Reject RexConnect activation / live use when any of the following hold:

1. Key 1 ref missing, unresolvable, or empty after vault resolve.  
2. Key 2 ref missing, unresolvable, or empty after vault resolve.  
3. Expected combined KCV ref missing, unresolvable, or empty.  
4. Vendor-confirmed combination + KCV procedure runs and **computed KCV ≠ expected KCV**.  
5. Attempt to use production vault env from a sandbox runtime (or the reverse).

Phase 1A today: **ref presence only** + live purchase hard-block. Vault resolve + KCV verify are **deferred** until vendor procedure is confirmed and separately authorized (`BLK-RC-KEY-MGMT`).

### 4.5 Exposure controls

Neither Key 1, Key 2, the combined key, nor KCV secrets may appear in:

- Admin API responses (keep refs / masks only — `redactRexConnectConfigForClient`)  
- Device sync / POS payloads  
- Logs, reports, chat, source control, `.env.example`, or test fixtures  

### 4.6 Architecture verdict (Phase 1E)

Protocol crypto/pattern confirmation is **recorded**: XOR, 32-char key, 6-char KCV, NIBSS-pattern key exchange/ISO/TLS. Phase 1C already implemented local XOR/KCV against **synthetic** vectors and vault wiring. **Production secret injection, live KCV against production material, and host I/O remain unauthorized.**

---

## 5. Remaining inputs (access / environment — not protocol pattern)

1. Separate **production onboarding authorization** (vault PRODUCTION injection procedure — never STAGING).  
2. Optional **sandbox** credentials + endpoint if GA ever provides them (none today).  
3. Explicit production `tlsRejectUnauthorized` operational decision under real certs (do not weaken).  
4. Timeout / reversal / enquiry only if separately specified.

---

## 6. Explicit non-actions (Phase 1E)

No TCP/TLS handshake, key exchange, ISO transmit, production purchase, STAGING injection of production secrets, deploy, restart, migration, Mode B change, or secret printing / owner paste requests.
