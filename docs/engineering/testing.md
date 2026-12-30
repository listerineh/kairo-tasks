# Testing

| | |
| --- | --- |
| **Purpose** | What is tested, how, and what must pass before a change lands |
| **Audience** | Engineers |
| **Last reviewed** | 2026-12-29, V 02.09.00 |

## The bar

A change is ready when:

- `flutter analyze` reports no issues;
- `flutter test` passes (620 tests at V 02.08.03);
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
| Docs | Every relative link and anchor in the repository's Markdown resolves | `flutter_test` | `test/docs/` |

Not automated: Postgres RLS and triggers. They are checked by hand against a local stack or a branch, as in [migrations](../operations/migrations.md#testing). No end-to-end tests run against a live backend.

## Helpers

| Helper | Role |
| --- | --- |
| `test/helpers/golden.dart` | `goldenTest(name, builder:, size:)` renders light, dark and largeText (200%) variants with the real Manrope font and real blurred shadows |
| `test/helpers/mocks.dart` | Shared fakes, including `FakeCurrentUser` |
| `test/helpers/test_database.dart` | `testDatabase()`: an in-memory `AppDatabase` |
| `test/flutter_test_config.dart` | Loads the app fonts once for the whole suite and installs the tolerant golden comparator |
| `test/helpers/tolerant_golden_comparator.dart` | Accepts up to 0.1% differing pixels: antialiasing noise between machines (up to 0.02% between the CI runner and a Mac), far below any real UI change |

## Goldens

```bash
flutter test --update-goldens test/goldens
```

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

The Edge Functions' logic sits in pure modules with Deno tests (`supabase/functions/*/*_test.ts`): `deno test supabase/functions/push/drain_test.ts supabase/functions/storage-cleanup/cleanup_test.ts`.

## Continuous integration

`.github/workflows/ci.yml` runs on every pull request and every push to `main`:

1. `flutter pub get`
2. `dart run build_runner build --delete-conflicting-outputs` (generated code is not committed)
3. `flutter gen-l10n`
4. `flutter analyze`
5. `flutter test`

A second job, `database`, runs on Ubuntu: it starts Supabase with the CLI, which applies every migration from zero, then runs the pgTAP and Deno tests. A migration that does not apply cleanly fails it.

The first job runs on macOS, where the goldens are recorded, with Flutter 3.47.1 as in the release workflows, and needs no secrets. When a golden fails, the diff images in `test/goldens/failures/` are uploaded as the `golden-failures` artifact. A red check blocks the merge; protect `main` with it as a required status check in the repository settings.

The release workflows (`release.yml`, `release_ios.yml`) build and publish on tags and do not run the tests again.
