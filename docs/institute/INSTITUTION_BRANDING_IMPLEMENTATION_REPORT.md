# Institution White-Label Branding — Implementation Report

**Date:** 18 November 2026  
**Workspace:** `C:\dev\Involve_APP_health`  
**Production deploy:** not performed  
**Database migration:** prepared, **not applied**

## Verdict

**`INSTITUTION_BRANDING_PARTIAL`**

Institution primary colour is validated, persisted on the institution profile, isolated by authenticated agent id, and applied to the Institution Portal through CSS variables. Super Admin can set it at provision time and edit it later. Completeness is limited by the lack of live staging screenshots against two logged-in institutions on this branch.

---

## 1. Existing architecture findings

Institutions provisioned from Super Admin are `agents` rows with `agent_profiles`. The UI lived at `/admin/agents` (`AgentOnboardingPage.vue`) and called `/api/admin/agents*`. Unrelated finance UI remains at `/admin/agents/commissions`.

No `primary_color` column existed on `agents` / `agent_profiles`. `regulatory_metadata` JSON on `agent_profiles` is already written at onboard/update time and is the existing settings structure. Branding is stored there so this feature does not require a live migration.

The Institution Portal (`/institute/dashboard`) authenticates via `/api/agent/login` and loads `/api/agent/dashboard`. Identity is the logged-in agent. Client-supplied institution ids are not used.

Default Invify blue: `#1A73E8` (enterprise token).

---

## 2. Route restructuring

| Surface | Change |
| :--- | :--- |
| Canonical UI | `/admin/institute` → same `AgentOnboardingPage` |
| Legacy UI | `/admin/agents` **redirects** to `/admin/institute` (query/hash preserved) |
| Unrelated | `/admin/agents/commissions` unchanged |
| Nav | MainLayout “Institute Governance & Onboarding” → `/admin/institute` |
| RBAC | `isAdminSurface('/admin/institute')` added beside `/admin/agents` |
| APIs | Remain `/api/admin/agents*` so existing clients keep working |
| New APIs | `PATCH /api/admin/agents/:id/branding`, `GET /api/agent/branding` |

Search, category filter, and status filter were added to the roster. Provision, profile inspector, logo, KYC, and status actions are unchanged except branding fields.

---

## 3. Branding schema and migration status

**Runtime store (applied in application code):**

`agent_profiles.regulatory_metadata.branding`

```json
{
  "primary_color": "#2457C5",
  "secondary_color": null,
  "accent_color": null,
  "branding_enabled": true
}
```

Owner: `agents.id` (institution). Invalid HEX is rejected before write. Missing branding → Invify `#1A73E8`, `source: "default"`.

**Prepared migration (not applied):**  
`docs/institute/20261118000000_institution_branding_columns.PREPARED.sql`

Adds optional `primary_color` / `secondary_color` / `accent_color` / `branding_enabled` columns. Kept out of `supabase/migrations` so it cannot auto-run. Application already falls back metadata → default.

---

## 4. API endpoints

| Method | Path | Auth | Behaviour |
| :--- | :--- | :--- | :--- |
| POST | `/api/admin/agents/onboard` | super_admin / admin | Accepts `primaryColor`; stores normalized HEX in metadata |
| PATCH | `/api/admin/agents/:id` | super_admin / admin | May include branding fields; audited as `UPDATE_AGENT_PROFILE` |
| PATCH | `/api/admin/agents/:id/branding` | super_admin / admin | Branding-only update; 400 on invalid HEX |
| GET | `/api/admin/agents/:id` | super_admin / admin | Returns `branding` theme for that row only |
| POST | `/api/agent/login` | public | Returns branding for **that** agent |
| GET | `/api/agent/dashboard` | authenticated agent | `identity.branding` from session agent |
| GET | `/api/agent/branding` | authenticated agent | Session agent only; query `institutionId` ignored |

Cross-tenant: an institution user cannot select another institution’s branding. Admin updates require admin role and target `:id`.

---

## 5. Onboarding and live preview

Provision form section **INSTITUTION BRAND IDENTITY**:

- Native colour picker
- HEX field (`#2457C5`, optional `#`, stored uppercase)
- Accessible validation: “Enter a valid six-digit HEX colour such as #2457C5”
- Live preview: header, nav, active tab, primary button, KPI highlight, logo when selected

Profile inspector: current colour, picker, HEX, logo, Save / Cancel (before/after via current vs draft).

---

## 6. Dashboard theming

`AgentLayout` applies `--institution-primary`, `--institution-primary-hover`, `--institution-primary-soft`, `--institution-primary-contrast`, `--institution-accent`, `--institution-focus-ring` from the session branding payload.

Used for header code colour, tab active/indicator, tagged primary buttons, focus ring, pagination, card hover. Semantic success / warning / danger (including Finance SHADOW amber) are not remapped to the brand colour.

Light / Dark / System remains a user preference (`useInstituteAppearance`). Brand colour is independent and is re-applied after appearance changes.

Cache key: `invify_institute_branding:{agentId}` in `sessionStorage`. Cleared on logout. Not a global cache.

---

## 7. Screenshots

Not captured in this session:

- Staging `/admin/agents` screenshot in the request is the **pre-change** provision form (no brand section yet).
- No authenticated HMO/institute session on this branch was available for two synthetic live colours.

Required recapture after this branch is on staging:

1. `/admin/institute` provision form with picker + HEX + live preview
2. Institute dashboard at `#2457C5`
3. Second institution dashboard at `#DC2626`
4. Light and Dark for one of those institutions

---

## 8. Tests

Backend (`test/institution-branding.test.ts` + existing onboarding):

- HEX normalize / reject
- Default for empty metadata
- Fixture A `#2457C5` vs fixture B `#DC2626` isolation
- Persist only validated colour
- Existing institution onboarding suite still **21 tests passed**
- Combined: **26 passed**

Admin UI (`tests/institution-branding-ui.test.ts`):

- `/admin/institute` canonical + `/admin/agents` redirect + commissions preserved
- Brand identity fields + HEX helpers
- Portal CSS variables + GET branding + PATCH branding + no live fee flag

---

## 9. Remaining blockers

1. Live screenshots on staging with this branch (two institutions, light/dark).
2. Optional column migration not applied (metadata path is live without it).
3. Search index JSON still lists `/admin/agents`; redirect covers those hits.
4. Visual QA of every submodule (reports, drawers) beyond layout/tabs/focus tokens.

---

## 10. Restrictions respected

- No financial engine, POS, or RexConnect changes
- No extra institution permissions beyond existing admin agent management + institute RBAC surface
- No fabricated institution rows
- No production deploy
- No applied database migration
- Onboarding and authentication workflows preserved
