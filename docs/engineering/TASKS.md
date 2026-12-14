# NearBites Task Register

Status values: Pending · Active · Blocked · In Review · Changes Required · Approved · Completed

| ID | Dept | Title | Risk | Implementer | Reviewer | Status | Branch | Brief |
|---|---|---|---|---|---|---|---|---|
| T-00 | FE | Review the marker-flicker commit `7a6a479` | Low | (operator's own work) | NB-FE-REVIEWER-OPENCODE | Changes Required: fixes go to T-07 | ron-developer | [log](../../../NearBites-worktrees/logs/T-00-NB-FE-REVIEWER-OPENCODE.md) |
| T-07 | FE | Marker photo-tracking fix, comparator, timers, accurate empty state, status-bar scrim | Medium | ~~NB-FE-IMPLEMENTER-CLINE~~ → **NB-FE-BACKUP-IMPLEMENTER-AGY** (backup activated) | NB-FE-REVIEWER-OPENCODE | Active | nb/T-07-marker-fixes | [tasks/T-07.md](tasks/T-07.md) |
| T-01 | DB | Versioned migrations + RLS/security fixes | High | NB-DB-IMPLEMENTER-AGY | NB-DB-REVIEWER-KILO | **Completed**: merged `bbe6996` (not applied to any DB) | nb/T-01-db-migrations-rls | [tasks/T-01.md](tasks/T-01.md) |
| T-02 | DEVOPS/QA | ESLint, Jest + RNTL, GitHub Actions (typecheck + lint + test) | Low | NB-DEVOPS-IMPLEMENTER-CLINE | NB-DEVOPS-REVIEWER-OPENCODE | Active | nb/T-02-lint-test-ci | [tasks/T-02.md](tasks/T-02.md) |
| T-03 | BE | Remove the silent mock fallback; add explicit error states | Medium | NB-BE-IMPLEMENTER-KILO | NB-BE-REVIEWER-AGY | Pending: after T-07 (index.tsx overlap) | — | — |
| T-04 | SEC | Real Supabase Auth (Google + Apple) replacing the simulated login | High | NB-SEC-IMPLEMENTER-AGY | NB-SEC-REVIEWER-CLINE | Active | nb/T-04-supabase-auth | [tasks/T-04.md](tasks/T-04.md) |
| T-06 | DEVOPS | Upgrade Expo SDK 51 → 57 (reference: `origin/sean`) | High | NB-DEVOPS-BACKUP-IMPLEMENTER-AGY | NB-DEVOPS-REVIEWER-OPENCODE | **Completed**: merged `57668b6` | nb/T-06-expo-sdk-57 | [tasks/T-06.md](tasks/T-06.md) |
| T-05 | FE | Marker clustering + progressive price reveal (FR-03) | Medium | NB-FE-IMPLEMENTER-CLINE | NB-FE-REVIEWER-OPENCODE | Blocked: waits for T-07 (same files) | — | — |

| T-09 | SEC | Dependency advisories: `cross-spawn` (critical, lockfile-only fix), `zod` v3 → v4 (high, breaking) | Medium | NB-SEC-IMPLEMENTER-AGY | NB-SEC-REVIEWER-CLINE | Pending: after T-08 (lockfile) | — | — |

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
- 2026-11-29: The operator approved the T-06 merge; merged as `57668b6`. ron-developer is now on Expo SDK 57.
- 2026-11-29: Auth decision confirmed: **Google + Apple now, phone OTP later.**
- 2026-11-29: The operator delegated edit and dev-command approvals inside each agent's own worktree to the Captain.
- 2026-11-29 05:40: **Backup activated on T-07.** NB-FE-IMPLEMENTER-CLINE (free Nemotron 3.5 Lightning) repeatedly failed to apply edits (one line changed in about 5 minutes, then tried `sed -i`, which was denied). Designated backup Kilo was skipped because its free tier routes to the same Nemotron family (shared-capacity risk). Handed to Agy on Gemini 4 Neon with the uncommitted one-line change kept. Review stays with OpenCode, so no Agy session reviews Agy's work.
- 2026-12-15: Repository hygiene pass (Captain): README added, `.env.example` documented, absolute `file://` doc links made relative, agent-state folders gitignored. gitleaks found no leaks in the full history. `npm audit`: 8 advisories (1 critical, 4 high, 3 moderate). The expo/expo-router/query-string ones are fixed by T-08 (SDK 58); `cross-spawn` and `zod` are tracked as T-09. `expo-doctor` flags the app icon (JPG, must be PNG); the fix is added to T-08's scope.
