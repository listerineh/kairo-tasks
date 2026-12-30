# Spec: Supabase platform (`supabase-platform`)

> Status: approved 2026-12-29, with the recommended answers to the open questions. Built 2026-12-29 (`V 02.09.00`); applied to production 2026-12-30.
> Target: `V 02.09.00`.

## Objective

Give the backend the shared pieces that later modules build on, and leave production in a clean state. Today:

- pushes are sent straight from triggers with no retry, and a stale token is never cleared;
- nothing runs on a schedule, so logs grow forever and orphaned photo files are never removed;
- the advisors report findings in production that were already there;
- RLS is checked only by hand.

When this module is done:

- **pushes are queued and retried**;
- **cleanup runs by itself**;
- **friends see who is focusing right now** in Juntos;
- **RLS has automated tests in CI**;
- **the advisors are clean** apart from what we decide to accept.

Everything runs on the free plan. Server work needs no device. Live features hide when offline.

### Scope compared with the capability map

The map lists more for this module. This spec builds only the pieces that have a consumer now. The rest moves to the module that first uses it, so nothing is built without a user:

| From the map | Here or moved | Why |
| --- | --- | --- |
| `pg_cron` jobs | **Here**: logs retention, orphaned photo files | They have consumers today |
| Streak close at midnight, "racha en riesgo" push at 20:00 | **Moved to `streak`** | The app already schedules both streak reminders as local notifications, which also work offline. A server push needs each user's time zone, which `profiles` does not store; `streak` decides whether it is worth it |
| `pgmq` push queue with retries | **Here** | Every push today is one `net.http_post` with no retry |
| Realtime Presence ("focusing now") | **Here** | Consumers: Juntos and focus |
| Realtime Broadcast (focus together, live nudges) | **Moved to a later `focus-together` module** | Focusing together is a product feature with its own design. Nudges already arrive by push and Postgres changes |
| Invite-token Edge Function | **Moved to `groups`** | Groups are its only consumer; the token shape depends on the group model |
| Full-text search for group tasks | **Moved to `group-tasks`** | Same reason: no group tasks exist yet |
| Anonymous sign-in, linked to an account later | **Open question 1** | A product decision, not infrastructure |
| Running advisors before each migration | **Here** | It becomes a step in the migration process and the current findings are fixed |

## Acceptance criteria

### 1. Hardening (migration `…_harden_platform.sql`)

- [x] The 15 policies flagged with `auth_rls_initplan` (on `friendships`, `nudges`, `profiles`, `shared_tasks`, `tasks`) use `(select auth.uid())`. Same rules, no behavior change.
- [x] `public.rls_auto_enable()`: `execute` is revoked from `anon` and `authenticated`, or the function is dropped if nothing uses it (checked first).
- [x] The duplicate index `idx_profiles_username_unique` is dropped (`profiles_username_key` stays).
- [x] Indexes are added for `nudges.task_id` and `shared_tasks.shared_by_id`.
- [x] `public.get_public_friend_tasks()` is reviewed: kept as `security definer` callable by `authenticated` only if it still filters by friendship and calendar visibility. The reason is written in a comment.
- [x] **Accepted, not changed:** `pg_net` stays in `public`. Moving it means dropping and recreating it, which breaks the push triggers. Supabase documents this. The reason goes in `docs/operations/supabase.md`.
- [ ] **Owner, dashboard:** leaked-password protection, if the plan offers it. Otherwise recorded as accepted.

### 2. Scheduled jobs (`pg_cron`)

- [x] `pg_cron` is enabled. Jobs are created in migrations with stable names, so applying again replaces them instead of duplicating them.
- [x] `kairo-logs-retention`, daily at 03:00 UTC: deletes `logs` older than 90 days.
- [x] `kairo-orphan-photos`, weekly, Sunday 04:00 UTC:
  - calls a new Edge Function, `storage-cleanup`, through `pg_net`, with the internal key from Vault;
  - the function lists `task-photos` files with no `task_photos` row that are older than 24 hours, and removes them through the Storage API, never by deleting from `storage.objects`;
  - it handles at most 1,000 files per run and logs how many it removed.
- [x] Each run is visible in `cron.job_run_details`. A failed run writes a `logs` row at level `error`.

### 3. Push queue (`pgmq`)

- [x] `pgmq` is enabled, with a queue named `push`.
- [x] `fcm_send(...)` keeps its signature, so no trigger changes. It **enqueues** `{user_id, title, body, payload}` instead of calling `net.http_post`.
- [x] A cron job, `kairo-push-drain`, runs every 10 seconds. It calls the `push` Edge Function only when the queue has messages, so an idle project costs no invocations.
- [x] The `push` Edge Function is the current `fcm` function reworked to drain the queue:
  - it reads up to 50 messages with a 60-second visibility timeout and sends each to FCM;
  - **on success** it deletes the message;
  - **on `UNREGISTERED` or `INVALID_ARGUMENT` for the token** it clears `profiles.fcm_token` and deletes the message;
  - **on any other failure** it leaves the message, which comes back after the timeout;
  - after 5 reads it archives the message (`pgmq.archive`) and logs it.
- [ ] Latency: a push reaches the phone within about 15 seconds of the trigger, compared with about 1 second today. See open question 2.
- [ ] The old `fcm` function stays deployed until the queue has been in production for a week, then it is removed.

### 4. Presence: "focusing now" in Juntos

- [x] While a focus round runs, the app tracks presence on a **private** Realtime channel, `focus:<my id>`, with `{state: 'focusing', until: <round end>}`. It untracks when the round ends, pauses or the app goes to the background longer than the round.
- [x] Realtime Authorization, through RLS on `realtime.messages`:
  - only I can track on `focus:<my id>`;
  - only my accepted friends can listen to it.
- [x] Juntos shows a quiet "En foco" mark on each friend focusing now, with the minutes left. It uses the existing tokens: lime on ink, no new color. There is no mark for plain "online"; Kairo shows only focus.
- [x] Privacy: a switch in Yo, "Mostrar cuando estoy en foco", on by default (open question 3). A friend whose calendar is private still shows "En foco", because it reveals no task.
- [x] Offline or with the switch off: nothing is tracked, and the friends list looks exactly as it does today. Presence never blocks or delays the list.
- [x] Code: a `FocusPresence` service in `features/social/data/` behind a domain interface, and a `FriendsFocusCubit` that Juntos reads. The tasks and focus features do not depend on Realtime directly.

### 5. Database tests in CI

- [x] `supabase/tests/` holds pgTAP tests, run with `supabase test db`, for:
  - the RLS of `tasks`, `shared_tasks`, `goals`, `task_photos` and the `task-photos` storage policies, as owner, shared friend and stranger;
  - the `KG001` and `KP001` triggers;
  - `fcm_send` enqueuing;
  - the `focus:` channel policies.
- [x] A second CI job (`database`, on `ubuntu-latest`) starts Supabase with the CLI, applies every migration from zero and runs the pgTAP tests. A migration that does not apply cleanly from zero fails CI.

### 6. Process

- [x] `docs/operations/migrations.md` gains the steps: **run the advisors before and after applying**, and **add or update pgTAP tests** for every policy or trigger.
- [x] `docs/operations/supabase.md` documents the new extensions, the three cron jobs and the `push` and `storage-cleanup` functions, with their secrets.
- [x] `docs/engineering/data-model.md` gains the queue, the cron jobs and the Realtime policies.

## Tech stack

Postgres 17 on Supabase: `pg_cron` 1.6, `pgmq` 1.5, `pg_net` 0.20, Vault. Deno Edge Functions. Realtime Presence with Realtime Authorization. `supabase_flutter` `RealtimeChannel` (private channels). pgTAP through `supabase test db`.

## Commands

```bash
supabase start
supabase db reset          # applies every migration from zero
supabase test db           # pgTAP tests
supabase functions serve push storage-cleanup
flutter analyze && flutter test
```

## Project structure

```text
supabase/migrations/2026…_harden_platform.sql
supabase/migrations/2026…_scheduled_jobs.sql
supabase/migrations/2026…_push_queue.sql
supabase/migrations/2026…_focus_presence.sql
supabase/functions/push/            # replaces fcm after a week
supabase/functions/storage-cleanup/
supabase/tests/*.sql                # pgTAP
lib/features/social/domain/services/focus_presence.dart
lib/features/social/data/services/realtime_focus_presence.dart
lib/features/social/presentation/cubit/friends_focus_cubit.dart
.github/workflows/ci.yml            # + database job
```

## Code style

Migrations follow [migrations](../../operations/migrations.md):

- definer functions live in `private`, set `search_path` and revoke `execute`;
- cron jobs are created by name, for example

  ```sql
  select cron.schedule('kairo-logs-retention', '0 3 * * *',
    $$delete from public.logs where created_at < now() - interval '90 days'$$);
  ```

## Testing strategy

| What | How |
| --- | --- |
| RLS, triggers, queue, channel policies | pgTAP in `supabase/tests/`, the CI `database` job |
| `push` and `storage-cleanup` | Deno tests with a mocked FCM and Storage: success, stale token, retry and archive after 5 reads, orphan detection |
| Presence on the device | Unit tests for `FriendsFocusCubit` with a fake `FocusPresence`, covering track/untrack on round start, pause, end and the switch. Widget test and goldens for the "En foco" mark (light, dark, 200%) |
| Production | After applying: advisors, `cron.job_run_details`, one real push to the owner's phone |

## Boundaries

- **Always:**
  - every migration applies from zero and has pgTAP coverage;
  - run the advisors after applying;
  - send no new personal data to clients beyond "focusing until".
- **Ask first:**
  - applying to production;
  - removing the old `fcm` function;
  - turning on any paid feature.
- **Never:**
  - delete Storage files with SQL;
  - put keys in migrations (they live in Vault);
  - track plain online status.

## Success criteria

1. `supabase db reset && supabase test db` passes locally and in CI.
2. Production advisors show no security warnings except the accepted `pg_net` one.
3. A push sent while FCM fails is retried and arrives once FCM recovers. A stale token is cleared.
4. Logs older than 90 days and orphaned photo files are gone after the jobs run.
5. Two friends on two devices: when one starts a focus round, the other sees "En foco" within a few seconds, and it disappears when the round ends.

## Decisions (were open questions)

1. **Anonymous sign-in:** its own later module (`guest-mode`). It touches login, onboarding, account deletion and the store answers.
2. **Push latency:** about 15 seconds is accepted in exchange for retries.
3. **"En foco" switch:** on by default; it shows only that you are focusing, never what on.
4. **Log retention:** 90 days.

## As built

- **Hardening:** besides the listed fixes, `get_public_friend_tasks()` sent the titles and descriptions of tasks on private calendars, and only the app hid them. It now returns them only for public calendars or tasks shared with the caller.
- **Jobs:** `private.invoke_internal(function)` calls any of our functions with the Vault key; `private.log_server` writes the job lines into `logs`.
- **Queue:** the queue is reached through `public.push_read`, `push_delete` and `push_archive`, callable by the service role only. A push for someone with no token is dropped, not retried.
- **Presence:** the app wiring lives in `lib/app/focus_presence_sync.dart`, so the focus feature does not know about social or Realtime. A friend's mark expires on its own when their `until` passes. The switch is stored on the device (`pref_show_focus`).
- **Tests:** 43 pgTAP tests in three files, 8 Deno tests for the two new functions, and Dart tests for the sync, the cubit and the payloads.
- **Production (2026-12-30):** the four migrations applied, `push` and `storage-cleanup` deployed and answering 200, the three cron jobs active. Advisors after: every performance WARN cleared; security keeps only the accepted ones (pg_net in `public`, `get_public_friend_tasks` for signed-in users, `logs` with no policies, leaked-password protection). Left: the two-device check of success criterion 5 and removing `fcm` after 2027-01-06, with the owner's OK.
