# RexConnect ISO Dialect Comparison

**Blocker ID:** `BLK-RC-ISO-DIALECT` — **RECORDED CLOSED for protocol-pattern purposes (Phase 1E)**  
**Access:** Live RexConnect ISO traffic remains **blocked** until separate production/connectivity authorization  
**Date:** 2026-11-16 (reconciled Phase 1E 2026-11-17)  
**Branch / base:** `feat/rexconnect-iso-tcp` @ `47de10a6`  
**Host transactions:** None transmitted  

---

## 1. Purpose

Compare RexConnect ISO evidence to NIBSS / Quasar. Phase 1E owner confirmation from GA/Accelerex: **RexConnect ISO8583 dialect, framing, MAC/DE55 handling pattern, and response-code handling follow the existing tested NIBSS implementation.**

This is **owner-provided vendor confirmation**, not Invify independent byte-level host certification.

---

## 2. Sources

| Source | Role |
|---|---|
| **Phase 1E owner ↔ GA/Accelerex confirmation** | Dialect/framing/responses follow NIBSS |
| Tested NIBSS path (device packager + Quasar `iso_tcp`) | **Authoritative reference implementation** |
| Legacy `CreatePurchaseMessageRexConnect*` | Historical only — **do not prefer** over NIBSS pattern after Phase 1E |
| Settlement `NIBSS_REXCONNECT` | File template only |

---

## 3. Phase 1E dialect decision

| Item | Decision |
|---|---|
| Packager / field construction | **Reuse NIBSS-pattern path** (device packed ISO + Quasar forward) |
| Legacy RexConnect-only builders | **Do not auto-enable** as primary; NIBSS pattern is authoritative per owner |
| Framing | **Follow NIBSS** (Quasar `iso_tcp` / local 2-byte BE length as used for NIBSS-family) |
| DE55 / MAC / DE52 | **Follow NIBSS** handling already proven on that path |
| Response codes | **Follow NIBSS** / existing Quasar outcome mapping |
| Host identity | Keep `hostCode=rexconnect` with **independent** IP/port/TLS/profile |

Legacy field diffs (DE3/DE18/DE28/DE32 etc. in old RexConnect builders) are **superseded** for integration design by the Phase 1E “follow NIBSS” confirmation. They remain historical notes only.

---

## 4. What remains blocked

- Live ISO8583 transmission to RexConnect  
- Claims of byte-level certification against the production host  
- Sandbox ISO testing (no sandbox confirmed)  

---

## 5. Explicit non-actions

No host ISO messages sent in Phase 1E. No fabricated host-response fixtures implying certification.
