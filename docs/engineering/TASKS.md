# NearBites Task Register

Status values: Pending · Active · Blocked · In Review · Changes Required · Approved · Completed

| ID | Dept | Title | Risk | Implementer | Reviewer | Status | Branch | Brief |
|---|---|---|---|---|---|---|---|---|
| T-00 | FE | Review the marker-flicker commit `7a6a479` | Low | (operator's own work) | NB-FE-REVIEWER-OPENCODE | Changes Required: fixes go to T-07 | ron-developer | [log](../../../NearBites-worktrees/logs/T-00-NB-FE-REVIEWER-OPENCODE.md) |
| T-07 | FE | Fix marker photo-tracking regression, memo comparator, timers, and stale empty state (T-00 findings 1-9) | Medium | NB-FE-IMPLEMENTER-CLINE | NB-FE-REVIEWER-OPENCODE | Blocked: waits for T-06 (same files) | — | T-00 review |
| T-01 | DB | Versioned migrations + RLS/security fixes | High | NB-DB-IMPLEMENTER-AGY | NB-DB-REVIEWER-KILO | **Completed**: merged `bbe6996` (not applied to any DB) | nb/T-01-db-migrations-rls | [tasks/T-01.md](tasks/T-01.md) |
| T-02 | DEVOPS/QA | ESLint, Jest + RNTL, GitHub Actions (typecheck + test) | Low | NB-DEVOPS-IMPLEMENTER-CLINE | NB-DEVOPS-REVIEWER-OPENCODE | Blocked: waits for T-06 | — | — |
| T-03 | BE | Remove the silent mock fallback; add explicit error states | Medium | NB-BE-IMPLEMENTER-KILO | NB-BE-REVIEWER-AGY | Pending | — | — |
| T-04 | SEC | Real Supabase Auth (Google + phone OTP) replacing the simulated login | High | NB-SEC-IMPLEMENTER-AGY | NB-SEC-REVIEWER-CLINE | Blocked: auth provider decisions | — | — |
| T-06 | DEVOPS | Upgrade Expo SDK 51 → 57 (reference: `origin/sean`) | High | NB-DEVOPS-BACKUP-IMPLEMENTER-AGY | NB-DEVOPS-REVIEWER-OPENCODE | **Approved by reviewer + Captain**; awaiting operator OK to merge | nb/T-06-expo-sdk-57 | [tasks/T-06.md](tasks/T-06.md) |
| T-05 | FE | Marker clustering + progressive price reveal (FR-03) | Medium | NB-FE-IMPLEMENTER-CLINE | NB-FE-REVIEWER-OPENCODE | Blocked: waits for T-06 | — | — |

## Decisions log
- 2026-11-29: Pilot area is **Davao**.
- 2026-11-29: Agy's Google quota is approved for implementation work.
- 2026-11-29: Auth methods: **Google sign-in or phone number** (provider and cost details still to confirm).
- 2026-11-29: The operator's marker-flicker changes were committed to `develop` (since renamed `ron-developer`) as `7a6a479`.
- 2026-11-29: The integration branch is **ron-developer**, per the operator. Task branches are cut from it and merged back by the Captain.
- 2026-11-29: The Expo SDK upgrade (option A) happens before any further frontend work. Sean's branch is a reference only.
- 2026-11-29: Auth recommendation: Google + Apple, with phone OTP later (needs a paid SMS provider). Awaiting the operator's confirmation.
- 2026-11-29: T-00 review verdict: CHANGES REQUIRED. Captain verified finding 1 (PriceMarker.tsx:48-54: tracking is never re-enabled after image load) and finding 3 (index.tsx:365: false 'No meals here' message during placeholder data).
- 2026-11-29: The operator approved the T-01 merge; merged as `bbe6996`.
- 2026-11-29: Agy Claude credits exhausted (429). T-01 and T-06 continued on `gemini-4-neon-high` from their checkpoints.
- 2026-11-29: The operator asked for the Supabase project to be restored, if it isn't billed. The project returns Cloudflare 521 (likely paused). The Captain has no dashboard access; the operator checks billing.
- 2026-11-29: Process issue: OpenCode interactive agents ignore `OPENCODE_CONFIG` (they use the background service), so the T-06 reviewer ran in Build mode on Big Pickle. The Captain verified it made no edits. Fix: relaunch OpenCode agents with `--standalone`.
- 2026-11-29: T-06 status-bar background removal accepted (SDK 57 edge-to-edge). A cream status-bar scrim is added to the T-07 scope.
