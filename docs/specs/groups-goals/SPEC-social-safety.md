# Spec: `social-safety`

> Module of [MAP.md](MAP.md). Status: **approved 2026-12-31** with the three recommended answers; built the same day, `V 02.14.00`. Architecture: [ADR 0009](../../adr/0009-social-activity-feed.md), point 9.

## Objective

Let anyone block a person or report what they see, and only then open the reading of friends' activity that [`activity-log`](SPEC-activity-log.md) left closed.

**Users:** everyone, who can block, report and undo a block; and the owner, who reviews reports. **Done means** that after a block neither person can see or reach the other through any table, function, file or channel, proven by tests, and that the `feed` module can start.

Both stores ask for this before an app shows people content made by others: a way to report it, a way to block who made it, and someone who answers.

## What exists today (reviewed 2026-12-31, `V 02.13.00`)

| Area | Today | Consequence |
| --- | --- | --- |
| Profiles | Any signed-in person can read every profile and find it by username | A block must hide the profile, not only the friendship |
| Friendship | Opens calendar, "En foco", nudges, sharing and, soon, activity | Ending it closes most doors at once |
| Friend requests | Only the person who was asked can accept (fixed 2026-12-31, already in production) | A friendship is real consent, so blocking can rely on it |
| "Quitar amigo" | Ends the friendship; tasks already shared stay shared | A block has to do more |
| Notifications | Everything goes through `private.notify`, which knows who acted | One place to silence a blocked person |
| Shared photos | A friend with a shared task sees its photo | They can already need to report one |
| Feed functions | Written and tested, granted to nobody | This module grants them |

## Proposal

### 1. Blocking

Table `blocks` (`blocker_id`, `blocked_id`, `created_at`). A person reads only the blocks they made; the app writes through two functions, `block_person` and `unblock_person`.

Blocking does all of this in one transaction:

1. Ends the friendship, or removes the request, in either direction.
2. Removes the shares between the two. Each person keeps their own tasks.
3. Deletes the notifications each has from the other.

While the block lasts, **for both people**:

| Place | Result |
| --- | --- |
| Search and profiles | The other person does not exist |
| Friend request, share, nudge | Refused, with the same error as any other refusal |
| Calendar, "En foco", activity, photos | Nothing |
| Notifications | None, even about a task that a third person shares with both |

- **The other person is never told.** To them it looks as if the friendship ended; no "stopped sharing" notice goes out.
- **A task a third person shares with both stays with both.** It belongs to that person.
- Unblocking only removes the block. The friendship and the shares do not come back.
- The one exception to "does not exist": the list of people I blocked still shows me their name, through its own function.
- `private.is_blocked(a, b)` is the only place that answers the question. `private.are_friends`, the profiles policy, the friend request policy and `private.notify` all ask it.

### 2. Reporting

Table `private.reports`, written only by `report_content` and read by nobody in the app.

| Column | Notes |
| --- | --- |
| `reporter_id`, `reported_id` | Who reports, and whose content it is |
| `kind` | `activity`, `photo` or `profile` |
| `target_id`, `task_id`, `photo_path` | The activity, the photo's task or the person; and the task and photo, when it applies |
| `seen_text` | The title or name as the reporter saw it, copied by the server, because the person can rename or delete it later |
| `reason` | `offensive`, `private`, `spam`, `other` |
| `note` | Optional, up to 500 characters, for `other` |
| `status`, `resolved_at` | `open`, `removed`, `dismissed` |

- The server accepts a report only about something that the reporter can see at that moment.
- Reporting the same thing twice updates the first report. At most 20 a day per person (`KR001`).
- A reported activity or photo disappears for me at once. A reported profile stays unless I also block the person.
- The reported person is never told who reported them.
- Closed reports are deleted after 90 days by a daily job, next to the existing cleanup.

### 3. Reviewing (the owner)

- `private.moderators` lists the accounts that review. A new report sends them a notification (inbox and push) with no names or titles in it. It uses the existing `system` type, so neither the `push` function nor older apps change.
- The review happens in the Supabase dashboard: a view, `private.open_reports`, and one function, `private.resolve_report(id, 'removed' | 'dismissed')`.
- `removed` takes the activity and its photo out of every friend's view for good, even if the task is checked again. The task itself stays with its owner.
- Closing an account for repeated abuse is done by hand in the dashboard; the steps go in the operations guide, with the target of answering within 24 hours.

### 4. Opening the activity

In the last migration, after the rules above: grant `get_feed` and `get_profile_activity` to signed-in users, and connect `private.can_see_activity_photo` to the `task-photos` read policy. Reported and removed activities are left out of both.

### 5. In the app

The design is already chosen: one sheet, with a reason and a switch to block the person too.

| Where | What |
| --- | --- |
| A friend's sheet | "Reportar" opens the sheet; "Bloquear" asks once and blocks |
| A friend request, a search result | The same two options, behind the three dots |
| The photo of a task someone shared with me | "Reportar foto" |
| Yo › Cuenta › **Personas bloqueadas** | The list, with "Desbloquear" |

The three dots on an activity card arrive with the Muro (`feed`) and open this same sheet.

Blocking and reporting need a connection. Without one, the buttons say so, like the rest of the friends' actions. After a block, the cached copies of friends, calendar and tasks on the phone are refreshed, so nothing of that person stays on it.

## Tech stack

Flutter 3.47, flutter_bloc, drift; Supabase Postgres (RLS, SQL functions, `pg_cron`). No new dependencies.

## Commands

```bash
flutter analyze
flutter test
supabase db reset && supabase test db
```

## Project structure

- `supabase/migrations/`: one for blocks, one for reports and reviewing, and a last one that opens the activity.
- `supabase/tests/database/09_social_safety.test.sql`.
- `lib/features/safety/`: repository, cubit, the report sheet and the blocked people page.
- `lib/features/social/`, `lib/features/profile/` and the task photo: only the entry points.
- Docs: data model, privacy, Supabase operations (reviewing), migrations, roadmap, MAP, store listing, changelog (`V 02.14.00`).

## Code style

As the last migrations: `security definer` with an empty `search_path`, full names, and grants stated in full.

```sql
create policy "Users can view profiles"
  on public.profiles for select to authenticated
  using (not private.is_blocked((select auth.uid()), id));
```

## Testing strategy

- **pgTAP:** for each place in the table of section 1, blocker and blocked, before, during and after the block; a third person's shared task; no notification to the blocked person; reports about something that the reporter cannot see; the daily limit; nobody reading `reports`; `removed` surviving a new check; deleting either account.
- **Dart:** the cubit, with failure and no connection; the caches refreshed after a block.
- **Widgets and goldens:** the sheet, the confirmation and the blocked people page, light, dark and at 200% text.
- **Speed:** the feed page stays under 50 ms with 10,000 activities, and profile search does not get noticeably slower.

## Boundaries

- **Always:** decide in SQL; add a test for each place where two people can meet.
- **Ask first:** applying the migrations to production; adding the owner's account to `private.moderators`.
- **Never:**
  - tell someone that they were blocked or reported;
  - put names or titles from a report in a notification or a log;
  - open the activity before blocking works in the same database.

## Success criteria

1. After a block, neither person gets anything of the other through any table, function, file or channel, except the blocker's own list of blocked people.
2. The blocked person receives no notice, and no error that says why.
3. A report reaches the owner with enough to decide, even if the content was renamed. If its photo was deleted, the report says so.
4. Friends can read activity and photos exactly as `activity-log` defines, and nobody else can.
5. An installed `V 02.12.00` app keeps working.

## Rollback

A new migration that revokes the two feed functions and disconnects the photo rule. The tables can stay. Friendships and shares removed by a block do not come back.

## Not in this module

The Muro and its cards (`feed`), blocks inside a group (`groups`), automatic filters for words or images, a review screen inside the app, and the community rules page, which goes with the store release.

## Open questions

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | When I block someone, what happens with the tasks we share? | They stop being shared, both ways; each person keeps their own |
| 2 | How do you hear about a report? | A Kairo notification to your account, and you review it in Supabase |
| 3 | Does reported content disappear for everyone, or only for who reported it? | Only for who reported it, until you decide; otherwise one person could hide anyone's activity |
