# Supabase

| | |
| --- | --- |
| **Purpose** | Standing up the backend on a new Supabase project |
| **Audience** | Operators |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

How to stand up Kairo's backend on a fresh Supabase project. Everything the database needs is in `supabase/migrations/`; this guide covers the parts that live outside the repo (secrets, auth providers, function deploys) and the app config that points at the project.

You need the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) logged in (`supabase login`). Never commit any of the keys below.

---

Schema changes after setup follow [migrations](migrations.md).

## 1. Create the project

1. In the Supabase dashboard, create a project (any region; Free tier is enough).
2. Note from **Project Settings → API**:
   - Project **ref** (the `<ref>` in `https://<ref>.supabase.co`)
   - **Project URL**
   - **anon** public key
   - Keep the **service_role** key private (the Edge Functions receive it automatically; you should not need to copy it).

## 2. Apply the schema

```bash
supabase link --project-ref <ref>
supabase db push
```

`db push` applies every migration in `supabase/migrations/`, in order. It creates:

| Area | What |
| --- | --- |
| Tables | `profiles`, `tasks`, `shared_tasks`, `friendships`, `nudges`, `goals`, `task_photos`, `streak_days`, `activities`, `activity_days`, `activity_reactions`, `blocks`, `notifications`, `notification_preferences`, `logs` (with RLS) |
| Functions | `handle_new_user` (profile on sign-up), `update_updated_at`, `tasks_set_completed_at`, `get_public_friend_tasks` (friend calendars), `private.notify` and its triggers (they write the inbox and enqueue into `push`), the activity log's triggers, `get_feed` / `get_profile_activity` / `get_profile_photos`, the reaction functions, the group functions, and the block and report functions |
| Storage | Public `avatars` bucket (2 MB, JPEG/PNG/WebP) and its policies |
| Realtime | `tasks`, `shared_tasks`, `friendships`, `profiles`, `goals`, `task_photos`, `notifications` in `supabase_realtime`; policies on `realtime.messages` for the private `focus:<user id>` channels |
| Extensions | `pg_net`, `supabase_vault`, `pg_cron`, `pgmq` |
| Queue | `push` (pgmq), drained by the `push` function |
| Cron jobs | See [Scheduled jobs](#scheduled-jobs) |

> If the migrations were applied outside the CLI (for example from the Supabase MCP or the SQL editor), their recorded versions do not match the file names, and `supabase db push` would try to apply everything again. Mark them as applied first: `supabase migration repair --status applied <version>` for each file in `supabase/migrations/`.

After applying, **Advisors → Security** should only list:

- `logs`: RLS with no policies, on purpose; only the Edge Functions and the jobs write it.
- `private.push_devices`: RLS with no policies, on purpose; the app registers through functions and only the `push` function reads it.
- `groups`, `group_members`, `private.group_links` and `private.group_invites`: RLS with no policies, on purpose; the app reads and changes them only through functions.
- `private.moderators`, `private.reports` and `private.removed_content`: RLS with no policies, on purpose; the app only sends reports, through a function.
- `get_public_friend_tasks`: definer and callable by signed-in users, because the calendar needs it. It sends task titles only for public calendars or tasks shared with the caller.
- `pg_net` in `public`: accepted. Moving it means dropping and recreating the extension, which breaks the push triggers.
- Leaked-password protection, if the plan does not offer it.

## 3. Vault secrets (push and jobs)

The cron jobs read two secrets from the vault to call the `push` and `storage-cleanup` functions. Run this once in **SQL Editor**, with a long random value for the key (for example `openssl rand -hex 32`):

```sql
select vault.create_secret('https://<ref>.supabase.co', 'project_url');
select vault.create_secret('<random-internal-key>', 'fcm_internal_key');
```

Without them, task and friend changes still save; pushes wait in the `push` queue and the jobs skip the call.

To change one later: `select vault.update_secret((select id from vault.secrets where name = 'project_url'), 'https://<new-ref>.supabase.co');`

## 4. Edge Functions

| Function | Called by | JWT verification | Role |
| --- | --- | --- | --- |
| `push` | The `kairo-push-drain` job through `pg_net` | Off; checks `x-fcm-internal-key` | Drains the `push` queue: sends each notification to every device of the person, in its language, through Firebase Cloud Messaging, retries failures, clears stale tokens |
| `storage-cleanup` | The `kairo-orphan-photos` job through `pg_net` | Off; checks `x-fcm-internal-key` | Removes `task-photos` files with no row, through the Storage API |
| `fcm` | Nothing since V 02.09.00 | Off; checks `x-fcm-internal-key` | The old direct sender. Kept for a week after the queue reaches production, then removed |
| `logs` | The app (`LoggerService`) | On, plus `x-logs-key` | Writes client logs to `public.logs` with the service role |
| `delete-account` | The app, from Yo → Ajustes → Delete account | On; the user comes only from the token | Removes avatars and task photos from Storage, then calls `public.delete_account` |

```bash
supabase functions deploy push
supabase functions deploy storage-cleanup
supabase functions deploy logs
supabase functions deploy delete-account
```

`push` and `storage-cleanup` are deployed with JWT verification off (see `supabase/config.toml`): the database calls them without a user token and each function checks the `x-fcm-internal-key` header instead. `logs` keeps JWT verification on; the app calls it with its anon session and the `x-logs-key` header.

Set the function secrets (`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are injected by Supabase):

```bash
supabase secrets set \
  FCM_INTERNAL_KEY=<same value as the vault fcm_internal_key> \
  LOGS_API_KEY=<random UUID, same as the app's LOGS_API_KEY> \
  FCM_SERVICE_ACCOUNT="$(cat path/to/firebase-service-account.json)"
```

The Firebase service account comes from **Firebase console → Project settings → Service accounts → Generate new private key**.

### Scheduled jobs

Created by the migrations with `pg_cron`, by name, so applying again replaces them. Each run shows in `cron.job_run_details`; failures write a `logs` row at level `error`.

| Job | When (UTC) | What |
| --- | --- | --- |
| `kairo-logs-retention` | Daily, 03:00 | Deletes `logs` older than 90 days |
| `kairo-notifications-retention` | Daily, 03:15 | Deletes `notifications` older than 90 days |
| `kairo-reports-retention` | Daily, 03:25 | Deletes reports closed more than 90 days ago, and removals of what no longer exists |
| `kairo-feed-pings-retention` | Daily, 03:35 | Deletes the pairs that limit the "Hay novedades" messages, older than an hour |
| `kairo-orphan-photos` | Sunday, 04:00 | Calls `storage-cleanup`: up to 1,000 `task-photos` files with no row, older than 24 hours |
| `kairo-push-drain` | Every 10 seconds | Calls `push` only when the queue has a message ready |

A push reaches the phone within about 15 seconds of the change. A failed send is retried after 60 seconds; after 5 reads the message is archived in `pgmq.a_push` and logged.

## 5. Authentication

In **Authentication → Providers**:

- **Email**: on (the default).
- **Google**: on. The app signs in natively with an ID token, so add both OAuth client IDs (web and iOS, from Google Cloud Console) to **Authorized Client IDs**, and set the web client ID and secret.
- **Apple**: on, with Client IDs `com.kairotasks.kairotasks` (the app signs in natively, so no secret key is needed on iOS). See [release.md](release.md).

In **Authentication → URL Configuration**, add the app's redirect URL:

```
com.kairotasks.kairotasks://login-callback
```

## 6. Point the app at the new project

1. In `.env` (copy of `.env.example`), set `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `LOGS_API_KEY`. The Google client IDs only change if you created new ones.
2. For CI releases, regenerate the `ENV_FILE_BASE64` repository secret: `base64 -i .env | pbcopy`.

## 7. Check it works

1. `flutter run --dart-define-from-file=.env`, sign up, and confirm a row appears in `profiles`.
2. Create a task: it appears in the task list without a refresh (realtime).
3. Upload an avatar from the profile screen, and complete a task with a photo: an object appears under `task-photos/<user id>/`.
4. From a second account, send a friend request and share a task: the first device gets a push within about 15 seconds. If not, check `select * from pgmq.q_push;`, **Edge Functions → push → Logs**, and that both vault secrets exist (`select name from vault.secrets;`).
5. Start a focus round on one account: the other account sees "Leo está en foco" in the Muro and on the friend in Amigos.
6. The `flutter run` console stops printing `LoggerService flush failed`.

## 8. Review reports

People can report a profile, a photo, an activity or the name of a group. Answer within **24 hours**: both stores expect it.

**Who hears about it.** Once per account that reviews, in **SQL Editor**:

```sql
insert into private.moderators
select id from public.profiles where username = '<username>';
```

Each new report sends them a Kairo notification that says only that there is news. The review happens here:

1. See what waits, oldest first: `select * from private.open_reports;`. `seen_text` is what the reporter saw, even if it was renamed since; `reports_about_them` counts every report about that person.
2. If `photo_still_there` is true, open `photo_path` in **Storage → task-photos**.
3. Close it:

| Decision | Run | Result |
| --- | --- | --- |
| It breaks the rules | `select private.resolve_report('<id>', 'removed');` | The activity and its photo leave everyone's view but their owner's, for good. Every open report about it closes. For a profile it only records the decision. A group is renamed "Grupo", also in the notifications about it |
| It is fine | `select private.resolve_report('<id>', 'dismissed');` | That report closes. Whoever sent it still does not see it |

**Closing an account** for repeated abuse, by hand and with no undo for the second one:

- **Authentication → Users → Ban user** stops them from signing in; an open session lasts until its token expires, up to an hour. Their data stays.
- `select public.delete_account('<user id>');` removes the account and its data. Task photos leave Storage with the weekly job; delete their folder in `avatars` by hand.
