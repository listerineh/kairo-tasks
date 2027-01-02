# Data model

| | |
| --- | --- |
| **Purpose** | Every table, bucket and access rule on the server, and the tables on the device |
| **Audience** | Engineers changing data, security reviewers |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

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
  profiles ||--o{ activities : does
  tasks ||--o| activities : "recorded as"
  goals ||--o| activities : "recorded as"
  profiles ||--o{ activity_reactions : "reacts / receives"
  activities |o--o{ activity_reactions : "reacted to"
  profiles ||--o{ blocks : "blocks / is blocked"
  groups ||--|{ group_members : has
  profiles ||--o{ group_members : "is in"
  groups |o--o{ notifications : about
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
| `activity_visibility` | text | What friends receive of the activity: `details`, `counts` (default) or `none` |
| `language` | text | Default `es` |
| `fcm_token` | text | Write-only, for apps before `V 02.12.00`: a trigger moves it to `private.push_devices` and stores null |
| `created_at`, `updated_at` | timestamptz | |

Every signed-in person can read this table, so it must never hold anything private. The `profiles_hide_private_data` trigger enforces it for the two columns above, which stay because installed apps write and stream them.

### `notifications`

The inbox: one row per person and notification, written only by `private.notify`. In the Realtime publication; kept 90 days.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK |
| `user_id` | uuid | Who it is for |
| `type` | text | References `private.notification_types`, which gives its category |
| `actor_id` | uuid | Who did it; null for the streak and system |
| `task_id` | uuid | The task it is about |
| `group_id` | uuid | The group it is about; goes with it (`V 02.18.00`) |
| `data` | jsonb | `task_title` or `group_name` when it happened, `count` of repeats while unread, `days` of a milestone |
| `group_key` | text | Repeats with the same key, by the same actor, join the unread row |
| `read_at`, `created_at` | timestamptz | A repeat moves `created_at` |

### `notification_preferences`

One row per person; no row means the defaults. `tasks`, `social`, `streak` and `focus` hold a level: `all` (phone and inbox), `in_app` (inbox only) or `none`. Also `quiet_hours` (on), `quiet_start` (22:00), `quiet_end` (08:00) and `hide_content` (off). The time zone is that of the device used last.

### `push_devices`

In the `private` schema, which the API does not expose. One row per installation: person, token, platform, language, time zone, app version and last use; at most 10 per person. The app writes it only through `register_push_device` and `unregister_push_device`; only the `push` function reads it.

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
| `completed_at` | timestamptz | When it was checked, sent by the phone. `tasks_set_completed_at` accepts it up to 30 days back and never in the future; otherwise it is the server's time. Cleared when unchecked |
| `completed_day` | date | The phone's local date of that moment, at most one day from the UTC date; without one, the date in the time zone of the device used last |
| `published` | boolean | Default true. False is "No publicar": friends never learn about it, not even in a count |
| `goal_id` | uuid | References `goals`, `on delete set null` |
| `created_at`, `updated_at` | timestamptz | `updated_at` drives last-write-wins |

Trigger `tasks_check_goal_owner` rejects a goal that belongs to someone else with `KG001`. Trigger `tasks_keep_owner_choices` keeps `owner_id` and `published` as they were when anyone but the owner updates the task.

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

- A request always starts as `pending`, and only the addressee can change `status`. The app can write only `status` and the colors, so who asked whom never changes.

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
| `completed_at`, `archived_at` | timestamptz | `completed_at` has the same limits as a task's |
| `completed_day` | date | As in `tasks` |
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

### `activities`

One row per achievement (`V 02.13.00`), written only by triggers on `tasks`, `goals` and `streak_days`. It copies no text: titles are read from their own tables.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK |
| `actor_id` | uuid | Who did it: whoever checked the task, not always its owner |
| `kind` | text | `task`, `goal`, `streak` |
| `task_id`, `goal_id` | uuid | Unique, `on delete cascade` |
| `streak_days` | int | 7, 30, 100 or 365, for `streak` |
| `shared_task` | boolean | The task belongs to someone else |
| `occurred_at`, `day` | timestamptz, date | When, and on which local day |
| `published` | boolean | False for "No publicar" and for everything completed before this table existed |
| `hidden_at` | timestamptz | Set when it is unchecked |

### `activity_days`

One row per person and day with something in it: `tasks`, `goals`, `photos`, a `published_` twin of each, and `last_published_at`. Recounted from `activities` on every change.

### `activity_reactions`

One per person and card of the Muro (`V 02.16.00`). The app has no grant on it: it writes with `set_reaction` and `remove_reaction`, and reads through `get_feed` and `get_reactions`.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid | PK |
| `user_id` | uuid | Who reacted |
| `activity_id` | uuid | The card. Null for a day card, which is `actor_id` and `day` |
| `actor_id`, `day` | uuid, date | Whose achievement, and when |
| `kind` | text | `paw`, `cheer`, `power`, `love`, `rest` |
| `created_at` | timestamptz | The first time; choosing another keeps it |

- It goes with the activity, with either account, and when one of the two blocks the other. Unchecking a task only hides it; checking it again on another day deletes it (`private.forget_old_reactions`).
- After a friendship ends, the reaction stays but counts for nobody.

### `blocks`

Who blocked whom (`V 02.14.00`): `blocker_id`, `blocked_id`, `created_at`. The app writes it only through `block_person` and `unblock_person`. Blocking also ends the friendship or request, removes the shares between the two (each keeps their own tasks) and deletes the reactions and notifications each has from the other. Unblocking brings none of that back.

### `groups`, `group_members`

Who does things together (`V 02.18.00`). No client reads or writes them: everything goes through the [group functions](#server-functions-and-triggers).

| Column | Type | Notes |
| --- | --- | --- |
| `groups.id` | uuid | PK |
| `groups.name` | text | 1 to 40 characters |
| `groups.tone` | text | `sage`, `blue`, `clay`, `iris`, `sand`, as in goals |
| `group_members.group_id`, `user_id` | uuid | PK together |
| `group_members.role` | text | `owner`, `admin`, `member`; a unique index allows one owner |
| `group_members.joined_at` | timestamptz | The moment itself (`clock_timestamp()`): it decides who takes over |

- At most 20 people in a group and 20 groups per person, both checked in `private.enter_group`, the only way in.
- A group always has one owner. When they go, in any way, `private.group_member_gone` passes it to the admin who joined first, or else the member who joined first. The last person takes the group with them.

### `private.group_links`, `private.group_invites`

| Table | Holds |
| --- | --- |
| `private.group_links` | The one link of each group: `code` (32 hex characters from 16 random bytes) and `expires_at`, 7 days later. Replaced by "Cambiar enlace" and deleted when someone is removed. Kept as it is, not as a hash, so every admin shares the same one |
| `private.group_invites` | A friend asked to join: who, by whom, and `declined_at`. After a "no", inviting again does nothing for 30 days, and nobody is told. Deleted on joining, and when whoever invited leaves the group |

### `private.feed_pings`

When each friend was last told that someone published something (`V 02.15.00`): `actor_id`, `friend_id`, `sent_at`. It limits the messages to one a minute per pair, and rows older than an hour are deleted daily.

### `private.reaction_pushes`

One row per author: the last push about reactions they got or are about to get, so there is at most one an hour.

### `private.reports`, `private.removed_content`, `private.moderators`

Reports and their review (`V 02.14.00`). The app can send a report and read nothing back.

| Table | Holds |
| --- | --- |
| `private.reports` | Who reports (`null` once their account is gone), whose content, `kind` (`activity`, `photo`, `profile`, `group`), `target_id`, the task and photo path if any, `seen_text` as the reporter saw it, `reason`, `note`, `status` (`open`, `removed`, `dismissed`). One per reporter and target. Closed ones are kept 90 days |
| `private.removed_content` | Tasks and goals whose activity or photo the review took away. Checking the task again does not bring it back |
| `private.moderators` | The accounts that hear about a new report. Rows are added by hand |

The view `private.open_reports` lists what waits; see [reviewing reports](../operations/supabase.md#8-review-reports).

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
| `task-photos` | **No** | JPEG, 1 MB | `<owner id>/<task id>/<photo id>[_thumb].jpg` | Signed URL (1 h) for whoever can see the task, or a friend who sees its activity in detail; never what they reported or the review removed | Owner's folder |

Photos are resized on the device and re-encoded without EXIF before upload (see [privacy](../security/privacy.md)).

## Access matrix

"Shared friend" means a user the task is shared with, through `shared_tasks`. RLS is on for every table.

| Table / bucket | Owner | Shared friend | Accepted friend | Anyone signed in |
| --- | --- | --- | --- | --- |
| `profiles` | Read, update | Read | Read | Read, unless one of the two blocked the other |
| `tasks` | All | Read, update | Through `get_public_friend_tasks` only | — |
| `shared_tasks` | Read, share, unshare | Read | — | — |
| `friendships` | Read, request, answer (only who was asked), recolor, remove | — | — | — |
| `nudges` | Send, read own | Send, read own | — | — |
| `goals` | All | — | — | — |
| `task_photos` | All | **Read** | — | — |
| `task-photos` files | All | **Read** | Read, when they see the activity in detail | — |
| `streak_days` | Read, insert | — | — | — |
| `activities`, `activity_days` | Read | — | Through `get_feed`, `get_profile_activity` and `get_profile_photos` only | — |
| `activity_reactions` | Count, and every name on their own cards, through `get_feed` and `get_reactions` | — | On cards they see: the names of their own friends, and how many more | — |
| `blocks` | Read the ones they made | — | — | — |
| `groups`, `group_members` | — | — | — | Through the group functions, only for the groups they are in. Before joining, with a working link: the name, how many people, and which friends of theirs are in it |
| `private.group_links`, `group_invites` | — | — | — | — |
| `private.reports`, `removed_content`, `moderators` | — | — | — | — |
| `notifications` | Read, mark as read | — | — | — |
| `notification_preferences` | Read, insert, update | — | — | — |
| `private.push_devices` | Register and unregister, through functions | — | — | — |
| `logs` | — | — | — | — |

**Friends' calendars:** `get_public_friend_tasks()` is `SECURITY DEFINER`. It returns accepted friends' tasks with each owner's `calendar_visibility`. Title and description come back only when the calendar is public or the task is shared with the caller; otherwise they are null, and the app draws "Ocupado" (busy) blocks.

**Friends' activity:** `get_feed` and `get_profile_activity` are the only way (open since `V 02.14.00`). They apply `activity_visibility`, `published`, who can see a shared task, blocks, and what was reported or removed. `get_feed` returns the caller's own activity as their friends see it; the whole record comes from `get_profile_activity`, where each row also says whether friends get anything of it. Someone who is not a friend gets null from both profile functions, without a reason.

**Groups:** the role decides, always on the server.

| Who | Can |
| --- | --- |
| Member | See the group and its people, leave, report it |
| Admin | Also edit the name and color, invite friends, share or change the link, remove members |
| Owner | Also choose admins and remove them, hand the group over, delete it |

Members who are not friends get only name, username, photo, color and role of each other. Someone with a block in either direction is left out of the list and the count; whoever manages the group gets only the id and role of someone they blocked, to be able to remove them. Outside the group, `get_group` answers null, with no reason.

**Blocks:** `private.is_blocked(a, b)` is the only place that answers the question, in either direction. The profile and friend request policies, `private.are_friends` and `private.notify` all ask it, so calendars, "En foco", nudges, sharing and activity follow.

**"En foco" channels:** on `realtime.messages`, presence on the private topic `focus:<user id>` can be tracked only by that user and listened to by that user and their accepted friends.

**"Hay novedades" channels:** broadcast on `feed:<user id>` can be listened to only by that user, and nobody can write to it: only `private.tell_friends` sends, with an empty message. Every other private topic is closed.

## Server functions and triggers

| Function | Kind | Role |
| --- | --- | --- |
| `handle_new_user` | Trigger on `auth.users` | Creates the profile |
| `private.can_see_task(task, user)` | SQL, definer | Owner or shared with; used by the nudge and photo policies |
| `private.can_see_task_photo_file(name)` | SQL, definer | Storage read rule for `task-photos` |
| `private.tasks_check_goal_owner` | Trigger | `KG001` |
| `private.task_photos_check_owner` | Trigger | `KP001` |
| `public.nudges_rate_limit` | Trigger | `KN001` |
| `public.tasks_set_completed_at`, `private.goals_set_completed_day` | Triggers | Check the time and day of a completion |
| `private.tasks_keep_owner_choices` | Trigger on `tasks` | Only the owner changes `owner_id` and `published` |
| `private.friendships_check_answer` | Trigger on `friendships` | Only who was asked changes `status` |
| `private.log_task`, `log_goal`, `log_streak_day` | Triggers | Write `activities` |
| `private.recount_activity_day(user, day)` | Definer | Rebuilds one row of `activity_days` |
| `private.activity_items(viewer, actors, …)` | SQL, definer | Every rule about who sees which activity, also which photos and how many |
| `public.get_feed`, `public.get_profile_activity` | Signed-in users; wrappers over `private` | A page of the feed; one person's activity, with the streak, the week and the last photos on the first page |
| `public.get_profile_photos` | Signed-in users; wrapper over `private` | One person's photos, 30 at a time |
| `private.tell_friends()` | Trigger on `activities` | Tells the friends who will see the card in full that there is something new. Someone at "Solo cuántas" tells nobody. If it fails, the task is saved all the same |
| `public.set_reaction`, `remove_reaction`, `get_reactions` | Signed-in users; wrappers over `private` | React, take it back, and list who reacted |
| `private.sees_card(viewer, activity, actor, day)` | SQL, definer | Whether the Muro would show that card now; asks `activity_items`, so there is no second set of rules |
| `private.card_people`, `card_reactions` | SQL, definer | The only place that decides whose name each viewer gets |
| `private.reactions_tell_author()` | Trigger on `activity_reactions` | One unread line per card; a push after two minutes, at most one an hour. If it fails, the reaction is saved all the same |
| `private.can_see_activity_photo(name)` | SQL, definer | Lets friends who see an activity in detail load its photo |
| `public.get_groups`, `get_group` | Signed-in users; wrappers over `private` | My groups and invitations; one group with its people |
| `public.create_group`, `edit_group`, `delete_group`, `leave_group` | The same | The life of a group |
| `public.invite_to_group`, `answer_group_invite` | The same | Ask a friend, answer |
| `public.share_group`, `preview_group`, `join_group` | The same | The link: get or change it, see what it opens, join |
| `public.set_group_role`, `remove_from_group` | The same | Roles and removing |
| `private.manage_group(group, owner)` | Definer | Stops whoever may not do it, and holds the group until the change is done |
| `private.enter_group(group, user, role)` | Definer | The only way in: both limits, one at a time |
| `private.group_member_gone()` | Trigger on `group_members` | Keeps one owner, or deletes an empty group |
| `public.block_person`, `unblock_person`, `blocked_people` | Signed-in users; wrappers over `private` | Block, undo it, and list who I blocked |
| `private.is_blocked(a, b)`, `private.hidden_people()` | SQL, definer | Whether one blocked the other; everyone hidden from the caller |
| `public.report_content(kind, target, reason, note, block)` | Signed-in users; wrapper over `private` | Reports something the caller can see now, and can block its author in the same step. A group counts against its owner and never blocks them |
| `private.activity_hidden`, `private.photo_hidden` | SQL, definer | What the viewer reported or the review removed |
| `private.resolve_report(id, outcome)` | Dashboard only | Closes a report: `removed` or `dismissed` |
| `private.notify(user, type, data)` | Definer | The only way to notify: writes the inbox row, reads the settings, and queues the push for now or for the end of quiet hours |
| `private.notify_friendship`, `notify_task_share`, `notify_task_change`, `notify_nudge`, `notify_streak_day` | Triggers | Call `private.notify` with a type and ids; never tell the person who acted |
| `public.register_push_device`, `unregister_push_device` | Signed-in users | This phone starts or stops getting the caller's pushes |
| `private.owns_task(task, user)` | SQL, definer | Lets the owner share a task without reading `shared_tasks` again |
| `public.push_batch`, `push_retry`, `push_delete`, `push_archive` | Definer, service role only | The `push` function's access to the queue |
| `private.profiles_hide_private_data` | Trigger on `profiles` | Moves the push token out and blanks the email before the row is written |
| `public.push_clear_token(token)` | Definer, service role only | Removes a device that Firebase rejects |
| `public.orphan_task_photo_files(limit)` | Definer, service role only | `task-photos` files with no row, older than a day |
| `private.are_friends(a, b)`, `private.focus_topic_owner(topic)` | SQL | The `focus:` channel policies |
| `private.run_logs_retention`, `private.run_reports_retention`, `private.drain_push`, `private.invoke_internal` | Definer | Cron job bodies; `invoke_internal` calls an Edge Function with the Vault key |
| `public.delete_account(target)` | Definer | Removes the user and, by cascade, their data |

The `private` schema is not exposed by the API, so its functions cannot be called over REST.

### Error codes

| Code | Raised by | The app |
| --- | --- | --- |
| `KG001` | A task joins someone else's goal | Drops the goal from the task |
| `KN001` | A nudge repeated within 30 minutes | Shows "Ya le diste un empujoncito hace poco" (`NudgeTooSoonFailure`) |
| `KR001` | More than 20 reports in a day | Says to try again tomorrow (`TooManyReportsFailure`) |
| `KR002` | Reacting to a card that is not there for them, or is theirs | Drops the reaction without a message |
| `KR003` | Joining a group that already has 20 people | Says it is full (`GroupFullFailure`) |
| `KR004` | Being in more than 20 groups | Says so (`TooManyGroupsFailure`) |
| `KR005` | A link or an invitation that no longer works | Says to ask for a new one (`GroupLinkFailure`) |
| `KP001` | A photo for someone else's task | Drops the upload and logs `photos.sync.dropped` |
| `23503` | Foreign key, row not there yet | Retries (goal before task, task before photo) |
| `23505` | Unique violation on create | Sends the create again as an update |

## Queue and jobs

`pgmq` queue `push`: one message per notification, with only its id (and the devices left, on a partial retry), read with a 60-second visibility timeout, archived after 5 reads. Jobs: see [Supabase › Scheduled jobs](../operations/supabase.md#scheduled-jobs).

## Realtime

Published tables: `tasks`, `shared_tasks`, `friendships`, `profiles`, `goals`, `task_photos`, `notifications`. Each repository refetches when its table changes; see [architecture](architecture.md#realtime). Presence runs on private `focus:<user id>` channels (`RealtimeFocusPresence`), and Broadcast on private `feed:<user id>` channels.

## On the device (drift, schema v5)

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
| `pending_reactions` | v5 | My last choice on each card, waiting; "none" takes it back |

Photo files live in the app's documents folder under `photos/`. Migrations are tested with drift's `SchemaVerifier` against the exported schemas in `drift_schemas/` (see [testing](testing.md#database-migrations)). The rules for the outboxes are in [offline sync](offline-sync.md).
