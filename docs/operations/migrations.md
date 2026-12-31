# Database migrations

| | |
| --- | --- |
| **Purpose** | How a schema change is written, tested, approved, applied and rolled back |
| **Audience** | Engineers changing the database, the owner applying changes |
| **Last reviewed** | 2026-12-31, V 02.13.00 |

The production project is the live database for every user. Changes to it go through this process, with no exceptions.

## Writing

- One file per change in `supabase/migrations/`, named `YYYYMMDDNNNNNN_short_name.sql`. A migration is never edited after it is applied anywhere shared; a fix is a new migration.
- Each file starts with a comment: what changes and why, linking the spec.
- Every new table enables RLS in the same file and has a policy for each operation it allows.
- Functions that bypass RLS:
  - are `security definer`;
  - set `search_path`;
  - live in `private`;
  - have `execute` revoked from `public` and `anon`.
- Custom errors use a `K` code (`KG001`, `KN001`, `KP001`). The [data model](../engineering/data-model.md#error-codes) records what the app does with each.
- Prefer additive changes: new nullable columns, new tables. Renames and drops follow an expand-and-contract sequence across two releases, so the version already in the stores keeps working.

## Testing

1. Apply it to a local stack or a Supabase branch, never to production first:

   ```bash
   supabase start
   supabase db reset
   ```

2. Add or update the pgTAP tests in `supabase/tests/database/` for every policy, trigger or job the migration adds, as each role in the [access matrix](../engineering/data-model.md#access-matrix): owner, shared friend, another user. Run them with `supabase test db`; CI runs them too, on every migration from zero.
3. Run the app against it and go through the checks in the feature's spec.
4. If the device schema changes too:
   - add a drift migration;
   - export it with `dart run drift_dev schema dump`;
   - cover it with a `SchemaVerifier` test ([testing](../engineering/testing.md#database-migrations)).

## Approval and applying

- Applying to production needs the owner's explicit approval for that migration.
- Run the security and performance advisors **before** applying, and keep their findings to compare.
- Apply in order with `supabase db push`, then deploy any Edge Function that depends on it.
- The migration ships **before** the app version that uses it. Older app versions must keep working against the new schema.
- After applying, run the advisors again: nothing new may appear. Check the API logs for new errors.

## Rolling back

There is no automatic down migration. The spec for each schema change names its rollback, usually a new migration that drops what was added. Data written in the meantime is weighed before that migration runs. For destructive mistakes, Supabase's daily backups (and point-in-time recovery on paid plans) are the last resort.

## Pending in production

`20261231000003_friend_requests_consent.sql` closes a hole that is open in production: whoever sent a friend request could accept it themselves. It works with every app version and does not depend on the two below, so it can go first. Rollback: in its header.

Apply these **before** releasing `V 02.13.00`: that app sends `completed_day` and `published`, and an old database rejects those writes, which the outbox then drops.

| Migration | What it does |
| --- | --- |
| `20261231000001_activity_log.sql` | The activity tables, their triggers and the backfill |
| `20261231000002_activity_reading.sql` | The reading functions, not granted to anyone |

Rollback: a new migration that drops both tables, their triggers and the new functions, and restores `tasks_set_completed_at` from `20261021000002` and `notify_streak_day` from `20261230000005`. The new columns can stay: older apps ignore them.

Next, with the owner's OK: remove the old `fcm` function once the push queue has run in production for a week (after 2027-01-06).

The last ones applied to production:

| Migration | Applied |
| --- | --- |
| `20261229000001_goals.sql` | 2026-12-29 |
| `20261229000002_task_photos.sql` | 2026-12-29, with `delete-account` v3 deployed |
| `20261229000003_harden_platform.sql` | 2026-12-30 |
| `20261229000004_scheduled_jobs.sql` | 2026-12-30 |
| `20261229000005_push_queue.sql` | 2026-12-30, with `push` and `storage-cleanup` v1 deployed first |
| `20261229000006_focus_presence.sql` | 2026-12-30 |
| `20261230000001_streak_days.sql` | 2026-12-30 |
| `20261230000002_profile_private_data.sql` | 2026-12-30, with the new `push` deployed first |
| `20261230000003_fix_task_sharing.sql` | 2026-12-31 |
| `20261230000004_notifications.sql` | 2026-12-31, with `push` v3 deployed first |
| `20261230000005_notification_triggers.sql` | 2026-12-31 |
