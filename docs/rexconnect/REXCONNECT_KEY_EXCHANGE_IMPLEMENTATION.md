# RexConnect Key Exchange / Key-Component Implementation (Phase 1C)

**Date:** 2026-11-16  
**Live host key exchange:** **Not performed** (Phase 1C local only)

---

## Owner requirements implemented locally

| Requirement | Implementation |
|---|---|
| Two separate components | Vault keys `keyComponent1`, `keyComponent2` |
| XOR combination | `xorKeyComponents` ≡ `ISOUtil.hexor` / `buildZmk` |
| Combined KCV check | `calculateCombinedKcv6` + `verifyRexConnectKeyComponents` |
| KCV length 6 | Enforced |
| 32-char key format | Enforced |
| Same pattern as NIBSS | Documented + Node port of verified crypto |
| No secret exposure | Redaction; crypto APIs do not return combined key to callers of vault assert |

---

## New modules

| File | Role |
|---|---|
| `invify-backend/src/services/rexconnect-key-crypto.ts` | Format validate, XOR, KCV6, verify |
| `invify-backend/src/services/rexconnect-key-vault.ts` | IntegrationVault resolve + verify; STAGING default; PRODUCTION gated |

## Routing profile fields

- `keyComponent1SecretRef` → vault credential `keyComponent1`
- `keyComponent2SecretRef` → vault credential `keyComponent2`
- `kcvSecretRef` → vault credential `kcvExpected`

---

## Live key-exchange sequence (NIBSS reference — not executed)

From `MposKeyExchangeService.performKeyExchange`:

1. Download TMK (`9A`) → decrypt with ZMK=XOR(comp1,comp2)  
2. Download TSK (`9B`) → decrypt with TMK  
3. Download TPK (`9G`) → decrypt with TMK  
4. Download parameters (`9C`) with MAC under TSK  

Phase 1C does **not** open sockets for these steps. Sandbox authorization required before live exchange.

---

## Activation fail-closed

When RexConnect is selected in routing:

1. Host config validation (IP/port/TLS/profile/refs)  
2. Vault resolve + XOR + KCV match (production requires `REXCONNECT_ALLOW_PRODUCTION_KEYS=true`)  
3. Live purchase/key-exchange still throws `BLK-RC-SANDBOX`

---

## Tests

- `test/rexconnect-key-crypto.test.ts` — synthetic XOR/KCV (no vendor secrets)
