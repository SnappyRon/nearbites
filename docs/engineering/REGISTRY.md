# NearBites Agent Registry

The Captain (Claude Code) maintains this file. It lists only external CLI agents; no Claude subagents are used.
Status values: **Verified** (a smoke test passed), **Active** (working on a task now), **Standby** (configured but not started).

## Platforms (verified 2026-11-29)

| Platform | Version | Auth | Model used | How it's started | Usage telemetry |
|---|---|---|---|---|---|
| Agy | 1.5.17 | Google account (approved quota, **shared with davao-bank**) | `gemini-4-neon-high`. Claude models are **out of AI credits** (429 RESOURCE_EXHAUSTED, 2026-11-29) | herdr tab: `agy --mode accept-edits --model gemini-4-neon-high` (reviewers `--mode plan`) | Token counts in JSON results only |
| Kilo | 7.8.32 | Kilo Gateway, balance $0 | `kilo/kilo-auto/free` | herdr tab: `kilo -m kilo/kilo-auto/free` (reviewers `--agent plan`) | `kilo stats` |
| OpenCode | 2.4.1 | none (free Zen models) | `opencode/deepseek-v4.1-flash-free` | herdr tab with `XDG_STATE_HOME=~/.opencode-state` and `OPENCODE_CONFIG=NearBites-worktrees/config/opencode-{implementer,reviewer}.json`. Launch with `opencode --standalone`, otherwise the background service ignores OPENCODE_CONFIG. The interactive mode has no `-m`/`--agent` flags; the reviewer config denies edits | `opencode stats` |
| Cline | 3.0.75 | Cline account (`cline-pass`) | `nvidia/nemotron-3.5-lightning-free`. Mimo was requested but `cline-free/mimo-v2.6-flash` returns 'Free model promotion ended' | herdr tab: `cline` (reviewers `--plan`) | session history only |

Shared-quota risk: Kilo, OpenCode and Cline all run on free tiers. Each should use a different free model, so they don't all compete for the same one (e.g. `nemotron-3.5-lightning`).
Agy is the only platform with strong models, which makes it a single point of failure for high-risk work. Its Claude credits are already exhausted; Gemini still works.
Kilo is a fork of OpenCode, so avoid having those two review each other's work.

## Smoke tests (2026-11-29)

| Agent name | Platform | Session / conversation | Result |
|---|---|---|---|
| NB-WATCHDOG-KILO | Kilo | title `NB-WATCHDOG-KILO` | ✅ replied (6.5s) |
| NB-FE-REVIEWER-OPENCODE | OpenCode | title `NB-FE-REVIEWER-OPENCODE` | ✅ replied (1.2s) |
| NB-FE-IMPLEMENTER-CLINE | Cline | — | ✅ replied (5.6s); its self-reported model name was unreliable |
| NB-DB-IMPLEMENTER-AGY | Agy | `b026d649-6a11-4670-91fe-8dbaa4d8a0c0` | ✅ replied (2.1s, 15,495 tokens) |

## Assignments

| Dept | Implementer | Reviewer | Backup implementer | Backup reviewer |
|---|---|---|---|---|
| DB | NB-DB-IMPLEMENTER-AGY | NB-DB-REVIEWER-KILO | NB-DB-BACKUP-IMPLEMENTER-OPENCODE | NB-DB-BACKUP-REVIEWER-CLINE |
| SEC | NB-SEC-IMPLEMENTER-AGY | NB-SEC-REVIEWER-CLINE | NB-SEC-BACKUP-IMPLEMENTER-KILO | NB-SEC-BACKUP-REVIEWER-OPENCODE |
| FE | NB-FE-IMPLEMENTER-CLINE | NB-FE-REVIEWER-OPENCODE | NB-FE-BACKUP-IMPLEMENTER-KILO | NB-FE-BACKUP-REVIEWER-AGY |
| BE | NB-BE-IMPLEMENTER-KILO | NB-BE-REVIEWER-AGY | NB-BE-BACKUP-IMPLEMENTER-CLINE | NB-BE-BACKUP-REVIEWER-OPENCODE |
| QA | NB-QA-IMPLEMENTER-OPENCODE | NB-QA-REVIEWER-CLINE | NB-QA-BACKUP-IMPLEMENTER-KILO | NB-QA-BACKUP-REVIEWER-AGY |
| DEVOPS | NB-DEVOPS-IMPLEMENTER-CLINE | NB-DEVOPS-REVIEWER-OPENCODE | NB-DEVOPS-BACKUP-IMPLEMENTER-AGY | NB-DEVOPS-BACKUP-REVIEWER-KILO |
| WATCHDOG | NB-WATCHDOG-KILO (read-only, runs at Captain checkpoints) | — | NB-WATCHDOG-BACKUP-OPENCODE | — |

## herdr (workspace `w2`, NearBites)
Every agent is a herdr tab labelled `<role marker> · <DEPT> · <herdr-name> (<tool>)`. herdr names are at most 32 characters, so `bkimpl` = backup implementer and `bkrev` = backup reviewer.
26 agents are live as of 2026-11-29: the Captain (`nearbites-main`) plus the 25 NB roles in the Assignments table and the Watchdog backup. All are idle unless a task is listed in TASKS.md.
- Active: `nb-db-implementer-agy` (T-01 tab, worktree T-01), `nb-devops-bkimpl-agy` (T-06 tab, worktree T-06), `nb-db-reviewer-kilo` (reviewing T-01).
- Operator-delegated approvals: the Captain may answer folder-trust and read-only access dialogs for NearBites and NearBites-worktrees. Any other dialog goes to the operator.
- Agy has no shell permission in herdr tabs. It writes files with its edit tool, and the Captain runs the checks and commits on its behalf.

## Rules
- Each implementer works in its own git worktree, on branch `nb/<TASK-ID>-…` cut from `ron-developer`.
- The Captain merges into `ron-developer`. `main` changes only with operator approval.
- Agents never get `.env` and never connect to the live Supabase project.
- Reviewers run read-only (Kilo `--agent plan`, OpenCode reviewer config, Agy `--mode plan`, Cline `--plan`).
