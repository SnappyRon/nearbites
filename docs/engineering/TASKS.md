# NearBites Task Register

Status values: Pending · Active · Blocked · In Review · Changes Required · Approved · Completed

| ID | Dept | Title | Risk | Implementer | Reviewer | Status | Branch | Brief |
|---|---|---|---|---|---|---|---|---|
| T-00 | FE | Review the marker-flicker commit `7a6a479` | Low | (operator's own work) | NB-FE-REVIEWER-OPENCODE | In Review | ron-developer | — |
| T-01 | DB | Versioned migrations + RLS/security fixes | High | NB-DB-IMPLEMENTER-AGY | NB-DB-REVIEWER-KILO | Active | nb/T-01-db-migrations-rls | [tasks/T-01.md](tasks/T-01.md) |
| T-02 | DEVOPS/QA | ESLint, Jest + RNTL, GitHub Actions (typecheck + test) | Low | NB-DEVOPS-IMPLEMENTER-CLINE | NB-DEVOPS-REVIEWER-OPENCODE | Blocked: Expo SDK decision | — | — |
| T-03 | BE | Remove the silent mock fallback; add explicit error states | Medium | NB-BE-IMPLEMENTER-KILO | NB-BE-REVIEWER-AGY | Pending | — | — |
| T-04 | SEC | Real Supabase Auth (Google + phone OTP) replacing the simulated login | High | NB-SEC-IMPLEMENTER-AGY | NB-SEC-REVIEWER-CLINE | Blocked: auth provider decisions | — | — |
| T-05 | FE | Marker clustering + progressive price reveal (FR-03) | Medium | NB-FE-IMPLEMENTER-CLINE | NB-FE-REVIEWER-OPENCODE | Blocked: Expo SDK decision | — | — |

## Decisions log
- 2026-11-29: Pilot area is **Davao**.
- 2026-11-29: Agy's Google quota is approved for implementation work.
- 2026-11-29: Auth methods: **Google sign-in or phone number** (provider and cost details still to confirm).
- 2026-11-29: The operator's marker-flicker changes were committed to `develop` (since renamed `ron-developer`) as `7a6a479`.
- 2026-11-29: The integration branch is **ron-developer**, per the operator. Task branches are cut from it and merged back by the Captain.
