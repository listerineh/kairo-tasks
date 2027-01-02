# Kairo - Project Guidelines

> Collaborative productivity app built with Flutter + Supabase. "Kairo" comes from the Greek concept of the opportune moment.

---

## Project Overview

Kairo is a mobile-first collaborative task management app with:

- Real-time task synchronization between users
- Calendar and priority views
- Social features (friends, shared calendars, shared tasks)
- Accessibility-first design (ADHD/Autism friendly)
- Open source, completely free tech stack

## Tech Stack

| Layer | Technology | Version |
| ------- | ----------- | --------- |
| Framework | Flutter | 3.47+ |
| Backend | Supabase (Free Tier) | - |
| Auth | Supabase Auth (Email + Google + Apple) | - |
| State Management | flutter_bloc (BLoC/Cubit) | 8.x |
| DI | get_it + injectable | 7.x / 2.x |
| Navigation | go_router | 14.x |
| Realtime | Supabase Realtime (Postgres Changes) | - |
| Local database | drift (SQLite) | 2.31 |
| Push Notifications | Firebase Cloud Messaging | - |

## Architecture

This project follows **Clean Architecture** with a **feature-first** folder structure. See [docs/engineering/architecture.md](docs/engineering/architecture.md) for full details.

### Key Rules

1. **Domain layer** is pure Dart. No Flutter imports, no external packages except `equatable` and `dartz`.
2. **Dependencies point inward**: Presentation → Domain ← Data.
3. **Each feature is self-contained**: its own data/, domain/, presentation/ layers.
4. **BLoC pattern**: Events in → States out. Never call BLoC methods directly from widgets.
5. **Repository pattern**: Always code against the abstract interface (in domain/), never the implementation.

## Design System

See [docs/engineering/design-system.md](docs/engineering/design-system.md) for the complete design system including tokens, colors, typography, and component guidelines.

### Quick Reference

- Style: **"Calma viva, con carácter"**: mature, elegant, alive (Kairo 2.0)
- Font: Manrope (bundled, weights 400-800) on every platform
- Palette: Niebla `#F1F2EF` ground, white cards, Tinta `#121417` text and the one dark `ink` surface, Pino `#1E5B45` brand, Lima `#C6E96F` accent on ink only, Albaricoque `#E58A52` for streaks (never text)
- Min touch target: 44x44px
- Line height: at least 1.35x for multi-line text
- Motion: springs from `app_motion.dart` through `context.motion`; respect reduced motion
- Kairo the calico cat is the app's character; see `docs/engineering/design-system.md`
- Build screens from the shared components in `lib/core/widgets/` (`KairoCard`, `KairoButton`, `KairoChip`, `KairoSheet`, `GroupedSection`); tab roots use a `largeTitle` header

### Design canvas

- The canvas shows the app as it is. A board added only to choose between designs is temporary.
- Once the owner chooses, build the chosen screen and put it in its screen's board in place of the old one, then delete the decision board.

## Code Conventions

### File Naming

- All files use `snake_case`
- BLoC files: `feature_bloc.dart`, `feature_event.dart`, `feature_state.dart` (or combined)
- Pages: `feature_page.dart`
- Widgets: `descriptive_name_widget.dart` or just `descriptive_name.dart`
- Entities: `entity_name.dart`
- Repositories: `feature_repository.dart`

### Import Order

1. Dart SDK imports
2. Flutter imports
3. Package imports (third-party)
4. Project imports (relative)

### BLoC Conventions

- Use `Cubit` for simple state (no complex event handling needed)
- Use `Bloc` when you need event-driven logic, transformations, or debouncing
- Always emit new state objects (immutable state)
- Name events as past tense actions: `TaskCreated`, `FilterChanged`
- Name states descriptively: `TasksLoading`, `TasksLoaded`, `TasksError`

### Widget Rules

- Prefer `const` constructors wherever possible
- Extract reusable widgets into separate files when used 2+ times
- Keep widget build methods lean (< 80 lines ideally)
- Use `context.read<Bloc>()` for events, `BlocBuilder` for state

### Error Handling

- Use `Either<Failure, T>` (from dartz) for repository return types
- Define specific `Failure` subclasses in `core/errors/failures.dart`
- Never catch generic `Exception` without reason
- Show user-friendly error messages, log technical details

## Commands

```bash
# Install dependencies
flutter pub get

# Run code generation (after adding @injectable annotations)
dart run build_runner build

# Run analyzer
flutter analyze

# Run tests
flutter test

# Run on iOS simulator
flutter run -d iPhone

# Run on connected device
flutter run

# Build APK (for Android testing)
flutter build apk --split-per-abi

# Build iOS (requires Xcode)
flutter build ios
```

## Environment, release and operations

These live in the handbook; this file does not repeat them.

| Topic | Document |
| --- | --- |
| Machine setup, `.env` variables, generated code | [docs/engineering/development.md](docs/engineering/development.md) |
| New Supabase project, Edge Functions, auth providers | [docs/operations/supabase.md](docs/operations/supabase.md) |
| Database changes (never apply to production without the owner's OK) | [docs/operations/migrations.md](docs/operations/migrations.md) |
| Versioning, Android and iOS pipelines, repository secrets, installing on a device | [docs/operations/release.md](docs/operations/release.md) |
| Data, access rules and the device schema | [docs/engineering/data-model.md](docs/engineering/data-model.md) |
| Offline sync rules | [docs/engineering/offline-sync.md](docs/engineering/offline-sync.md) |
| Testing and goldens | [docs/engineering/testing.md](docs/engineering/testing.md) |
| Privacy | [docs/security/privacy.md](docs/security/privacy.md) |

## Notifications Strategy

| Type | Channel | When |
| ------ | --------- | ------ |
| Task shared with you | Push (FCM) and inbox | Always |
| Friend request, or request accepted | Push (FCM) and inbox | Always |
| Shared task completed or unshared | Push (FCM) and inbox | Only if shared task; never to whoever did it |
| Shared task edited, streak milestone | Inbox only | Always |
| Reactions to an achievement of yours | Push (FCM) and inbox | One inbox line per card; the push waits 2 minutes, at most one an hour |
| Nudge | Push (FCM) and inbox | At most one per sender and task every 30 minutes |
| Task due soon | Local notification | Based on user preference |
| About to lose the streak | Local notification | 23:00, only if today is not earned and the streak is 1 or more; ignores quiet hours |
| Streak lost | Local notification | Right after midnight, or when quiet hours end |

Server events go through `private.notify` and local ones through `LocalScheduler`; both obey the person's settings (a level per category, quiet hours). With the app open, Kairo's banner shows instead of a push.

## Finishing a module

A module of the [capability map](docs/specs/groups-goals/MAP.md) is done only after all of these, in order:

1. **CI is green** on its pull request (`ci-ok`); read the result, never assume it.
2. **Restart the iOS simulator**, build and run the app on it, and walk through what the module changed.
3. **Docs are checked and updated**: every page the module touches (data model, offline sync, architecture, operations, privacy, roadmap, MAP, changelog), with its **Last reviewed** line bumped; `test/docs/links_test.dart` passes.
4. **Data security is reviewed** against the new structure: RLS and grants on every new or changed table, function and bucket; what each role and each viewer can read (no hidden field sent to the client); pgTAP tests for those rules; Supabase security advisors after applying to production.

## Replies

Agents answer the owner concisely: short messages, the result first, only what is new or needs a decision, no preambles or recaps.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for version history. Format: `V xx.yy.zz`

- xx = major version (breaking changes)
- yy = new important feature
- zz = minor change (every individual change)

### Version Source of Truth

The latest `CHANGELOG.md` entry is the single source of truth for the current app version. After every meaningful change:

1. Add or update a `V xx.yy.zz` entry at the top of `CHANGELOG.md`.
2. Use the latest changelog version when naming APKs, referencing releases, or communicating the current version.
3. Keep `CHANGELOG.md` in sync with shipped features, fixes, and migrations.

## Git

- Commits must be made in the user's name only.
- Commit messages must contain only the description of the changes.
- Do not include signatures, footers, `Co-Authored-By`, `Generated with`, or any bot attribution.
- Use **Conventional Commits** for all commit messages.
- When a push changes only specs or documentation, do not wait for CI: push, report the pull request and move on. Changes to code, tests, migrations or workflows still need a green `ci-ok`.

### Conventional Commits

Follow the format:

```
<type>(<scope>): <short description>
```

Common types:

| Type | Use for |
| ------ | --------- |
| `feat` | New feature or behavior |
| `fix` | Bug fix |
| `docs` | Documentation changes only |
| `style` | Code style changes that do not affect logic (formatting, missing semicolons, etc.) |
| `refactor` | Code refactoring without changing behavior |
| `perf` | Performance improvements |
| `test` | Adding or updating tests |
| `chore` | Build, CI, tooling, or dependency changes |
| `ci` | CI/CD configuration changes |

Examples:

```
feat(tasks): add shared friends chips to edit task sheet
fix(notifications): skip past reminder dates when scheduling
docs(readme): update environment setup instructions
chore(pubspec): bump version to 1.17.9+95
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines.
