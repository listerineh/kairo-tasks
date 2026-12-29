# Spec: local-db (SQLite on the device)

> Module `local-db` of the [capability map](MAP.md). Depends on `offline-first` (merged in V 02.03.00). Status: approved 2026-12-29 and implemented.

## Objective

Move the on-device cache from `SharedPreferences` to SQLite, before goals and groups add more local data.

Today, every cache entry is one JSON string in `SharedPreferences`, which is `NSUserDefaults` on iOS and an XML file on Android:

- tasks (`tasks_cache_v1_<uid>`)
- the outbox (`tasks_outbox_v1_<uid>`)
- profile, friends, requests and the friends' calendar (`json_cache_v1.<uid>.<key>`)

Every read parses the whole blob and every write rewrites it. That works for dozens of rows but not for hundreds. It also can't filter, which "Todas", goal progress and groups will need. `NSUserDefaults` is loaded into memory at launch, so large values also slow startup.

For the user, nothing visible changes: same screens, same offline behavior, launch no slower. After updating the app, the cached data and the pending changes are still there.

## Acceptance criteria

1. **One SQLite database per install** (`kairo.db`) opened with drift. Every table carries `user_id`, so two accounts on one phone never see each other's data.
2. **Tasks table:** one row per task with indexed columns for what we filter on (`id`, `user_id`, `status`, `due_date`, `updated_at`), plus the full row as JSON so the model doesn't need a column for every field.
3. **Outbox table:**
   - One row per pending operation with a numeric order, `task_id`, `kind`, `at`, `changes` (JSON) and `shares` (JSON).
   - Order is preserved, and appending or removing one op doesn't rewrite the rest.
4. **Cache table** that replaces `JsonCache` storage: `(user_id, key)` → JSON value plus `updated_at`. `readThrough` keeps its signature and behavior.
5. **Interfaces don't change:**
   - `TaskLocalStore` gets a drift implementation (`DriftTaskLocalStore`) and `JsonCache` keeps its API.
   - Repositories, blocs and their tests are untouched.
   - DI points to the new implementations.
6. **One-time import on upgrade:**
   - The first launch on the new version copies every `tasks_cache_v1_*`, `tasks_outbox_v1_*` and `json_cache_v1.*` key into the tables in one transaction, then removes those keys.
   - If the import fails, the keys stay and the next launch retries; nothing is lost, the outbox above all.
   - A `local_db_imported_v1` flag stops it from running again.
7. **Migrations:** the schema has a version (start at 1), with a drift migration test that opens v1 and checks the tables. Goals and groups later add tables through migrations.
8. **Launch doesn't block:** the database opens in the background isolate that `drift_flutter` uses, and the import runs before the first read of the tasks repository with no visible wait. Target: under 150 ms for 500 tasks on a mid-range phone, logged with `LoggerService`.
9. **Deleting the account** clears that user's rows in every table; sign-out still leaves them (the owner's decision, 2026-12-29).
10. **Stays in `SharedPreferences`** because it is small settings, not data: theme, locale, preferences, onboarding, in-app notifications (`in_app_notifications`). Avatars stay in `cached_network_image`.

## Tech stack

- `drift` + `drift_flutter` (opens the database in the background isolate and bundles SQLite on both platforms), and `drift_dev` in dev_dependencies (code generation, which `build_runner` already runs).
- `sqflite` is already in `pubspec.lock` as a transitive dependency of `cached_network_image`. It is not used directly.

## Commands

```bash
flutter pub add drift drift_flutter
flutter pub add --dev drift_dev
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

```
lib/core/database/
  app_database.dart          → drift database, tables, schema version, migrations
  app_database.g.dart        → generated (committed, like injection.config.dart)
  prefs_import.dart          → one-time import from SharedPreferences
  database_module.dart       → @module providing AppDatabase as a lazy singleton
lib/core/cache/json_cache.dart                         → storage moves to the cache table
lib/features/tasks/data/datasources/task_local_store.dart → adds DriftTaskLocalStore
test/core/database/          → migration, import and store tests (in-memory database)
```

## Code style

Keep the existing interface and swap the implementation:

```dart
@LazySingleton(as: TaskLocalStore)
class DriftTaskLocalStore implements TaskLocalStore {
  DriftTaskLocalStore(this._db);

  final AppDatabase _db;

  @override
  Future<List<Map<String, dynamic>>?> readRows(String userId) async {
    final rows = await (_db.select(_db.cachedTasks)
          ..where((t) => t.userId.equals(userId)))
        .get();
    return rows.isEmpty ? null : [for (final r in rows) r.data];
  }
}
```

## Testing strategy

- **Stores:** `DriftTaskLocalStore` and `JsonCache` against `AppDatabase(NativeDatabase.memory())`. Cover reading and writing rows, outbox order, clearing per user, and two users kept apart.
- **Import:**
  - Seed `SharedPreferences.setMockInitialValues` with the v1 keys and run the import.
  - Check the tables are filled and the keys removed.
  - Check it doesn't run twice.
  - On a failure mid-import, check the keys stay.
- **Migrations:** drift's `SchemaVerifier` with an exported v1 schema (`drift_schemas/`).
- **Behavior:** the existing repository, bloc and widget tests stay green unchanged.

## Boundaries

- **Always:**
  - Keep `TaskLocalStore` and `JsonCache` as they are for callers.
  - Run the import in one transaction.
  - Never drop the outbox.
- **Ask first:**
  - Encrypting the database (SQLCipher).
  - Moving more data than criterion 10 lists.
  - Changing the outbox merge rules.
- **Never:**
  - Touch Supabase or migrations on the server; this module is on the device only.
  - Remove the `SharedPreferences` keys before the import has committed.

## Success criteria

Analyze is clean and tests are green, including the migration and import tests. A device that had V 02.03.00 updates and keeps its cached tasks and pending changes offline. Version `V 02.04.00` in `CHANGELOG.md`.

## Deviations (implementation)

- **Versions pinned:** `drift` and `drift_dev` stay below 2.32 (2.31.0, `drift_flutter` 0.2.8). Newer `drift_dev` needs analyzer 10+, and `injectable_generator` is on analyzer 9. Lift the pin when injectable moves.
- **File name** is `kairo.sqlite` (drift_flutter's default extension), not `kairo.db`.
- **Migration test:** a v1 test checks the schema version and that the tables exist. `SchemaVerifier` with exported schemas comes with the first v2 migration (goals), when there is something to verify against.
- **"Fetched but empty"** is a marker row in `cache_entries` (`_tasks_fetched`), so an empty task list still reads back as empty rather than "never fetched".
- **Import in `main`:** it is awaited after DI and before the router, and any error is caught so launch never blocks.

## Open questions

1. **Encryption:** the data isn't encrypted today and won't be after this module. Is that fine, or should we add SQLCipher (larger app, a key in Keychain/Keystore)? The spec assumes no encryption.
2. **In-app notifications** stay in `SharedPreferences` (capped list). Should they move too? The spec says no.
