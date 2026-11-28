# NearBites Agent Registry

The Captain (Claude Code) maintains this file. It lists only external CLI agents; no Claude subagents are used.
Status values: **Verified** (a smoke test passed), **Active** (working on a task now), **Standby** (configured but not started).

## Platforms (verified 2026-11-29)

| Platform | Version | Auth | Model used | How it's started | Usage telemetry |
|---|---|---|---|---|---|
| Agy | 1.5.17 | Google account (approved quota) | `claude-opus-5-5-high` for high-risk work; default Claude Sonnet 5.5 | `agy -p … --output-format json` | Token counts in each JSON result |
| Kilo | 7.8.32 | Kilo Gateway, balance $0 | `kilo/kilo-auto/free` | `kilo run --title <NAME> -m …` | `kilo stats` |
| OpenCode | 2.4.1 | none (free Zen models) | `opencode/deepseek-v4.1-flash-free` | `XDG_STATE_HOME=~/.opencode-state opencode run --title <NAME> …` | `opencode stats` |
| Cline | 3.0.75 | Cline account (`cline-pass`) | `nvidia/nemotron-3.5-lightning-free` (configured) | `cline --auto-approve false -c <dir> …` | session history only |

Shared-quota risk: Kilo, OpenCode and Cline all run on free tiers. Each should use a different free model, so they don't all compete for the same one (e.g. `nemotron-3.5-lightning`).
Agy is the only platform with strong models, which makes it a single point of failure for high-risk work.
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

## Rules
- Each implementer works in its own git worktree, on branch `nb/<TASK-ID>-…` cut from `ron-developer`.
- The Captain merges into `ron-developer`. `main` changes only with operator approval.
- Agents never get `.env` and never connect to the live Supabase project.
- Reviewers run read-only (OpenCode `--agent plan`, Agy `--mode plan`).
