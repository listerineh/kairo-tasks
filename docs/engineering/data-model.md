# Data model

| | |
| --- | --- |
| **Purpose** | Every table, bucket and access rule on the server, and the tables on the device |
| **Audience** | Engineers changing data, security reviewers |
| **Last reviewed** | 2026-12-30, V 02.10.03 |

The source of truth is `supabase/migrations/` (server) and `lib/core/database/app_database.dart` (device). This page describes them; when the two disagree, the code wins and this page is wrong.

## Overview

```mermaid
erDiagram
  profiles ||--o{ tasks : owns
  profiles ||--o{ goals : owns
  profiles ||--o{ friendships : "requests / receives"
  tasks ||--o{ shared_tasks : "shared with"
  profiles ||--o{ shared_tasks : "is shared"
  goals |o--o{ tasks : groups
  tasks ||--o| task_photos : "completed with"
  tasks ||--o{ nudges : about
  profiles ||--o{ nudges : "sends / gets"
```

`profiles.id` is `auth.users.id`. Deleting an account runs `public.delete_account` (through the `delete-account` Edge Function), and the foreign keys cascade to everything the user owns.

## Tables

### `profiles`

One row per account, created by the `handle_new_user` trigger on sign-up.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK, references `auth.users` |
| `username` | text | Unique, not null (unique-username trigger) |
| `display_name` | text | Not null |
| `email` | text | Always null; the email lives in `auth.users` |
| `avatar_url` | text | Public URL in the `avatars` bucket |
| `color` | text | Default `#4A6741` |
| `calendar_visibility` | text | `public` or `private` (default) |
| `language` | text | Default `es` |
| `fcm_token` | text | Write-only: a trigger moves it to `private.push_tokens` and stores null |
| `created_at`, `updated_at` | timestamptz | |

Every signed-in person can read this table, so it must never hold anything private. The `profiles_hide_private_data` trigger enforces it for the two columns above, which stay because installed apps write and stream them.

### `push_tokens`

In the `private` schema, which the API does not expose (`V 02.10.03`). One row per account: `user_id` (PK, references `auth.users`, `on delete cascade`), `token` (the latest device) and `updated_at`. Only the `push` function reads it, through `push_token`.

### `tasks`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK. Created on the device (UUID v4) so offline creates keep their id |
| `owner_id` | uuid | References `profiles`, not null |
| `title` | text | Not null |
| `description` | text | |
| `priority` | text | `urgent`, `high`, `medium` (default), `low` |
| `status` | text | `pending` (default), `in_progress`, `completed` |
| `start_date`, `due_date` | timestamptz | Both null means "Algún día" (someday) |
| `completed_at` | timestamptz | Set and cleared by a trigger when `status` changes; streaks count this day |
| `goal_id` | uuid | References `goals`, `on delete set null` |
| `created_at`, `updated_at` | timestamptz | `updated_at` drives last-write-wins |

Trigger `tasks_check_goal_owner` rejects a goal that belongs to someone else with `KG001`.

### `shared_tasks`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK |
| `task_id` | uuid | References `tasks`, `on delete cascade` |
| `shared_with_id`, `shared_by_id` | uuid | References `profiles` |
| `created_at` | timestamptz | |

Unique on `(task_id, shared_with_id)`.

### `friendships`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK |
| `requester_id`, `addressee_id` | uuid | References `profiles`; unique pair |
| `status` | text | `pending` (default), `accepted`, `rejected` |
| `requester_color`, `addressee_color` | text | Each side's color for the other, default `#6B8FA3` |
| `created_at` | timestamptz | |

### `nudges`

A gentle push about a shared task.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK |
| `sender_id`, `recipient_id` | uuid | References `profiles` |
| `task_id` | uuid | References `tasks` |
| `created_at` | timestamptz | |

- Only accepted friends can nudge each other, and only about a task both can see.
- Each sender, recipient and task allows one nudge every 30 minutes; a repeat raises `KN001`.
- Inserting a nudge sends a push.

### `goals`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK, created on the device |
| `owner_id` | uuid | References `profiles`, `on delete cascade` |
| `title` | text | 1–80 characters |
| `description` | text | |
| `due_date` | date | |
| `tone` | text | `sage` (default), `blue`, `clay`, `iris`, `sand` |
| `completed_at`, `archived_at` | timestamptz | |
| `created_at`, `updated_at` | timestamptz | |

Progress is not stored. The device computes it from the tasks with that `goal_id`.

### `task_photos`

The photo a task was completed with (`V 02.08.00`).

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK, created on the device |
| `task_id` | uuid | References `tasks`, `on delete cascade`, **unique** (one photo per task) |
| `owner_id` | uuid | References `profiles`, `on delete cascade` |
| `path`, `thumb_path` | text | Object paths in the `task-photos` bucket |
| `width`, `height` | int | Pixels of the full photo |
| `taken_at` | timestamptz | Indexed with `owner_id` for recaps |
| `created_at`, `updated_at` | timestamptz | |

The `task_photos_check_owner` trigger rejects a photo for a task that exists and belongs to someone else, with `KP001`. A photo for a task that has not reached the server yet fails on the foreign key (`23503`), and the app retries it.

### `streak_days`

One row per day a user earned their streak (`V 02.10.00`). Written the first time a task is completed that day and never removed, so deleting or unchecking a task does not shorten the streak.

| Column | Type | Notes |
| --- | --- | --- |
| `user_id` | uuid | References `auth.users`, `on delete cascade`. PK with `day` |
| `day` | date | The phone's local date |
| `earned_at` | timestamptz | The first completion that day |

Users can select and insert only their own rows, and only up to tomorrow in UTC (a phone ahead of UTC). There is no update or delete grant.

### `logs`

Client logs, written only by the `logs` Edge Function with the service role, plus server lines (`device_os = 'server'`) from the jobs and the push queue. No client can read or write them directly. Kept 90 days (`kairo-logs-retention`).

| Column | Type |
| --- | --- |
| `id` | uuid |
| `trace_id`, `level`, `message` | text |
| `data` | jsonb |
| `device_os`, `device_model`, `device_version`, `app_version` | text |
| `user_id` | uuid, `on delete set null` |
| `created_at` | timestamptz |

## Storage buckets

| Bucket | Public | Limits | Path | Read | Write |
| --- | --- | --- | --- | --- | --- |
| `avatars` | Yes | Images | `<user id>/avatar_<time>.<ext>` | Anyone with the URL | Owner's folder |
| `task-photos` | **No** | JPEG, 1 MB | `<owner id>/<task id>/<photo id>[_thumb].jpg` | Signed URL (1 h) for whoever can see the task | Owner's folder |

Photos are resized on the device and re-encoded without EXIF before upload (see [privacy](../security/privacy.md)).

## Access matrix

"Shared friend" means a user the task is shared with, through `shared_tasks`. RLS is on for every table.

| Table / bucket | Owner | Shared friend | Accepted friend | Anyone signed in |
| --- | --- | --- | --- | --- |
| `profiles` | Read, update | Read | Read | Read |
| `tasks` | All | Read, update | Through `get_public_friend_tasks` only | — |
| `shared_tasks` | Read, share, unshare | Read | — | — |
| `friendships` | Read, request, answer, recolor, remove | — | — | — |
| `nudges` | Send, read own | Send, read own | — | — |
| `goals` | All | — | — | — |
| `task_photos` | All | **Read** | — | — |
| `task-photos` files | All | **Read** | — | — |
| `streak_days` | Read, insert | — | — | — |
| `private.push_tokens` | Write, through `profiles` | — | — | — |
| `logs` | — | — | — | — |

**Friends' calendars:** `get_public_friend_tasks()` is `SECURITY DEFINER`. It returns accepted friends' tasks with each owner's `calendar_visibility`. Title and description come back only when the calendar is public or the task is shared with the caller; otherwise they are null, and the app draws "Ocupado" (busy) blocks.

**"En foco" channels:** on `realtime.messages`, presence on the private topic `focus:<user id>` can be tracked only by that user and listened to by that user and their accepted friends. Every other private topic is closed.

## Server functions and triggers

| Function | Kind | Role |
| --- | --- | --- |
| `handle_new_user` | Trigger on `auth.users` | Creates the profile |
| `private.can_see_task(task, user)` | SQL, definer | Owner or shared with; used by the nudge and photo policies |
| `private.can_see_task_photo_file(name)` | SQL, definer | Storage read rule for `task-photos` |
| `private.tasks_check_goal_owner` | Trigger | `KG001` |
| `private.task_photos_check_owner` | Trigger | `KP001` |
| `public.nudges_rate_limit` | Trigger | `KN001` |
| `fcm_*` | Triggers | Push for friend requests, shares, unshares, completions and nudges; `fcm_send` enqueues into `push` |
| `public.push_read`, `push_delete`, `push_archive` | Definer, service role only | The `push` function's access to the queue |
| `private.profiles_hide_private_data` | Trigger on `profiles` | Moves the push token out and blanks the email before the row is written |
| `public.push_token`, `push_clear_token` | Definer, service role only | The `push` function's access to the tokens |
| `public.orphan_task_photo_files(limit)` | Definer, service role only | `task-photos` files with no row, older than a day |
| `private.are_friends(a, b)`, `private.focus_topic_owner(topic)` | SQL | The `focus:` channel policies |
| `private.run_logs_retention`, `private.drain_push`, `private.invoke_internal` | Definer | Cron job bodies; `invoke_internal` calls an Edge Function with the Vault key |
| `public.delete_account(target)` | Definer | Removes the user and, by cascade, their data |

The `private` schema is not exposed by the API, so its functions cannot be called over REST.

### Error codes

| Code | Raised by | The app |
| --- | --- | --- |
| `KG001` | A task joins someone else's goal | Drops the goal from the task |
| `KN001` | A nudge repeated within 30 minutes | Shows "Ya le diste un empujoncito hace poco" (`NudgeTooSoonFailure`) |
| `KP001` | A photo for someone else's task | Drops the upload and logs `photos.sync.dropped` |
| `23503` | Foreign key, row not there yet | Retries (goal before task, task before photo) |
| `23505` | Unique violation on create | Sends the create again as an update |

## Queue and jobs

`pgmq` queue `push`: one message per push (`user_id`, `title`, `body`, `data`), read with a 60-second visibility timeout, archived after 5 reads. Jobs: see [Supabase › Scheduled jobs](../operations/supabase.md#scheduled-jobs).

## Realtime

Published tables: `tasks`, `shared_tasks`, `friendships`, `profiles`, `goals`, `task_photos`. Each repository refetches when its table changes; see [architecture](architecture.md#realtime). Presence runs on private `focus:<user id>` channels (`RealtimeFocusPresence`).

## On the device (drift, schema v4)

`kairo.sqlite`. Every table is keyed by `user_id`, so a second account on the same phone never reads the first one's rows. `AppDatabase.clearUser` wipes one account.

| Table | Since | Holds |
| --- | --- | --- |
| `cached_tasks` | v1 | Last server rows of tasks, as JSON |
| `outbox_ops` | v1 | Task changes waiting for the server |
| `cache_entries` | v1 | `JsonCache` documents (profile, friends, flags) |
| `cached_goals` | v2 | Goals |
| `goal_outbox_ops` | v2 | Goal changes waiting |
| `cached_task_photos` | v3 | Photo rows, plus this device's file paths |
| `photo_outbox_ops` | v3 | Photo uploads and removals waiting |
| `streak_days` | v4 | Earned streak days; `synced` marks the ones the server has |

Photo files live in the app's documents folder under `photos/`. Migrations are tested with drift's `SchemaVerifier` against the exported schemas in `drift_schemas/` (see [testing](testing.md#database-migrations)). The rules for the outboxes are in [offline sync](offline-sync.md).
