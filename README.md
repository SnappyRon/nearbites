<p align="center">
  <img src="docs/assets/mascot.jpg" alt="NearBites mascot: an eagle food scout in aviator goggles holding a steaming bowl" width="160" />
</p>

<h1 align="center">NearBites</h1>

<p align="center"><strong>Good food is closer than you think.</strong><br/>
A mobile, map-first app for finding real meals nearby by price, photo and distance.</p>

---

NearBites answers one question: *"What can I eat near me within my budget?"* Instead of listing restaurants, it shows **individual meals** on a map with their actual prices. You set a budget, tap a price marker, and immediately see a photo of the food, the price, the venue and how far away it is, then open directions in your maps app.

The first pilot area is **Davao City, Philippines**. The app is aimed at students, office workers and local explorers who care about price and proximity, and at small food businesses that are hard to find on generic maps.

> **Status: in active development (pre-pilot).** The discovery experience (map, budget filter, photo-first bottom sheet, search, directions) works today. Accounts and community contributions are being built now. See [Project status](#project-status) for an honest breakdown.

## Contents

- [Features](#features)
- [Tech stack](#tech-stack)
- [Architecture](#architecture)
- [Getting started](#getting-started)
- [Environment variables](#environment-variables)
- [Database](#database)
- [Project structure](#project-structure)
- [Quality checks](#quality-checks)
- [Security](#security)
- [Project status](#project-status)
- [Documentation](#documentation)
- [License](#license)

## Features

**Available now**

- **Map-first discovery:** a full-screen map that loads only the meals inside the visible area. Requests are debounced while you pan, and the app never downloads the full dataset.
- **Budget filter:** quick budget chips plus a custom maximum price, applied by the database query.
- **Photo-first preview:** tapping a price marker opens a bottom sheet showing the food photo, meal name, price, venue and distance in the collapsed state.
- **Expanded meal detail:** a photo carousel, a price-freshness badge, other meals at the same venue, and directions, save and share actions.
- **Search:** debounced search across meals, food terms and venues, plus a list of neighbourhoods.
- **Directions:** opens the native maps app, or a web fallback.
- **Location handling:** foreground-only permission, with a fallback to the pilot area when access is denied.
- **Browsing without an account:** discovery never asks you to sign in.

**In progress** (tracked in [`docs/engineering/TASKS.md`](docs/engineering/TASKS.md))

- Real sign-in with Google and Apple through Supabase Auth, replacing the current simulated login.
- Favourites, price confirmations and corrections, community submissions and content reports that save to the backend. Today these UI actions only change local state.
- Marker clustering with prices revealed as you zoom in, plus fixes to marker rendering.
- Automated tests, linting and CI.

## Tech stack

| Layer | Technology |
|---|---|
| Mobile app | React Native 0.86, Expo SDK 57, TypeScript (strict) |
| Navigation | Expo Router (file-based, typed routes, `nearbites://` deep links) |
| Maps & location | `react-native-maps`, `expo-location` (foreground only) |
| Backend | Supabase: PostgreSQL + PostGIS, Auth, Row Level Security |
| Server state | TanStack Query v5 |
| Client state | Zustand |
| Forms & validation | React Hook Form + Zod |
| Bottom sheet & motion | `@gorhom/bottom-sheet` v5, Reanimated 4 |

## Architecture

```
┌──────────────────────────── Mobile app (Expo) ─────────────────────────────┐
│  Screens (Expo Router)  →  feature hooks (TanStack Query)  →  MapService   │
│                                                              │             │
│                                             ┌────────────────┴──────────┐  │
│                                             │ SupabaseMapService (live) │  │
│                                             │ MockMapService (fallback) │  │
│                                             └────────────────┬──────────┘  │
└──────────────────────────────────────────────────────────────┼─────────────┘
                                                               │ anon key + RLS
                                         ┌─────────────────────▼──────────────┐
                                         │ Supabase                           │
                                         │  RPC: get_viewport_meals (PostGIS) │
                                         │       search_food_and_places       │
                                         │       get_meal_details             │
                                         │  Tables protected by RLS           │
                                         └────────────────────────────────────┘
```

Key design decisions:

- **Viewport queries:** meals are fetched by map bounds using a PostGIS GIST index ([ADR-002](docs/decisions/ADR-002-postgis-viewport-query-strategy.md)).
- **Lightweight markers:** marker payloads are kept separate from the full meal-detail payload.
- **Append-only price history:** price changes add history rows and are never overwritten ([ADR-003](docs/decisions/ADR-003-append-only-price-history.md)).
- **Map provider behind a service boundary:** the provider can be swapped later ([ADR-001](docs/decisions/ADR-001-map-provider-abstraction.md)).
- **Progressive authentication:** sign-in is requested only for actions that need it ([ADR-004](docs/decisions/ADR-004-progressive-authentication-state-machine.md)).

The full design is in [`docs/architecture.md`](docs/architecture.md).

## Getting started

### Prerequisites

- **Node.js** 20.19.4+, 22.13+ or 24.3+, as required by React Native 0.86 (developed and tested with Node 24.12 and npm 11.6)
- **One of:** the Expo Go app (SDK 57) on a phone, Xcode with an iOS Simulator, or Android Studio with an emulator
- *Optional:* a Supabase project, for live data instead of mock data

### Install and run

```bash
git clone https://github.com/SnappyRon/nearbites.git
cd nearbites
npm install
cp .env.example .env    # optional: add Supabase credentials for live data
npx expo start          # then press i (iOS), a (Android) or scan the QR code with Expo Go
```

If no Supabase credentials are set, the app logs a warning and runs on **bundled mock data** for Davao City. You can explore the full discovery flow without any backend.

### Available scripts

| Command | What it does |
|---|---|
| `npm start` | Start the Expo dev server |
| `npm run ios` / `npm run android` | Start and open on a simulator or emulator |
| `npm run typecheck` | Run the TypeScript compiler (`tsc --noEmit`) |
| `npx expo export --platform ios --platform android` | Produce production JS bundles (a quick build check) |

## Environment variables

Copy `.env.example` to `.env`. Both values are **public client values** and are bundled into the app.

| Variable | Required | Description |
|---|---|---|
| `EXPO_PUBLIC_SUPABASE_URL` | No (mock data if unset) | Your Supabase project URL |
| `EXPO_PUBLIC_SUPABASE_ANON_KEY` | No (mock data if unset) | The project's **anon** (public) key. Access is limited by Row Level Security. |

Never put the Supabase **service-role** key or any other privileged secret in `.env`. Anything prefixed with `EXPO_PUBLIC_` ships inside the app bundle.

## Database

The schema is managed as versioned SQL migrations in [`supabase/migrations/`](supabase/migrations):

| File | Purpose |
|---|---|
| `20261129000001_baseline.sql` | Tables, PostGIS indexes, RPC functions, RLS policies |
| `20261129000002_security_fixes.sql` | RLS hardening: privileged profile columns locked, photo and price-history read policies, enforced pending submissions, an append-only price-history trigger, a moderator-reviewed report threshold, a pinned `search_path` on `SECURITY DEFINER` functions, and capped, escaped search |
| `supabase/seed.sql`, `supabase/seed_davao.sql` | Idempotent sample data (Manila and the Davao pilot area) |
| `supabase/tests/rls_checks.sql` | SQL assertions that verify each security policy (runs inside a transaction and rolls back) |

To set up a local database with the [Supabase CLI](https://supabase.com/docs/guides/local-development):

```bash
supabase init                        # first time only: creates supabase/config.toml
supabase start                       # local Postgres + PostGIS (requires Docker)
supabase db reset                    # applies migrations, then supabase/seed.sql
export DATABASE_URL=postgresql://postgres:postgres@127.0.0.1:54322/postgres
psql "$DATABASE_URL" -f supabase/seed_davao.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_checks.sql
```

> The migrations have been reviewed but not yet run against a live database. Running the RLS suite locally is the first verification step.

`supabase/schema.sql` is the original single-file schema, kept for reference only. The migrations are the source of truth. The data model is documented in [`docs/database.md`](docs/database.md).

## Project structure

```
.
├── src/
│   ├── app/                 # Expo Router screens
│   │   ├── (tabs)/          #   Map, Saved, Add, Profile
│   │   └── (modals)/        #   Search, Auth
│   ├── features/
│   │   ├── map/             # viewport query hook, markers, budget filter, location
│   │   └── meals/           # bottom sheet, meal detail, photos, price freshness
│   ├── services/            # MapService boundary: Supabase + mock implementations
│   ├── components/          # shared primitives (Box, Text, Button, Card) + ErrorBoundary
│   ├── store/               # Zustand stores (discovery filters, auth state)
│   ├── lib/                 # Supabase client, TanStack Query client
│   └── theme/               # colour, spacing and typography tokens
├── supabase/                # migrations, seed data, RLS test suite
└── docs/                    # product spec, architecture, ADRs, design system, engineering log
```

## Quality checks

| Check | Command | Current result |
|---|---|---|
| Type checking (strict) | `npm run typecheck` | Passes, 0 errors |
| Production bundle (iOS + Android) | `npx expo export --platform ios --platform android` | Builds successfully |
| Secret scanning (full git history) | `gitleaks git --log-opts="--all"` | No leaks found |
| Project health | `npx expo-doctor` | 1 issue: the app icon must be PNG (fix scheduled with the SDK 58 upgrade) |
| Unit, component and E2E tests | n/a | Not yet available. Jest + React Native Testing Library, ESLint and a GitHub Actions workflow are being added. |

## Security

- **Least privilege on the client:** the app only ever holds the Supabase anon key. All data access is governed by **Row Level Security**, and privileged operations stay server-side.
- **Hardened policies:** users can't change privileged profile fields (e.g. `is_moderator`). Community submissions are always stored as `pending`. Reports flag a single item for moderator review instead of hiding content automatically. Price history can't be edited or deleted by clients.
- **Privacy:** location is requested in the foreground only, background location is explicitly disabled in the app config, and location history isn't stored.
- **Secrets:** `.env` is gitignored, and the full git history has been scanned with gitleaks with no findings.
- **Known dependency advisories:** `npm audit` currently reports 8 advisories in transitive Expo tooling and `zod`. They are fixed by the Expo SDK 58 upgrade and a planned `zod` v4 migration, both tracked in the task register.

Please report security issues privately to the repository owner rather than opening a public issue.

## Project status

The work follows the MVP specification's functional requirements (FR-01 to FR-16):

| Area | Status |
|---|---|
| Location, viewport loading, budget filter, photo-first sheet, directions | Done |
| Meal detail, search, sharing | Partly done (venue hours, place search and share links still to come) |
| Database schema, migrations and RLS hardening | Done (not yet deployed to a hosted project) |
| Sign-in, favourites, submissions, price confirmation, reports | In progress |
| Marker clustering, venue detail screen, moderation tools | Planned |
| Tests, CI/CD, crash reporting and analytics | Planned |

Day-to-day progress, decisions and reviews are recorded in [`docs/engineering/TASKS.md`](docs/engineering/TASKS.md).

## Documentation

| Document | Contents |
|---|---|
| [`docs/product.md`](docs/product.md) | Product requirements and acceptance criteria |
| [`docs/user-flows.md`](docs/user-flows.md) | User journeys and screen states |
| [`docs/design-system.md`](docs/design-system.md) | Brand colours, typography, components, marker states |
| [`docs/architecture.md`](docs/architecture.md) | System architecture |
| [`docs/database.md`](docs/database.md) | Data model and PostGIS strategy |
| [`docs/api.md`](docs/api.md) | RPC and service contracts |
| [`docs/decisions/`](docs/decisions) | Architecture decision records |
| [`docs/engineering/`](docs/engineering) | Task register, review records and the engineering process |

## License

No open-source license has been applied yet, so all rights are reserved by the author. Contact the repository owner before reusing any part of this project.

---

Built by [SnappyRon](https://github.com/SnappyRon).
