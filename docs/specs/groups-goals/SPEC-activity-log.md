# Spec: `activity-log`

> Module of [MAP.md](MAP.md). Status: **approved 2026-12-31** with the three recommended answers; built 2026-12-31, `V 02.13.00`. Architecture: [ADR 0009](../../adr/0009-social-activity-feed.md).

## Objective

Record what each person achieves (tasks, goals, streak milestones) as activities on the server, count them per day, and decide in one place what each friend may receive. This is the base of the Muro, the reactions and the profile; this module shows no feed yet.

**Users:** everyone, who gets two controls: who sees my activity, and "No publicar" on a task. **Done means** that the server can answer "what may Luis see of Ana?" correctly for every setting, proven by tests.

## What exists today (reviewed 2026-12-31, `V 02.12.00`)

| Area | Today | Consequence for this module |
| --- | --- | --- |
| Completion time | The app strips `completed_at` before sending; a trigger writes the server's `now()` | A task completed offline on Monday and synced on Wednesday would appear on Wednesday |
| Local day | Only `streak_days` holds the phone's local date | The server cannot tell which day a task counts for without being told |
| Who completed it | A friend can complete a task shared with them; nothing records who did | The activity must remember the person who checked it |
| Shared edits | A friend a task is shared with can update every column of it | They could turn "No publicar" off on someone else's task |
| Privacy | `profiles.calendar_visibility` covers the calendar only | Activity needs its own setting |
| Photos | Readable only by people who can see the task | A friend allowed to see details could not load the photo |
| Production | 3 people, 18 tasks, 8 completed, 16 MB | The backfill is tiny |

## Proposal

### 1. When and which day

The app sends `completed_at` and a new `tasks.completed_day` (the phone's local date) when a task is checked. The trigger accepts them within limits: never in the future, never more than 30 days ago, and the day at most one away from the UTC date of the moment. Anything else, or an older app that sends nothing, gets the server's time and the time zone of the device used last (UTC without one).

Goals already send their own `completed_at`; they get the same limits and a `completed_day`.

### 2. `activities`

One row per achievement, written only by triggers.

| Column | Notes |
| --- | --- |
| `id`, `actor_id` | Who did it: whoever checked the task, not always its owner |
| `kind` | `task`, `goal`, `streak` |
| `task_id`, `goal_id` | What it is about, `on delete cascade` |
| `streak_days` | 7, 30, 100 or 365, for `streak` |
| `occurred_at`, `day` | From section 1 |
| `published` | False for "No publicar" and for the backfill |
| `hidden_at` | Set when it is unchecked |

- **No text is copied.** Titles, goal names and photos are read from their own tables when the feed is built, so renaming a task renames it everywhere. This replaces the `snapshot` column of ADR 0009.
- Unchecking hides the activity; checking again shows the same one. If it is the same day it keeps its first time, so nobody can jump to the top by checking and unchecking.
- Deleting the task deletes its activity.
- `group_id` arrives with the `groups` module.

### 3. `activity_days`

One row per person and day: `tasks`, `goals` and `photos`, each with a published twin, and `last_published_at`. It is recounted from `activities` for that person and day on every change, so it cannot drift.

I always see my full numbers. Friends only ever receive the published ones.

### 4. Who sees what

New column `profiles.activity_visibility`:

| Value | In the app | A friend receives |
| --- | --- | --- |
| `details` | Todo | Each activity: title, goal and photo |
| `counts` (default, also for current users) | Solo cuántas | One line per day: "5 tareas, 1 meta" |
| `none` | Nada | Nothing in the feed; the profile keeps the totals and the streak, without saying which days |

Rules, strictest first:

1. Not friends: nothing.
2. The task says "No publicar" (`tasks.published = false`): only its actor sees it, and friends' counts leave it out. Only the owner can change this switch; a trigger keeps it as it was when anyone else updates the task. The same trigger keeps the task's owner: until now a friend could make a shared task theirs, and so publish it.
3. The actor's `activity_visibility`.
4. Someone else's task: the title and photo go only to viewers who can already see that task. Everyone else gets it as part of the count.

Streak milestones reach only friends of someone at `details`.

In a `counts` line, the time is rounded to the hour, so it does not reveal when someone was awake or working to the minute.

### 5. Reading

Two functions are the only way to read other people's activity. Both check the rules above and return nothing they must hide:

- `get_feed(cursor, limit)`: mine and my friends', newest first, 30 per page, at most 50.
- `get_profile_activity(user, cursor, limit)`: one person's, plus their totals: week, year by day, current and best streak.

RLS lets a person read only their own rows of both tables, and nobody can write them.

**Not granted to the app yet.** `social-safety` grants both functions together with blocking, so nobody can read a friend's activity in production before they can be blocked.

### 6. Photos

`private.can_see_activity_photo` accepts friends who may see that activity in detail. It is written and tested, but **not connected** to the storage policy yet: `social-safety` connects it together with the grants of section 5, so no friend can load a photo before they can be blocked. The same signed URLs (1 hour) will be used.

### 7. In the app

- Yo › Cuenta: **"Quién ve tu actividad"** (Todo, Solo cuántas, Nada), next to the calendar's setting, with one line on what friends will see.
- Create and edit task: **"No publicar"** under the other options, off by default. Hidden on tasks that are not mine.
- The switch works offline, through the task outbox. The setting needs a connection, like every other profile setting, and says so inline.

### 8. History

Tasks and goals completed before this module become activities with `published = false`: they fill my own year, and no friend sees anything old.

## Tech stack

Flutter 3.47, flutter_bloc, drift; Supabase Postgres (triggers, RLS, SQL functions). No new dependencies.

## Commands

```bash
flutter analyze
flutter test
supabase db reset && supabase test db
```

## Project structure

- `supabase/migrations/`: one for the tables, triggers and backfill; one for the reading functions and the photo rule.
- `supabase/tests/database/07_activity.test.sql`: every viewer against every rule.
- `lib/features/tasks/`: `published`, `completed_day`, and `completed_at` sent on completion.
- `lib/features/profile/`: `activityVisibility` and its row in Yo.
- Docs: data model, privacy, offline sync, ADR 0009 (section 2), roadmap, MAP, changelog.

## Code style

As the last migrations: `security definer` with an empty `search_path`, full names, and grants stated in full.

```sql
create policy "Users can see their activities"
  on public.activities for select to authenticated
  using (actor_id = (select auth.uid()));

revoke all on public.activities from public, anon, authenticated;
grant select on public.activities to authenticated;
```

## Testing strategy

- **pgTAP:** a matrix of viewer (me, friend, friend the task is shared with, stranger, pending request) by setting (`details`, `counts`, `none`) by "No publicar", checking the exact columns returned. Also: unchecking and checking again, deleting, renaming, a friend completing my task, a friend trying to publish my task, dates outside the limits, milestones, the backfill, and deleting an account.
- **Dart:** the outbox sends the time and day of the completion, not of the sync; the switch offline, and the setting with its rollback when saving fails.
- **Widgets and goldens:** the row in Yo with its options, and the switch in the task form.

## Boundaries

- **Always:** decide visibility in SQL; add a test for each new rule.
- **Ask first:** applying the migrations to production.
- **Never:**
  - send a hidden title, id or photo and rely on the app to hide it;
  - put titles in logs or in `activities`;
  - let the app write an activity.

## Success criteria

1. A task completed offline appears on the day it was completed.
2. With `counts`, no title, task id or photo of mine reaches a friend, by any table, function or file.
3. "No publicar" keeps a task out of what friends receive, numbers included.
4. Unchecking removes the activity from every reader at once and corrects that day's count.
5. Nobody can create or change an activity, their own included.
6. With 10,000 activities from 50 friends, a page of the feed takes less than 50 ms in the local database.
7. An installed `V 02.12.00` app keeps working.

## Not in this module

The Muro, its live "new activity" notice and its cache (`feed`); blocking and reporting (`social-safety`); reactions; the profile screen; focus rounds as an activity.

## Decisions on the open questions (owner, 2026-12-31)

| # | Question | Decision |
| --- | --- | --- |
| 1 | A friend completes a task I shared with them. Whose achievement is it? | Theirs: the person who checked it |
| 2 | Does a "No publicar" task count in the number my friends see? | No. It counts only in my own stats |
| 3 | What happens with what was completed before? | It fills my own year; friends see nothing old |
