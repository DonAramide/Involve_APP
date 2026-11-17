# RexConnect TLS and Transport Report

**Blocker ID:** `BLK-RC-TLS` — **OPEN**  
**Date:** 2026-11-16  
**Branch / base:** `feat/rexconnect-iso-tcp` @ `47de10a6c7faf03620efe927400e0491aface657`  
**Live connections:** None established for this phase  

---

## 1. Purpose

Record what the codebase already supports for ISO TCP transport / TLS, how RexConnect Phase 1A models TLS, and why host connectivity remains blocked until GA/Accelerex confirms the transport mode.

---

## 2. Evidence from existing Quasar ISO TCP path

Invify → Quasar card path (`QuasarService.executeIsoCardTransaction`):

- Transport type: `iso_tcp`
- Fields: `host`, `port`, `ssl: boolean`, optional `framing`, optional `tls_reject_unauthorized`
- Preferred payload: device `packed_iso_hex` forwarded unchanged (DE55 + MAC retained)
- Alternate: loose `fields` when packed hex absent

`PosService.resolveQuasarIsoTlsRejectUnauthorized`:

- Route overrides: `tlsRejectUnauthorized` / `tls_reject_unauthorized`
- Env: `QUASAR_ISO_TLS_REJECT_UNAUTHORIZED=true|false`
- Historical default when `ssl` and unset: `false` (comment: Accelerex/NIBSS IP certs fail Node CA store)

**Implication for RexConnect:** Existing stack can speak plain TCP (`ssl: false`) or TLS (`ssl: true`) via Quasar, but certificate verification policy is a separate, sensitive control. Phase 1A does **not** disable verification globally and does **not** open a socket to discover mode.

---

## 3. Connectivity email gap

The supplied RexConnect connectivity materials identify host addressing and key-material categories. They do **not** establish whether the listener expects:

- plaintext TCP, or
- TLS (and which certificate trust model).

Therefore Phase 1A:

- Does **not** assume TLS enabled or disabled.
- Does **not** infer TLS from port number.
- Does **not** implement TLS→plaintext insecure fallback.
- Does **not** establish a live TCP connection “to see what works.”

---

## 4. Phase 1A configurable TLS mode

Introduced explicit `rexconnectConfig.tlsMode`:

| Value | Meaning | Activation |
|---|---|---|
| `unspecified` | Vendor mode unknown (default) | Fail closed |
| `plain_tcp` | Confirmed plaintext ISO TCP | Allowed only if `sslEnabled` is not `true` |
| `tls` | Confirmed TLS | Allowed only if not contradicted by `sslEnabled === false` |

Normalization (`normalizeRexConnectTlsMode`) maps known synonyms; unknown values → `unspecified` (fail closed). Port numbers never influence mode.

Conflict rules (`TLS_CONFLICT`):

- `tls` + `sslEnabled=false` → reject (would be insecure TLS→plaintext fallback)
- `plain_tcp` + `sslEnabled=true` → reject

Admin UI exposes the three modes with a banner that mode must be explicit and secret fields are refs only.

---

## 5. Mapping to Quasar (future — not enabled)

When separately authorized after vendor confirmation:

| `tlsMode` | Intended Quasar `transport.ssl` | Notes |
|---|---|---|
| `plain_tcp` | `false` | Still no auto-fallback from TLS |
| `tls` | `true` | Cert verification policy must be set explicitly; must not silently skip verification without security review |

Phase 1A does not wire this mapping into the live purchase path because `assertRexConnectLivePurchaseAllowed()` throws first.

---

## 6. What was inspected (code only)

| Area | Finding |
|---|---|
| Quasar `iso_tcp` transport contract | Supports host/port/ssl + optional TLS reject flag |
| NIBSS admin defaults | `sslEnabled` default true for NIBSS drawer — **not** applied to RexConnect |
| RexConnect default host | `sslEnabled: false`, `tlsMode: unspecified`, empty IP/port |
| Certificate verification disable | Existing NIBSS-oriented default exists for Quasar path; **not** extended or asserted for RexConnect live use |
| Insecure fallback | Explicitly rejected in RexConnect validators |

---

## 7. Required vendor confirmation (clears `BLK-RC-TLS`)

GA/Accelerex must state in writing:

1. Transport mode: **plain TCP** or **TLS**.
2. If TLS: certificate identity expectations (hostname vs IP), and whether client must present a cert.
3. Confirmed host IP and port for the authorized environment (sandbox vs production separately).
4. Confirmation that no opportunistic plaintext downgrade is acceptable.

Until then: keep `tlsMode=unspecified`, keep host inactive / purchase blocked.

---

## 8. Explicit non-actions

- No TCP connect / TLS handshake / port probe to RexConnect.
- No production or sandbox host traffic.
- No change to Mode B or production TLS settings.
- No disablement of certificate verification as part of Phase 1A enablement.

---

**Status:** Design + validation complete; connectivity **blocked** (`BLK-RC-TLS`).
