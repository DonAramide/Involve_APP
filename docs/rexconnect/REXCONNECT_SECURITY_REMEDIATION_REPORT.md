# RexConnect Security Remediation Report (Phase 1C)

**Date:** 2026-11-16  
**Branch:** `feat/rexconnect-iso-tcp`

---

## Findings closed

| ID | Remediation | Evidence |
|---|---|---|
| SEC-RC-01 | `updateRoutingConfig` builds post-merge snapshot; `assertRexConnectRoutingSelectionOrThrow` always runs when RexConnect selected (including `activeHost`-only updates) | `pos.service.ts` + host test |
| SEC-RC-02 | `resolveRexConnectTransportEndpoint` — Quasar + local TCP paths ignore device `serverIP`/`port` for RexConnect | `rexconnect-host.ts`, `pos.service.ts` |
| SEC-RC-03 | Vault resolve + XOR + KCV verify on activation (`assertRexConnectVaultKeysVerifiedOrThrow`); local crypto unit tests with synthetic keys | `rexconnect-key-vault.ts`, `rexconnect-key-crypto.ts` |
| SEC-RC-04 | When `tlsMode=tls`, require explicit `tlsRejectUnauthorized`; Quasar resolver does not inherit NIBSS `ssl→false` default for RexConnect | `validateRexConnectHostConfig`, `resolveQuasarIsoTlsRejectUnauthorized(..., forRexConnect)` |

---

## Remaining controls

| Control | Status |
|---|---|
| Live host I/O | Blocked (`BLK-RC-SANDBOX`) |
| Production vault keys | Blocked unless `REXCONNECT_ALLOW_PRODUCTION_KEYS=true` |
| Secret exposure | Redaction of plaintext key/KCV/combined fields in client config |
| No TLS→plaintext fallback | `TLS_CONFLICT` rules retained |

---

## Explicit non-actions

No live RexConnect TCP, key exchange, sandbox purchase, deploy, Mode B, or NIBSS config mutation.
