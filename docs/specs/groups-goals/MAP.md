# Capability Map: Loader, Offline, Grupos, Metas, Sin fecha y Calendario (Kairo 2.2)

> Status: approved 2026-12-28. Module specs (`SPEC-<id>.md` in this folder) are written only after this map is approved.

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
| `kairo-redesign` | Redesign Kairo the cat (added 2026-12-30): keep the chubby, very fluffy calico the owner loves, but give it more personality so it no longer reads as a toy: richer expressions and poses, fur and silhouette with more life, and better animations (idle breathing and blinking, reactions to the user, celebrations, transitions between moods). Designed first on the canvas, the owner picks one; every place the mascot appears uses it. Respects reduced motion | `streak` |
| `someday-visibility` | Undated tasks always reachable: an "Algún día" strip on Hoy (count + top 3 by priority) and a "Todas" view with filters | — |
| `goals` | Personal goals: `goals` table, `tasks.goal_id`, progress bar, goal page, pick a goal in the create sheet | — |
| `today-focus` | Hoy shows only today: "Ver todas" leaves Hoy, Todas becomes Planear → Lista, and a search icon on Hoy searches every task | `someday-visibility` |
| `groups` | Groups, members and roles (owner, admin, member), invite links (deep link), group settings, Grupos section in Juntos | — |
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
