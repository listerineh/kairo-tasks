# ADR 0009: Kairo as a social network: activities, feed and privacy

| | |
| --- | --- |
| **Status** | Accepted (2026-12-30) |
| **Date** | 2026-12 (built from V 02.13 onwards) |
| **Last reviewed** | 2027-01-01, V 02.17.00 |

## Context

The owner wants Kairo to work like Strava for productivity: every completed task or goal is logged as an activity (with its photo, if any), a **Muro** shows what friends and groups do as it happens, each person has a profile with their stats and activity log, and people react to activities. A profile that hides its details still shows activity to friends, but only as counts ("completó 5 tareas hoy").

What Kairo already has: friendships, `profiles.calendar_visibility`, private task photos with signed URLs ([ADR 0006](0006-private-photo-bucket.md)), stored streak days, a `pgmq` push queue, Realtime Presence, and an offline outbox ([ADR 0003](0003-offline-first-outbox.md)). The backend is Supabase Free: 500 MB database, 1 GB storage, 200 concurrent Realtime connections.

V 02.09.00 fixed a leak where hidden task titles reached friends' phones and the app only hid them on screen. The feed must never repeat that.

## Decision

1. **Activities are rows written by the server.** A new `activities` table (`id`, `actor_id`, `kind`, `subject_id`, `occurred_at`, `day`, `snapshot` jsonb, `group_id`, `hidden_at`) is filled by triggers on `tasks`, `goals`, `streak_days` and `task_photos`, not by the app. A completion queued offline produces its activity when it reaches the server, dated by `completed_at`. The app cannot forge or edit activities.
2. **Kinds at first:** task completed, goal completed, streak milestone (7, 30, 100, 365). The photo is part of the task's activity, not an activity of its own. Focus rounds and "joined Kairo" come later.
3. **Fan-out on read.** The feed is a query over the activities of the people I can see, ordered by `occurred_at` with keyset pagination, on an index `(actor_id, occurred_at desc)`. With at most a few hundred friends per person this is cheap; fan-out on write (one inbox row per follower) is deferred until the numbers ask for it.
4. **Privacy is enforced on the server, in one place.** Clients read the feed only through `get_feed(cursor)` and `get_profile_activity(user, cursor)`, both `SECURITY DEFINER`, never the table (RLS allows the owner only). A new `profiles.activity_visibility` decides what friends receive:
   - `details`: each activity with title, goal and photo;
   - `counts`: one row per person and day and kind ("5 tareas", "1 meta"), built from `activity_days`, with no titles, ids or photos;
   - `none`: nothing in the feed, but the profile still shows totals.

   Existing users start at `counts`.

   The strictest of `activity_visibility`, the task's own "no publicar" switch and the group's rules wins. Hidden fields are never sent, not just hidden on screen.
5. **Daily rollups.** `activity_days` (`user_id`, `day`, `tasks`, `goals`, `photos`) is kept by the same triggers. It feeds the `counts` view, the profile stats (week totals, a year heatmap, best streak) and a future recap, without scanning activities.
6. **Unchecking retracts.** Unchecking or deleting a task sets `hidden_at` on its activity, so the feed never shows something that did not happen. The streak day stays ("lo ganado se queda", SPEC-streak). Reactions on a retracted activity disappear with it.
7. **Audience: friends and groups only.** No public profiles, no global feed and no follower model at first. That keeps moderation small and matches who the app is for.
8. **Reactions, not comments, first.** `activity_reactions` (`activity_id` or a rollup's `(actor, day)`, `user_id`, `kind`), one per person and activity, from a small set of reactions drawn in Kairo's style. Comments are a later module: they need moderation, reporting and notification rules of their own.
9. **Safety ships with the feed.** Photos and activities seen by others are user content, and both stores require a way to block and report it. `blocks` hides both people from each other everywhere (feed, profile, Presence, sharing), and `reports` stores reports for the owner to review. No feed release goes out without them.
10. **Freshness without Realtime fan-out.** The feed loads on open and on pull-to-refresh. A new activity sends a tiny Broadcast ping ("hay novedades") on each friend's private channel through `realtime.send`, so the app shows a "new activity" pill and refetches only when asked. Postgres Changes on `activities` would be checked by RLS per subscriber and would not scale on the free tier.
11. **Offline.** The last page of the feed and my own profile are cached in drift; reactions go through an outbox like other writes. Reading friends' activity needs the network, so it shows the cached page with a quiet "sin conexión" state.
12. **Notifications.** A reaction to my activity is a push through the existing `pgmq` queue, collapsed per activity ("A Ana y 3 más les gustó…") and limited per hour. Friends' new activities are never pushed one by one.
13. **Storage budget.** Activities store a small snapshot (title, goal name, photo path), about 300 bytes each, so 1 million activities fit in about 300 MB. Retracted activities and rollups older than a configurable age can be pruned by a `pg_cron` job if the database nears its limit.

## Revised 2026-12-31 (`activity-log`)

Building it changed three points; the [spec](../specs/groups-goals/SPEC-activity-log.md) has the detail.

- **No `snapshot` (points 1 and 13).** Activities hold ids only. Titles, goal names and photos are read from their own tables, so a rename shows everywhere, and deleting a task leaves nothing behind.
- **The phone says when (point 1).** It sends the time and local day of each completion, and the server accepts them within limits.
- **Reading waits for safety (points 4 and 9).** `get_feed`, `get_profile_activity` and the photo rule exist, but the app cannot call them until `social-safety` ships blocking.

## Revised 2026-12-31 (`social-safety`)

- **Reading is open (points 4 and 9).** Blocking and reporting are built, and their last migration grants both functions. The [spec](../specs/groups-goals/SPEC-social-safety.md) has the detail.
- **Reports live in `private`,** with the review in the Supabase dashboard; the app can only send them.

## Revised 2026-12-31 (`feed`)

- **The ping is quieter (point 10).** It goes only to friends who will see the card in full, at most once a minute per pair, and never from someone at `counts`.
- **My own rows (point 4).** `get_feed` gives me what my friends get; my whole record is in `get_profile_activity`.
- **The page is kept in `JsonCache` (point 11),** which is stored in drift, instead of a table of its own.

## Revised 2027-01-01 (`social-profile`)

- **A week instead of a year (point 5).** The profile has a bar per day of the week and the photos; the year heatmap is not built.
- **More is kept (point 11).** The friends' profiles already opened are on the device too, the last 20, and go away with the friendship.
- **The same function decides the profile (point 4).** Its rows, its photos and their number come from `private.activity_items`.

## Consequences

- One query path (`get_feed`) carries every privacy rule, so it is the place to test: pgTAP tests check what each viewer receives for each visibility, block and group rule.
- Triggers make `tasks` and `goals` writes a little heavier; they stay `security definer` with a fixed `search_path` and are covered by the database CI job.
- The `counts` view gives private users a presence in the feed without exposing what they do, which is the owner's requirement.
- A follower model, public profiles, comments and fan-out on write are all possible later without changing the activity rows.
- Adding the feed is a product change: **Juntos becomes Muro** (feed first, friends and "En foco" inside it) and **Yo becomes the profile** people see, with settings behind it.

## Revised 2027-01-01 (`reactions`)

- **Names stay among friends (points 7 and 8).** The author of a card sees everyone who reacted; anyone else, only their own friends and a number. Otherwise a card would show who knows whom.
- **The notice waits (point 12).** One line per card in the inbox, and a push two minutes later, at most one an hour for all the cards. The [spec](../specs/groups-goals/SPEC-reactions.md) has the rules.
