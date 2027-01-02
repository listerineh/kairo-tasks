# Capability Map: Loader, Offline, Grupos, Metas, Sin fecha y Calendario (Kairo 2.2)

> Status: approved 2026-12-28; revised 2026-12-30 for Kairo social (see the Revision section). Module specs (`SPEC-<id>.md` in this folder) are written only after this map is approved.

## Decisions taken with the owner (2026-12-28)

- A group can include people who are not friends (invite by link).
- Visibility rules are set per group. Each user's existing choice to hide their task details (`profiles.calendar_visibility`) still applies: the most restrictive of the two wins.
- A group task is for the whole group by default; the creator can narrow it to some members.
- **Metas** (goals): a user or a group creates a goal that holds tasks; the goal shows a progress bar (completed / total tasks).
- Calendar sync is one-way (Kairo → calendar) at first, with a data model that allows two-way later.

## Modules

| Module id | Responsibility | Depends on |
| --- | --- | --- |
| `kairo-loader` | One custom animated loader (simple, alive) for the whole app; designed first on the Kairo 2.0 canvas, the owner picks one, then every spinner, progress and loading state uses it (respects reduced motion) | — |
| `offline-first` | The app stays usable with no connection: every feature renders from the last cached data (tasks already have a local store and outbox; extend caching to profile, friends, groups, calendar, nudges); only actions that need the network pause, with a quiet inline state instead of endless loaders or "sin conexión" screens | — |
| `local-db` | Move the on-device cache from `SharedPreferences` to SQLite (drift): tasks, outbox and the `JsonCache` reads become tables with a schema and migrations; one-time import of the existing prefs data on upgrade, then the old keys are removed. Repositories keep their interfaces, only the local stores change | `offline-first` |
| `streak` | Make the streak a moment, not a number (built 2026-12-30, `V 02.10.00`, direction A "Llama"; streak days are stored, not computed): a dedicated streak view (current and best streak, week strip with done days, a calendar of the month), a full-screen celebration when the day's streak is earned (Kairo reacts, the counter rolls up, confetti in apricot, haptics), milestone moments (7, 30, 100 days) and a gentle "keep it alive" reminder in the evening. Designed first on the canvas, the owner picks one. Original look: inspired by how Duolingo makes the streak lively, without copying its flame, characters or screens. Respects reduced motion | — |
| `kairo-redesign` | Redesign Kairo the cat (added 2026-12-30, built 2026-12-30, `V 02.11.00`, direction B "Bolita"): keep the chubby, very fluffy calico the owner loves, but give it more personality so it no longer reads as a toy: richer expressions and poses, fur and silhouette with more life, and better animations (idle breathing and blinking, reactions to the user, celebrations, transitions between moods). Designed first on the canvas, the owner picks one; every place the mascot appears uses it. Respects reduced motion | `streak` |
| `someday-visibility` | Undated tasks always reachable: an "Algún día" strip on Hoy (count + top 3 by priority) and a "Todas" view with filters | — |
| `goals` | Personal goals: `goals` table, `tasks.goal_id`, progress bar, goal page, pick a goal in the create sheet | — |
| `today-focus` | Hoy shows only today: "Ver todas" leaves Hoy, Todas becomes Planear → Lista, and a search icon on Hoy searches every task | `someday-visibility` |
| `groups` | (Built 2027-01-01, `V 02.18.00`, [spec](SPEC-groups.md).) Groups, members and roles (owner, admin, member), invite links (deep link), group settings, Grupos section in Juntos | — |
| `group-tasks` | `tasks.group_id`, assignees (empty = whole group), visibility rules in RLS (extend `private.can_see_task`), group push notifications | `groups` |
| `group-goals` | Goals owned by a group, progress across members, per-member view of their part | `goals`, `group-tasks` |
| `calendar-sync` | On-device sync to a "Kairo" calendar (EventKit / CalendarContract): covers Apple Calendar and Google accounts on the phone; opt-in from Yo; local task↔event mapping with `updated_at` so two-way can come later | — |
| `supabase-platform` | Shared Supabase building blocks (spec approved and built 2026-12-29, `V 02.09.00`, narrowed to what has a consumer now): advisor fixes, `pg_cron` jobs (log retention, orphaned photo files), a `pgmq` push queue with retries, Realtime Presence for "En foco" in Juntos, pgTAP tests in CI. Moved to their consumers: streak server jobs → `streak`, invite tokens → `groups`, full-text search → `group-tasks`, Broadcast → a later `focus-together`, anonymous sign-in → a later `guest-mode` | — |
| `task-photos` | Complete a task with a photo (built 2026-12-29, `V 02.08.00`): take one with the camera when checking a task off, compressed on the device, kept locally and uploaded through the outbox to a private bucket; shown on the task and in Hechas. Base for a future `wrapped` (yearly or monthly recap with photos and metrics) | `local-db` |
| `docs` | Professional documentation for the whole app (built 2026-12-29, `V 02.08.01`): a product-grade README, a docs handbook (product, engineering, operations, security, ADRs), CONTRIBUTING and SECURITY, every doc checked against the code as of `V 02.08.00`, and a test that fails on broken links | — |

Status of every module (built, released, next) lives in the [roadmap](../../product/roadmap.md).

Build order: `kairo-loader` → `offline-first` → `local-db` → `someday-visibility` → `goals` → `streak` → `kairo-redesign` → `groups` → `group-tasks` → `group-goals`. `calendar-sync` and `streak` have no dependency and can go in any slot. `supabase-platform` goes before `streak` and `groups`, which use its cron jobs, Presence and invite tokens. `task-photos` can go in any slot after `local-db`. `docs` goes after the module in progress lands, so it describes the code as it is.

`offline-first` goes before the new features so goals and groups are built cache-first from the start, and its "paused" states use the new loader.

`local-db` (added 2026-12-29) goes right after it: goals and groups add more local data, and querying it (filters for "Todas", goal progress) is cheaper to build on tables than on JSON blobs in `SharedPreferences`.

Versioning: each module that ships is a minor bump (`V 02.02.00`, `V 02.03.00`, ...).

## Revision: Kairo social (approved 2026-12-30)

The owner asked to make Kairo a social network for productivity, like Strava: an activity log per person, a **Muro** with friends' and groups' activity, reactions, and profiles with stats; plus a module to make CI faster. Architecture decisions: [ADR 0009](../../adr/0009-social-activity-feed.md). This revision replaces the build order above; where the two disagree, this section wins.

### New modules

| Module id | Responsibility | Depends on |
| --- | --- | --- |
| `ci-speed` | Faster pipelines (built 2026-12-30, `V 02.10.01`, [spec](SPEC-ci-speed.md)). Measured 2026-12-30: CI takes 5 to 15 min, the macOS job 6.7 min (Flutter setup 89 s, cache save 52 s, code generation 43 s, tests 170 s) and the rest is waiting for a macOS runner. Plan: analyze and non-golden tests on Linux; goldens on macOS only when UI files change (or made platform-independent and moved to Linux); path filters so docs-only changes skip Flutter and app-only changes skip the database job; cache pub, build_runner outputs and the Supabase images; shard the tests. Target: under 4 min for a typical PR | — |
| `activity-log` | (Built 2026-12-31, `V 02.13.00`, [spec](SPEC-activity-log.md).) Server side of the feed: `activities` and `activity_days` filled by triggers on tasks, goals, streak days and photos; `profiles.activity_visibility` (`details` / `counts` / `none`) and a per-task "no publicar" switch; `get_feed` and `get_profile_activity` as the only read path, with redaction on the server; retraction on uncheck; pgTAP tests for every viewer and visibility | `streak` ✓, `task-photos` ✓ |
| `social-safety` | (Built 2026-12-31, `V 02.14.00`, [spec](SPEC-social-safety.md).) Block and report: `blocks` hides two people from each other everywhere, `reports` for activities, photos and profiles, reviewed by the owner. Required by both stores before others can see user content | `activity-log` |
| `feed` | (Built 2026-12-31, `V 02.15.00`, [spec](SPEC-feed.md).) The Muro: Juntos becomes Muro with the feed first (activity cards with photo, title or counts, Kairo's touch), "new activity" pill from a Broadcast ping, pagination, drift cache, friends and "En foco" inside it | `activity-log`, `social-safety` |
| `reactions` | (Built 2027-01-01, `V 02.16.00`, [spec](SPEC-reactions.md).) Kairo-style reactions on activities and daily rollups, offline through an outbox, collapsed and rate-limited push through the `pgmq` queue | `feed` |
| `social-profile` | (Built 2027-01-01, `V 02.17.00`, [spec](SPEC-social-profile.md).) Strava-style profile: header with streak, week totals, a year heatmap, goals in progress and photos, then the activity log; the same screen for me and for a friend, with what they may see; Yo becomes this profile with settings behind it | `activity-log` |

### Modules that change

| Module | Change |
| --- | --- |
| `kairo-redesign` | Also draws Kairo for the feed and profile (reactions, empty Muro, milestone cards), so it goes before `feed` |
| `groups` | Group pages get a group feed (members' activities on group tasks and goals); invite links unchanged |
| `group-tasks` | Group visibility rules feed the same redaction as `activity_visibility`: the strictest wins |
| `group-goals` | A finished group goal is a group activity that every member can react to |
| `streak` ✓ | Milestones (7, 30, 100, 365) become activities; nothing else changes |
| `task-photos` ✓ | The photo shows on the activity card through the existing signed URLs, only when the viewer may see details |
| `supabase-platform` ✓ | Broadcast, moved earlier to a later `focus-together`, is needed now for the feed's ping; the `pgmq` queue carries reaction pushes |
| `calendar-sync` | No change |
| Later `wrapped` | Built on `activity_days` instead of scanning tasks |

### Build order

`ci-speed` → `kairo-redesign` → `activity-log` → `social-safety` → `feed` → `reactions` → `social-profile` → `groups` → `group-tasks` → `group-goals`. `calendar-sync` in any slot. The store release stays last, and needs `social-safety`.

Groups go after the feed so group pages are born with a group feed instead of getting it later.

### Decisions taken with the owner (2026-12-30)

1. **Audience:** friends and group members only; no public profiles and no global feed.
2. **Privacy:** a new `profiles.activity_visibility` with `details`, `counts` and `none`; existing users start at `counts`.
3. **Unchecking a task** hides its activity; the streak day stays.
4. **Comments** are a later module; reactions only for now.
5. **Tabs:** Juntos becomes Muro, and Yo becomes the person's profile with settings behind it.
6. **Per-task "no publicar"** switch in the create sheet.
7. **Design** (2026-12-31), drawn on the canvas board "Muro":
   - `feed` and `reactions`: one card per achievement, in order. A tap leaves a paw; holding opens the five reactions.
   - `social-profile`: the streak large on `ink` with the week's bars, then photos, then the activity list. This replaces the year heatmap planned above.
   - `social-safety`: one sheet from the card's three dots, with a reason and a switch to block the person too.

## Revision: notifications (approved 2026-12-30)

The owner asked for a professional notification system, in-app and push. Spec: [SPEC-notifications](SPEC-notifications.md), approved with the recommended answers.

| Module id | Responsibility | Depends on |
| --- | --- | --- |
| `notifications` | (Built 2026-12-31, `V 02.12.00`, direction A "Buzón".) One catalog of every notification; a server inbox (`notifications`, Realtime, drift cache) instead of `SharedPreferences`; `private.notify` as the only way to send, honouring per-category preferences, quiet hours and rate limits; pushes to every device (`push_devices`) in its language; grouped pushes and one Android channel per category; an in-app banner in the foreground; taps that open the exact screen; `NotificationService` split into the `notifications` feature | `supabase-platform` ✓ |

Build order: `ci-speed` ✓ → `kairo-redesign` ✓ → `notifications` ✓ → `activity-log` ✓ → `social-safety` ✓ → `feed` ✓ → `reactions` ✓ → `social-profile` ✓ → `groups` ✓ → … (the rest unchanged; this replaces the order in the Kairo social revision). `reactions` and `groups` send through it.

## Assumptions (correct now or they stand)

1. Existing one-to-one sharing (`shared_tasks`) stays as is; groups do not replace it.
2. A task belongs to at most one goal and at most one group.
3. Group tasks and goals work offline like personal tasks (outbox, last-write-wins). Friends, profile, group membership and settings are read from cache offline; changing them needs the network (that part pauses).
4. Invite links use a Supabase-issued token with an expiry, opened through a universal link / app link on `listerineh.dev` (needs the portfolio to host `apple-app-site-association` and `assetlinks.json`).
5. Google Calendar server API and the `.ics` feed are out of scope for now.
6. Online-only actions that pause offline: sign-in/out, friend requests, invites, nudges, account deletion, group membership changes. Everything else reads from cache and queues writes.

## Decisions on the former open questions

1. Owner and admins change group settings and remove members.
2. When someone leaves a group, everything they created stays with the group.
3. A goal can have a due date; its tasks inherit it by default unless they already have their own date.
4. A group has at most 20 members.
