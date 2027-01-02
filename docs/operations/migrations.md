# Database migrations

| | |
| --- | --- |
| **Purpose** | How a schema change is written, tested, approved, applied and rolled back |
| **Audience** | Engineers changing the database, the owner applying changes |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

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

`20270102000001_groups.sql`, with the `push` function deployed after it. `V 02.18.00` needs both **before** its release: its inbox reads `notifications.group_id`, so without the column Novedades would fail.

Rollback of `20270102000001`: a new migration that drops the 13 group functions and their `private` ones, `private.group_links`, `private.group_invites`, `group_members`, `groups` and `notifications.group_id`; restores `private.notify`, `private.block` and the two report functions from the files its header names; and removes the three types from `private.notification_types`. The groups are lost; nothing else is.

Rollback of `20270101000002`: a new migration that drops `get_profile_photos`, restores `private.get_profile_activity` as `20261231000006` left it, and `private.activity_items` as `20261231000007` left it. No data is lost.

Rollback of `20270101000001`: a new migration that restores `get_feed` and `private.block` as `20261231000007` and `20261231000004` left them, drops `set_reaction`, `remove_reaction`, `get_reactions` and the two triggers, and turns off `push` for `reaction` in `private.notification_types`. The table stays, so no reaction is lost.

Still to do: add the account that reviews to `private.moderators` ([how](supabase.md#8-review-reports)). Until then a report is stored but nobody is told.

Rollback of `20261231000007`: a new migration that drops the trigger, `private.tell_friends`, `private.feed_pings`, its cron job and the "feed" policy, and restores `private.get_feed` and `private.activity_items` as `20261231000005` and earlier left them.

Rollback of the three before it: a new migration that revokes `get_feed` and `get_profile_activity` and restores the `task-photos` read policy; the tables can stay. What a block removed does not come back.

Rollback of the first two: a new migration that drops both tables, their triggers and the new functions, and restores `tasks_set_completed_at` from `20261021000002` and `notify_streak_day` from `20261230000005`. The new columns can stay: older apps ignore them.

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
| `20261231000003_friend_requests_consent.sql` | 2026-12-31, before the two below, which do not depend on it |
| `20261231000001_activity_log.sql` | 2026-12-31; the history stays unpublished |
| `20261231000002_activity_reading.sql` | 2026-12-31 |
| `20261231000004_blocks.sql` | 2026-12-31 |
| `20261231000005_reports.sql` | 2027-01-01 |
| `20261231000006_open_activity.sql` | 2027-01-01 |
| `20261231000007_feed.sql` | 2027-01-01 |
| `20270101000001_reactions.sql` | 2027-01-01, with `push` v4 deployed first |
| `20270101000002_profile.sql` | 2027-01-01 |
