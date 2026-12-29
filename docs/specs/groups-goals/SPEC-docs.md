# Spec: Professional documentation (`docs`)

> Status: approved and built, 2026-12-29.
> Target: `V 02.08.01` (docs only, no app change).

## Objective

Kairo's code is already built like a product: Clean Architecture, offline sync, RLS, CI and store releases. The docs still read like a learning project. The README invites "developers of all levels", walks through installing Homebrew, and has a roadmap that stops at 2.1. The schema docs are missing goals, task photos and the local database. Release steps are split between `AGENTS.md` and `docs/ios-release.md`.

The goal is documentation in the style of a company's engineering handbook. Each reader finds what they need in under a minute:

| Reader | Needs |
| --- | --- |
| Someone evaluating the app | What Kairo is, what it does, what it runs on, its status |
| A new engineer | Running it locally in 15 minutes; how the code is organized and why |
| The owner operating it | Applying migrations safely, releasing to both stores, handling an incident |
| A security or privacy reviewer | What data is kept, where, who can read it, how it is deleted |

Success: every statement in the docs is true of the code at `V 02.08.00`, every relative link resolves, and nothing reads as tutorial or hobby material.

## Acceptance criteria

### 1. README (rewritten)

1. **Header:**
   - The logo.
   - A one-line description of the product.
   - Badges: CI status, latest version (from the changelog), Flutter version, license.
2. **Overview:** two short paragraphs (what it is, who it is for) and a strip of 3–4 screenshots (Hoy, Planear, Foco, Juntos) in `docs/assets/screenshots/`, taken on the iOS simulator in light mode.
3. **Capabilities:**
   - A grouped list: Planning, Focus, Collaboration, Offline, Accessibility, Privacy.
   - One line each, with no emoji or superlatives.
4. **Architecture at a glance:** one Mermaid diagram covering the app layers, Supabase (Postgres + RLS, Auth, Realtime, Storage, Edge Functions) and FCM, linked to the full doc.
5. **Quick start:** at most 5 commands, assuming Flutter is installed. The full machine setup moves to `docs/engineering/development.md`.
6. **Documentation:** links to the handbook index (`docs/README.md`), not a long table.
7. **Project status, Security, Contributing, License:** one short block each, linking to `CHANGELOG.md`, `SECURITY.md`, `CONTRIBUTING.md` and `LICENSE`.
8. **Removed:**
   - The old roadmap (replaced by `docs/product/roadmap.md`).
   - The Homebrew walkthrough.
   - "Acknowledgments".
   - Emoji.

### 2. Handbook (`docs/`)

```
docs/
├── README.md                   index: what lives where, by reader
├── product/
│   ├── overview.md             product, principles, feature catalog with status
│   ├── roadmap.md              shipped, in progress, next (from MAP.md + CHANGELOG)
│   └── store-listing.md        (moved)
├── engineering/
│   ├── architecture.md         (moved, updated) layers, features, DI, navigation, realtime
│   ├── data-model.md           NEW every table, bucket, RLS matrix, triggers, error codes, drift schema
│   ├── offline-sync.md         NEW caches, outboxes, last-write-wins, retry and drop rules
│   ├── design-system.md        (moved from design.md, checked against tokens)
│   ├── development.md          NEW setup, env, codegen, l10n, running on devices
│   └── testing.md              NEW strategy, goldens, migration tests, what CI runs
├── operations/
│   ├── supabase.md             (moved from supabase-setup.md) + Edge Functions catalog
│   ├── migrations.md           NEW how a migration is written, tested, approved, applied, rolled back
│   ├── release.md              NEW Android + iOS + versioning in one place (absorbs ios-release.md)
│   └── launch-checklist.md     (moved)
├── security/
│   └── privacy.md              NEW data inventory, retention, deletion, store privacy labels
├── adr/                        NEW Architecture Decision Records
│   └── 0001 … 0008
├── history/
│   └── redesign-plan-2.0.md    (moved, marked shipped)
└── specs/                      (unchanged) MAP.md and module specs
```

- **`data-model.md`:**
  - Every table: profiles, tasks, shared_tasks, friendships, nudges, goals, task_photos, and any others in the migrations.
  - Their columns, indexes and RLS.
  - A **who-can-do-what matrix** (owner / shared friend / other) per table and bucket.
  - The custom error codes (`KG001`, `KP001`).
  - The drift schema v3 tables.
- **`offline-sync.md`:**
  - The three outboxes (tasks, goals, photos) and their ordering rules.
  - `guardRemote` and how codes map: `23503` retries, `23505` is treated as an update, and `KG001` / `KP001` are dropped.
  - What works offline per feature.
- **ADRs**, back-filled from decisions already made, each as Context / Decision / Consequences / Status:
  1. Clean Architecture, feature-first, with BLoC.
  2. Supabase as the backend.
  3. Offline-first with an outbox and last-write-wins.
  4. drift (SQLite) for the local store.
  5. Manrope as the single font family.
  6. Private bucket and signed URLs for task photos.
  7. Spec-driven delivery with a capability map.
  8. Conventional Commits and the changelog as the version source.
- Every doc opens with a header block: **Purpose**, **Audience**, **Last reviewed** (date and version).

### 3. Root files

- **`CONTRIBUTING.md`:**
  - Branch naming and Conventional Commits.
  - The definition of done: analyze clean, tests, goldens reviewed, changelog, docs updated.
  - The PR checklist.
  - Spec-first for non-trivial work.
- **`SECURITY.md`:** how to report a vulnerability privately (GitHub private vulnerability reporting), the supported versions, and the response targets.
- **`AGENTS.md`:**
  - Stays the guide for AI agents.
  - Its release and setup sections shrink to links into the handbook, so there is one source for each topic.
  - The personal device name and UDID become placeholders.

### 4. Quality bar

- English, present tense, active voice. No emoji, no "awesome / simple / just", no tutorial asides.
- Commands are copy-pasteable and were run while writing. Names (files, classes, routes, tables) match the code.
- No personal data: no names, emails, device IDs or project refs beyond what the app already publishes.
- Mermaid for diagrams (GitHub renders them). No images of text.
- **A test, `test/docs/links_test.dart`,** walks every `.md` file in the repo (except `build/` and `.dart_tool/`). It fails when a relative link or anchor points nowhere. It runs with `flutter test`, so CI enforces it.

## Out of scope

- App code changes, the store listing copy, a docs website, and translating docs into Spanish.
- The specs in `docs/specs/` stay as they are (they are the delivery record).

## Commands

```bash
flutter test test/docs/links_test.dart
flutter test
flutter analyze
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env   # screenshots
```

## Testing strategy

- The link test above, plus a check that every `docs/**/*.md` starts with the header block.
- Manual review: the owner reads the README and `docs/README.md` on GitHub, where the Mermaid diagrams render.
- A spot check that data-model.md matches the migrations: every `create table` in `supabase/migrations/` has a section.

## Boundaries

- **Always:** move files with `git mv` so history follows them; update every link to a moved file in the same commit.
- **Ask first:** deleting any existing doc instead of moving it; changing `LICENSE`; anything in `AGENTS.md` beyond the shrink and placeholder above.
- **Never:** document behaviour the code does not have, put secrets or real keys in examples, or touch app code.

## Success criteria

- README and handbook match `V 02.08.00`, reviewed by the owner on GitHub.
- `flutter test` is green, including the link test.
- Each of the four readers in the Objective finds their entry point from the README in one click.
- `CHANGELOG.md` has `V 02.08.01 - Documentation`.

## Open questions

1. **Is `listerineh/kairo-tasks` public?** It sets the tone of CONTRIBUTING (outside contributors vs internal team). Default: write it for a team, and keep it valid for outside PRs.
2. **Security contact:** GitHub private vulnerability reporting (default) or an email address.
3. **Screenshots:** new ones from the simulator (default), or the existing store images if you have them.
4. **AGENTS.md:** replace the personal iPhone name and UDID with placeholders? Default: yes.

## Deviations (as built)

- **Screenshots:** the README uses the existing store screenshots in `store/screenshots/ios-6.9/` (from 2.1) instead of new ones, so `docs/assets/` was not created.
- **Badges:** there is no test workflow, so the CI badges show the two release workflows. `docs/engineering/testing.md` records that CI does not run `flutter analyze` or `flutter test`.
- **Doc paths in code comments and migrations** were updated to the new locations. That is a comment-only change, not an app change.
- **`CLAUDE.md`** now points to the capability map and the handbook instead of the archived redesign plan.
- **Found while documenting (not fixed here):** deleting an account leaves the cached goals, the photos and their outboxes on the device. Recorded as a known gap in `offline-sync.md` and `privacy.md`.

