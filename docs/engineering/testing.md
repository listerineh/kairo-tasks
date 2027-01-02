# Testing

| | |
| --- | --- |
| **Purpose** | What is tested, how, and what must pass before a change lands |
| **Audience** | Engineers |
| **Last reviewed** | 2027-01-01, V 02.17.00 |

## The bar

A change is ready when:

- `flutter analyze` reports no issues;
- `flutter test` passes (1018 tests at V 02.17.00: 787 in the `flutter` job, 231 skipped on a Mac, which are the goldens);
- new or changed screens have reviewed goldens in light, dark and 200% text.

Behavior changes come with tests in the same commit.

## Levels

| Level | Covers | Tools | Lives in |
| --- | --- | --- | --- |
| Unit | Domain rules (outbox merge, goal progress, mascot mood, focus session), models | `flutter_test` | `test/features/<feature>/domain/`, `test/core/` |
| Repository | Offline-first behavior against an in-memory database and a mocked remote: stored-first reads, queued writes, reconnect, conflict rules, error codes | `mocktail`, drift in memory (`testDatabase()`) | `test/features/<feature>/data/` |
| BLoC / Cubit | Event or method → state sequences | `bloc_test` | `test/features/<feature>/presentation/` |
| Widget | Rendering, interaction, accessibility labels, with mocked blocs | `flutter_test`, `MockBloc` / `MockCubit` | `test/features/<feature>/presentation/` |
| Golden | Pixel snapshots of components and screens | `goldenTest` helper | `test/goldens/` |
| Database migration | Every drift schema upgrade | drift `SchemaVerifier` | `test/core/database/` |
| Texts | No key is written twice in an `.arb` file (the last one would win in silence) | `flutter_test` | `test/l10n/` |
| Docs | Every relative link and anchor in the repository's Markdown resolves | `flutter_test` | `test/docs/` |
| Database (server) | RLS per role, friend requests, error-code triggers, jobs, notifications (settings, quiet hours, devices), streak days, activity, blocks, reports, reactions and profiles | pgTAP | `supabase/tests/database/` |
| Edge Functions | Queue draining and storage cleanup rules | Deno tests | `supabase/functions/*/` |

No end-to-end tests run against a live backend.

## Helpers

| Helper | Role |
| --- | --- |
| `test/helpers/golden.dart` | `goldenTest(name, builder:, size:)` renders light, dark and largeText (200%) variants with the real Manrope font and real blurred shadows |
| `test/helpers/mocks.dart` | Shared fakes, including `FakeCurrentUser` |
| `test/helpers/test_database.dart` | `testDatabase()`: an in-memory `AppDatabase` |
| `test/flutter_test_config.dart` | Loads the app fonts once for the whole suite and installs the tolerant golden comparator |
| `test/helpers/tolerant_golden_comparator.dart` | Accepts up to 0.1% differing pixels: antialiasing noise between machines, far below any real UI change |

## Goldens

Goldens are recorded and compared **on Linux**, where CI runs them; text rasterizes differently on macOS. On a Mac, `flutter test` skips them (`goldensRunHere` in `test/helpers/golden.dart`). To record them, push the branch and either add the label `update-goldens` to its pull request or, once the workflow is on `main`, run:

```bash
tool/update_goldens.sh
```

The `update-goldens` workflow records them on Ubuntu and uploads them; the script waits for it and copies the PNGs into `test/goldens/` (with the label, bring them home with `gh run download <run> --name goldens-linux`). `GOLDENS=1 flutter test test/goldens` renders them on a Mac for a quick look; never commit PNGs made off Linux.

Review every changed PNG before committing it. Wrap golden widgets in a `Scaffold`, so text gets a `Material` ancestor and no debug underline. Wrap anything with Kairo in `disableAnimations: true`, so it settles. Network images are replaced by their placeholder, which keeps goldens deterministic.

## Database migrations

When the drift schema version goes up:

```bash
dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/
dart run drift_dev schema generate drift_schemas/ test/core/database/generated/
```

Then add a test to `test/core/database/migration_test.dart` that starts at each previous version and calls `migrateAndValidate` to the new one.

Server migrations have pgTAP tests in `supabase/tests/database/` (access rules, error-code triggers, jobs, the push queue, the `focus:` channels). Run them on a local stack:

```bash
supabase start
supabase test db
```

The Edge Functions' logic sits in pure modules with Deno tests (`supabase/functions/*/*_test.ts`): `deno test --allow-read=supabase/migrations supabase/functions/push supabase/functions/storage-cleanup/cleanup_test.ts`. The templates test reads the notification catalog from the migration, so a type without words in both languages fails.

## Continuous integration

`.github/workflows/ci.yml` runs on every pull request and every push to `main` ([SPEC-ci-speed](../specs/groups-goals/SPEC-ci-speed.md)). A first `changes` job looks at the changed files, and each job runs only when its files change. On `main` every job runs.

| Job | Runner | Runs on a pull request when | Does |
| --- | --- | --- | --- |
| `flutter` | Ubuntu | `lib/`, `test/`, `assets/`, `pubspec.*`, analyzer or l10n config change | `build_runner`, `gen-l10n`, `flutter analyze`, every test outside `test/goldens/` |
| `goldens` | Ubuntu | Screens, widgets, theme, strings, assets, goldens or test helpers change | `flutter test test/goldens` |
| `docs` | Ubuntu | Only Markdown changes | `flutter test test/docs` (links and anchors) |
| `database` | Ubuntu | `supabase/` changes | Starts Supabase (every migration from zero), pgTAP and Deno tests |
| `ci-ok` | Ubuntu | Always | Red if any job failed or was cancelled; skipped jobs pass |

Every job runs on Ubuntu, so no pull request waits for a macOS runner. When a golden fails, the diff images in `test/goldens/failures/` are uploaded as the `golden-failures` artifact. The Flutter SDK, the pub cache and the `build_runner` outputs are cached. Every job uses Flutter 3.47.1, as in the release workflows, and needs no secrets.

Protect `main` with **`ci-ok`** as the only required status check: jobs can be added or renamed without touching the protection.

The release workflows (`release.yml`, `release_ios.yml`) build and publish on tags and do not run the tests again. They cache the Flutter SDK and pub cache, Gradle (Android) and CocoaPods (iOS).
