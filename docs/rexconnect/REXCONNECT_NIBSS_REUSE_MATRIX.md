# RexConnect ↔ NIBSS Reuse Matrix (Phase 1C)

**Date:** 2026-11-16  
**Branch:** `feat/rexconnect-iso-tcp`  
**Owner confirmation:** RexConnect uses the same payment integration pattern as the tested NIBSS implementation, with independent host IP/port and dual key components (XOR + 6-char KCV).

---

## Authoritative NIBSS reference map

| Operation | File | Function / locus |
|---|---|---|
| Key component 1/2 input | `android/.../MposKeyExchangeService.java` | `performKeyExchange(..., keyComponent1, keyComponent2, ...)` |
| XOR combine → ZMK | `MposKeyExchangeService.java` | `buildZmk` → `ISOUtil.hexor(key1, key2)` |
| XOR also used | `IsoMessageClient.java` | `ISOUtil.hexor(key1, key2)` |
| Session decrypt / KCV slice | `PinBlockEncryptionUtil.java` | `DecryptSessionKey` — field53 `[0..32)` key, `[32..38)` KCV (6 chars) |
| KCV compute (encrypt zeros) | `PinBlockEncryptionUtil.EncryptKey` + `MposDeviceManager.computeKcv8` | 3DES encrypt 16 zero nibbles; device pads to 8; **owner: RexConnect combined KCV is 6 chars** |
| Key length | Device + CTMK restore | **32 hex characters** |
| Algorithm | `PinBlockEncryptionUtil` | `DESede` / TripleDES |
| Key exchange messages | `MposKeyExchangeService` | Network mgt `9A` TMK, `9B` TSK, `9G` TPK, `9C` params |
| MAC | `IsoMessageClient.generateHashForIsoMsg` | DE64/128 |
| Purchase ISO | Device packager + Quasar packed ISO | MTI `0200` path via existing POS |
| TCP framing (local fallback) | `pos.service.ts` `processViaTcpSocket` | 2-byte BE length prefix |
| TLS (NIBSS host row) | `pos.service.ts` defaults | `sslEnabled: true`, port `5001` |
| Quasar ISO TCP | `quasar.service.ts` `executeIsoCardTransaction` | `transport.type=iso_tcp` |
| Response mapping | `pos.service.ts` `mapCardWebhookStatus` / ISO parse | Outcome fields — never transport success alone |

---

## Reuse vs isolate

| Concern | Reuse NIBSS? | RexConnect isolation |
|---|---|---|
| XOR + 32-char key + 6-char KCV verify | **Yes** — ported to `rexconnect-key-crypto.ts` | Separate vault service `rexconnect` |
| Key exchange live to host | Pattern documented; **not executed** in Phase 1C | Blocked (`BLK-RC-SANDBOX`) |
| ISO purchase / Quasar path | Same Quasar `iso_tcp` machinery | `hostCode=rexconnect`, own IP/port/TLS/profile |
| NIBSS IP/port/CTMK defaults | **No copy** | `pos-host-endpoint` NIBSS defaults only when nibss selected |
| Device serverIP/port | NIBSS legacy may prefer device | RexConnect **forbids** device override |
| `tls_reject_unauthorized` default false | NIBSS legacy only | RexConnect requires **explicit** `tlsRejectUnauthorized` |

---

## Outstanding vendor questions (non-blocking for local pattern reuse)

1. Confirm sandbox vs production endpoint labels for the supplied IP/port.  
2. Confirm whether live key-exchange network-management codes (`9A`/`9B`/`9G`/`9C`) are identical byte-for-byte for RexConnect.  
3. Preferred production `tlsRejectUnauthorized` value under real certs.
