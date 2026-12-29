# Database migrations

| | |
| --- | --- |
| **Purpose** | How a schema change is written, tested, approved, applied and rolled back |
| **Audience** | Engineers changing the database, the owner applying changes |
| **Last reviewed** | 2026-12-29, V 02.08.03 |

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

2. Exercise the RLS as each role in the [access matrix](../engineering/data-model.md#access-matrix): owner, shared friend, another user.
3. Run the app against it and go through the checks in the feature's spec.
4. If the device schema changes too:
   - add a drift migration;
   - export it with `dart run drift_dev schema dump`;
   - cover it with a `SchemaVerifier` test ([testing](../engineering/testing.md#database-migrations)).

## Approval and applying

- Applying to production needs the owner's explicit approval for that migration.
- Apply in order with `supabase db push`, then deploy any Edge Function that depends on it.
- The migration ships **before** the app version that uses it. Older app versions must keep working against the new schema.
- After applying, check the project's security and performance advisors and the API logs for new errors.

## Rolling back

There is no automatic down migration. The spec for each schema change names its rollback, usually a new migration that drops what was added. Data written in the meantime is weighed before that migration runs. For destructive mistakes, Supabase's daily backups (and point-in-time recovery on paid plans) are the last resort.

## Pending in production

None. The last ones applied to production:

| Migration | Applied |
| --- | --- |
| `20261229000001_goals.sql` | 2026-12-29 |
| `20261229000002_task_photos.sql` | 2026-12-29, with `delete-account` v3 deployed |

After applying, the advisors raised nothing new. Findings that were already there (auth calls re-evaluated per row in older policies, `public.rls_auto_enable` callable by `anon`, `pg_net` in `public`, a duplicate username index, leaked-password protection off) are left for `supabase-platform`.
