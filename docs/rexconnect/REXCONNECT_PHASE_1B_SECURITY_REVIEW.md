# RexConnect Phase 1B — Security Review (Phase 1A Audit)

**Date:** 2026-11-16  
**Scope:** Phase 1A changes on `feat/rexconnect-iso-tcp` + adjacent POS/Quasar paths that would affect RexConnect enablement  
**Secrets:** No credential values recorded  

---

## 1. Summary

Phase 1A correctly registers a dedicated `rexconnect` host, keeps it inactive by default, redacts accidental plaintext key fields, and **hard-blocks live purchase**.  

Owner clarification: RexConnect supplied **two separate** key components (Key 1, Key 2) plus a **combined KCV**. Vault refs are designed accordingly; combination/KCV verify remain blocked until the vendor crypto procedure is confirmed (`BLK-RC-KEY-MGMT`). Do **not** assume XOR.

The review also found **activation and authority gaps** that must be remediated before any Phase 1B enablement authorization. These do **not** permit host traffic today (purchase assert still throws), but they weaken the fail-closed story for configuration and future Quasar/TCP wiring.

---

## 2. Finding register

| ID | Severity | Area | Finding | Status |
|---|---|---|---|---|
| SEC-RC-01 | **High** (config) | Host activation | `updateRoutingConfig` validates RexConnect only when iterating `newConfig.hosts`. A payload with only `activeHost: 'rexconnect'` (no hosts array) **skips** `assertRexConnectHostConfigOrThrow`, allowing incomplete RexConnect to become the active host in memory/DB after save. | Confirmed by gap test |
| SEC-RC-02 | **High** (pre-enablement) | Device-supplied host authority | `tryProcessViaQuasar` and `processViaTcpSocket` prefer `emvData.serverIP` / `emvData.port` over server route config. A device could redirect ISO traffic if RexConnect purchase were enabled without a fix. | Confirmed by source contract test |
| SEC-RC-03 | **Medium** | Secret refs | Activation requires non-empty secret **ref strings** only. No vault existence check, no KCV verification, no sandbox/prod separation enforcement in code. | Confirmed by gap test |
| SEC-RC-04 | **Medium** | TLS posture | Quasar path historically defaults `tls_reject_unauthorized=false` when `ssl` and unset (NIBSS/IP cert comment). Must not be inherited blindly for RexConnect TLS. | Code inspection |
| SEC-RC-05 | **Low** | Logging | Quasar path logs `host:port` and packed byte length; must continue to avoid PAN/track2/PIN/key/KCV. RexConnect redaction strips plaintext key fields from client config. | Acceptable with continued discipline |
| SEC-RC-06 | Info | Live purchase | `assertRexConnectLivePurchaseAllowed()` always throws (`BLK-RC-TLS`, `BLK-RC-ISO-DIALECT`). Prevents transmission even if SEC-RC-01 fires. | Mitigating control (Phase 1A) |
| SEC-RC-07 | **High** (crypto design) | Key components | Owner confirms Key 1 and Key 2 are **separate** components plus combined KCV. Any XOR/other combination, final key type, length/parity, or app-memory combine without vendor+HSM/SCE confirmation is **forbidden**. | Documented; procedure blocked (`BLK-RC-KEY-MGMT`) |
| SEC-RC-08 | **High** (pre-enablement) | KCV / activation | Activation must eventually reject missing/invalid components or KCV mismatch. Today only ref presence is checked; full verify **must wait** for vendor procedure. | Design required; not implemented |

---

## 3. Key-component security design (owner clarification)

### 3.1 Threat model additions

| Threat | Control |
|---|---|
| Assuming XOR (or other) combination from legacy NIBSS/mPOS code | Forbidden until GA/Accelerex confirms (`BLK-RC-KEY-MGMT`) |
| Combining keys in application logs, admin UI, or device responses | Never expose Key 1, Key 2, combined key, or KCV secrets |
| Using a single vault blob for “the key” | Store **three** secrets: component1, component2, expected KCV — separately |
| Cross-environment reuse | Sandbox vault env must not resolve production components (and reverse) |
| Activating with incomplete crypto | Fail closed if either component missing/invalid or KCV mismatch **after** procedure is authorized |

### 3.2 IntegrationVault design (refs only)

| Secret | Credential key | Routing ref field | Exposure |
|---|---|---|---|
| Key component 1 | `keyComponent1` under service `rexconnect` | `keyComponent1SecretRef` | Never returned in plaintext |
| Key component 2 | `keyComponent2` under service `rexconnect` | `keyComponent2SecretRef` | Never returned in plaintext |
| Expected combined KCV | `kcvExpected` under service `rexconnect` | `kcvSecretRef` | Never returned in plaintext |

Resolve with `IntegrationVaultService.getDecryptedCredential(service, environment, …)` only inside an approved secure path **after** vendor procedure authorization. Prefer HSM/approved SCE for combination if vendor requires it.

### 3.3 Activation rule (target state)

```
activate/use rexconnect only if:
  vault resolves Key1 AND Key2 AND expectedKCV in the correct environment
  AND vendor-confirmed combine+KCV verify succeeds
  AND TLS/ISO gates separately cleared
else reject (fail closed)
```

Current code: ref non-empty checks only + live purchase hard-block. Correct interim posture.

---

## 4. Checklist results

| Control | Result | Notes |
|---|---|---|
| Host activation bypasses | **Fail (partial)** | SEC-RC-01; mitigated by live-purchase hard block |
| Admin API authorization | **Pass (existing)** | `POST/GET /admin/pos/routing` uses `authenticate` + `checkRole(['super_admin','owner','admin'])`; updates may enter maker-checker hold |
| Tenant isolation | **Pass (existing pattern)** | Tenant routing profiles + attempt `tenant_id`; no RexConnect-specific cross-tenant path added |
| Secret-reference validation | **Partial** | Refs required when activation validation runs; not cryptographically bound / vault-verified |
| Key provisioning | **Design only** | Separate Key 1 / Key 2 / expected KCV vault refs designed; no combination; no values in APIs/logs/git |
| KCV validation | **Deferred** | Implement only after vendor confirms method; then fail closed on mismatch |
| Sandbox/production key separation | **Policy designed** | Distinct vault `environment` (and optional service ids); not yet enforced in RexConnect activation path |
| Component / combined-key exposure | **Pass (Phase 1A controls)** | Redaction strips plaintext key/KCV fields from client config; must keep combined key out of admin/device/logs forever |
| TLS certificate verification | **Unresolved** | Mode unknown (`BLK-RC-TLS`); insecure fallback rejected in RexConnect validators when validation runs |
| Plaintext fallback | **Pass (when validated)** | `tls`↔`sslEnabled` conflicts rejected; `unspecified` fails closed |
| Sensitive logging | **Pass with caution** | No key components in Phase 1A fixtures; avoid logging packed ISO bodies |
| Device-supplied host authority | **Fail (pre-enablement)** | SEC-RC-02 must be fixed before Quasar/TCP enablement for `rexconnect` |
| NIBSS isolation | **Pass** | Dedicated hostCode; NIBSS defaults not applied to RexConnect |
| False Approved on transport success | **Pass** | Outcome mapping + live block; gap tests cover Pending vs Approved |

---

## 5. Required remediations before Phase 1B implementation authorization

1. **Close SEC-RC-01:** After merge of routing updates, resolve the effective RexConnect host (from new or existing hosts) whenever `activeHost`, `failoverOrder`, or `isActive` selects `rexconnect`, and always `assertRexConnectHostConfigOrThrow`. Prefer validating the **post-merge** config snapshot.  
2. **Close SEC-RC-02:** For `hostCode=rexconnect`, ignore device `serverIP`/`port`; use server route config only.  
3. **Close SEC-RC-03 / SEC-RC-08:** After vendor crypto confirmation, resolve vault Key1/Key2/expectedKCV in the correct environment; reject activation on missing/invalid components or KCV mismatch; never invent XOR.  
4. **Close SEC-RC-04:** Explicit RexConnect TLS verify policy; no silent inherit of NIBSS “reject unauthorized = false” default.  
5. **Close SEC-RC-07 (`BLK-RC-KEY-MGMT`):** Obtain final key type, algorithm, length, parity, KCV method, and HSM/SCE requirement from GA/Accelerex before any combination code.  
6. Keep live purchase blocked until vendor gates + above remediations land under separate authorization.  
7. Never request owner to paste Key 1, Key 2, combined key, or KCV into chat or source.

---

## 6. What remains safe today

- No key combination or KCV verification against live secrets.  
- No host sockets opened by Phase 1A/1B audit work.  
- Purchase path throws before Quasar/TCP for RexConnect routes.  
- Admin GET/POST routing responses sanitize client config.  
- Mode B / production untouched by this review’s code changes.

---

## 7. Security review verdict contribution

Security findings **block** a `READY_FOR_PHASE_1B_AUTHORIZATION` outcome until remediations are planned/authorized. Combined with unresolved vendor TLS/ISO/**key-management** documentation, overall readiness remains blocked (see readiness decision).
