# RexConnect Production Configuration Checklist

**Date:** 2026-11-17  
**Rule:** Secret **values** never appear in this checklist, git, chat, logs, or STAGING vault.  

Legend: `[ ]` pending · `[x]` satisfied in code/docs · `[A]` requires separate owner authorization  

---

## A. Host identity & routing

| # | Item | State |
|---|---|---|
| A1 | `hostCode = rexconnect` (distinct from `nibss`) | [x] |
| A2 | Default `isActive = false` | [x] |
| A3 | Not default `activeHost` | [x] |
| A4 | Production IP configured from owner-held vendor material (value omitted) | [ ] `[A]` at inject/activate time |
| A5 | Production TCP port configured (value omitted) | [ ] `[A]` |
| A6 | Never copy NIBSS IP/port/CTMK into RexConnect | [x] policy |
| A7 | Device `serverIP`/`port` cannot override RexConnect | [x] SEC-RC-02 |
| A8 | Post-merge activation validation | [x] SEC-RC-01 |

---

## B. TLS / transport (NIBSS-equivalent pattern)

| # | Item | State |
|---|---|---|
| B1 | Phase 1E: TLS follows NIBSS | [x] documented |
| B2 | Intended `tlsMode = tls` + `sslEnabled = true` for production | [ ] set at activate time |
| B3 | Explicit `tlsRejectUnauthorized` (prefer `true`) | [ ] `[A]` security decision |
| B4 | No TLS→plaintext fallback | [x] validators |
| B5 | Quasar `iso_tcp` mediation preferred | [x] architecture |

---

## C. Merchant / terminal profile

| # | Item | State |
|---|---|---|
| C1 | `terminalId` | [ ] owner supply before activation |
| C2 | `merchantId` | [ ] owner supply before activation |
| C3 | `acceptorLocation` | [ ] owner supply before activation |
| C4 | `currencyCode` | [ ] owner supply before activation |

---

## D. IntegrationVault (PRODUCTION only)

| # | Item | State |
|---|---|---|
| D1 | Service id `rexconnect` | [x] designed |
| D2 | Credential `keyComponent1` | [ ] `[A]` PRODUCTION inject |
| D3 | Credential `keyComponent2` | [ ] `[A]` PRODUCTION inject |
| D4 | Credential `kcvExpected` (6 hex) | [ ] `[A]` PRODUCTION inject |
| D5 | Routing refs point at those key names | [x] fields exist |
| D6 | Never inject production secrets into STAGING | [x] policy |
| D7 | `REXCONNECT_ALLOW_PRODUCTION_KEYS` remains unset until connectivity auth | [x] default |
| D8 | XOR + 32-char + KCV6 verify on activate path | [x] code |

---

## E. Activation / live I/O safeguards

| # | Item | State |
|---|---|---|
| E1 | Live purchase/key-exchange/ISO blocked by default | [x] `BLK-RC-LIVE-IO` |
| E2 | Transport success ≠ Approved | [x] |
| E3 | Separate auth required to clear live I/O block | [ ] `[A]` |
| E4 | Separate auth required for first purchase enablement | [ ] `[A]` |

---

## F. NIBSS / Mode B / production isolation

| # | Item | State |
|---|---|---|
| F1 | NIBSS behaviour unchanged | [x] verified |
| F2 | Mode B staging deploy untouched | [x] verified |
| F3 | Production deploy uses production paths only (not Mode B) | [ ] at deploy time |

---

## G. Pre-deploy gate

| # | Item | State |
|---|---|---|
| G1 | Regression suites green | [x] 69 passed (pre-auth) |
| G2 | Feature committed to immutable SHA | [ ] before deploy |
| G3 | Explicit production **deployment** authorization | [ ] await owner |
| G4 | Rollback plan reviewed | [x] document ready |
