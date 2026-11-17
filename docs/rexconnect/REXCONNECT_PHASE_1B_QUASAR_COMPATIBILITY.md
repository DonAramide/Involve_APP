# RexConnect Phase 1B — Quasar ISO TCP Compatibility

**Date:** 2026-11-16 (reconciled **Phase 1E** 2026-11-17)  
**Constraint:** Do not modify existing NIBSS implementation behaviour.  
**Phase 1E:** Owner confirms RexConnect follows the **same NIBSS integration pattern** (transport, TLS/certs, ISO, framing, responses, key exchange). Quasar remains the preferred ISO TCP mediation boundary.

---

## 1. Quasar surface used by Invify today

| Element | Invify usage |
|---|---|
| ICC submit | Encrypt ICC → Quasar ICC token |
| Card execute | `POST /pos/card-transaction` via `executeIsoCardTransaction` |
| Transport | `transport.type = 'iso_tcp'`, `host`, `port`, `ssl`, optional `framing`, optional `tls_reject_unauthorized` |
| Message body | Prefer `packed_iso_hex` (device bytes, DE55+MAC intact); else loose `fields` without DE55 |
| Outcomes | Quasar response + `card.transaction.*` webhooks → POS attempt state machine |

Local fallback (non-Quasar) TCP path frames with **2-byte big-endian length prefix** + ISO payload (`processViaTcpSocket`) — NIBSS-family reference.

---

## 2. Compatibility matrix (Phase 1E)

| Concern | Quasar / Invify capability | RexConnect (Phase 1E) | Compatibility |
|---|---|---|---|
| ISO over TCP host:port | Supported | Own IP/port; NIBSS connectivity arrangement | **Compatible** (config-isolated) |
| TLS / plain TCP | `ssl` + TLS reject flag | **Follow NIBSS** transport/TLS | **Compatible by confirmation** — live handshake not done |
| Certificate verification | Explicit per RexConnect (`tlsRejectUnauthorized`) | Follow NIBSS trust requirements; **do not weaken** | Policy must stay explicit (SEC-RC-04) |
| Framing | Quasar + NIBSS-path length prefix | **Follow NIBSS** | **Compatible by confirmation** |
| Packed ISO / DE55 / MAC | NIBSS-proven Quasar path | **Follow NIBSS dialect** | **Reuse** — no second engine |
| Response codes | Existing mappers | **Follow NIBSS** | **Reuse** |
| Key exchange | Device NIBSS sequence 9A/9B/9G/9C | **Follow NIBSS** | Documented; **not executed** live |
| Host identity | `hostCode=rexconnect` | Independent of `nibss` | Required |
| Device host override | Forbidden for RexConnect | SEC-RC-02 remediated | **Pass** |
| Live production traffic | — | Production credentials exist but **access blocked** | Blocked |

---

## 3. Architecture (no duplicate engine)

- Reuse Quasar `iso_tcp` + NIBSS-pattern packing/outcomes.  
- Keep RexConnect routing/config/secrets **independent** (`hostCode=rexconnect`).  
- Never copy NIBSS production IP/port/CTMK into RexConnect.  
- Never place RexConnect **production** secrets in STAGING vault.

---

## 4. Still blocked without separate authorization

1. Production vault injection + live TLS/key-exchange/purchase.  
2. Any sandbox path (no sandbox confirmed).  
3. Weakening certificate verification or inventing TLS→plaintext fallback.

---

## 5. Explicit non-claims

- No claim of byte-level live RexConnect certification.  
- Phase 1E confirmation ≠ connectivity authorization.
