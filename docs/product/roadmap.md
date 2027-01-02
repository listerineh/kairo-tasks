# Roadmap

| | |
| --- | --- |
| **Purpose** | What has shipped, what is built but not released, what comes next and in which order |
| **Audience** | Everyone |
| **Last reviewed** | 2027-01-01, V 02.17.00 |

Work is planned as modules in the [capability map](../specs/groups-goals/MAP.md). Each module gets a spec, which the owner approves before it is built ([ADR 0007](../adr/0007-spec-driven-delivery.md)). Each module that ships is a minor version (`V 02.09.00`, `V 02.10.00`, …). Versions follow the [changelog](../../CHANGELOG.md).

## At a glance

| Stage | What |
| --- | --- |
| Released | 2.0.1 (2026-11-12), as an Android APK on GitHub Releases; not in the App Store or Google Play yet |
| Built, waiting for a release | 2.1 to 2.16 (store readiness, the Kairo 2.2 modules, docs, CI) |
| Next | `social-profile` → `groups` → `group-tasks` → `group-goals`; `calendar-sync` in any slot. See the [capability map](../specs/groups-goals/MAP.md#revision-kairo-social-approved-2026-12-30) and [ADR 0009](../adr/0009-social-activity-feed.md) |
| Last | The first App Store and Google Play release |
| Later | Recap with photos, an admin panel, subtasks, widgets |

## Shipped

| Version | Date | Theme |
| --- | --- | --- |
| 1.x | 2026-08 to 2026-10 | Tasks, calendar, friends, sharing, realtime, push, focus, reminders |
| 2.0 | 2026-11-12 | Kairo 2.0: new design, the calico cat, Hoy / Planear / Juntos / Yo, focus rounds, nudges, offline tasks |

## Built, not yet released

All of these are on `main` or in review, and pass CI. None has been released yet.

| Version | Module | Spec |
| --- | --- | --- |
| 2.1 | Ready for the stores: Sign in with Apple, account deletion, TestFlight pipeline | — |
| 2.2 | Kairo's loader (Ovillo) | [SPEC-kairo-loader](../specs/groups-goals/SPEC-kairo-loader.md) |
| 2.3 | Works offline | [SPEC-offline-first](../specs/groups-goals/SPEC-offline-first.md) |
| 2.4 | SQLite on the device | [SPEC-local-db](../specs/groups-goals/SPEC-local-db.md) |
| 2.5 | Algún día always in sight | [SPEC-someday-visibility](../specs/groups-goals/SPEC-someday-visibility.md) |
| 2.6 | Goals | [SPEC-goals](../specs/groups-goals/SPEC-goals.md) |
| 2.7 | Hoy is only today | [SPEC-today-focus](../specs/groups-goals/SPEC-today-focus.md) |
| 2.8.0 | Complete a task with a photo | [SPEC-task-photos](../specs/groups-goals/SPEC-task-photos.md) |
| 2.8.1 | Documentation handbook | [SPEC-docs](../specs/groups-goals/SPEC-docs.md) |
| 2.8.2 | CI: analyze and test on every pull request | — |
| 2.8.3 | Account deletion clears everything on the phone | — |
| 2.9 | Supabase platform: hardening, scheduled jobs, push queue with retries, "En foco" in Juntos, database tests in CI | [SPEC-supabase-platform](../specs/groups-goals/SPEC-supabase-platform.md) |
| 2.10 | The streak as a moment: stored streak days, its own view, a full-screen celebration, milestones, a 23:00 warning. 2.10.1: faster CI ([SPEC-ci-speed](../specs/groups-goals/SPEC-ci-speed.md)). 2.10.2: the lost-streak screen and quick task actions | [SPEC-streak](../specs/groups-goals/SPEC-streak.md) |
| 2.11 | Kairo redrawn: a silhouette per mood, movement with weight, more cat things, petting | [SPEC-kairo-redesign](../specs/groups-goals/SPEC-kairo-redesign.md) |
| 2.12 | Notifications: a synced inbox, every device in its language, topics and quiet hours that work, an in-app banner, taps that open the exact screen | [SPEC-notifications](../specs/groups-goals/SPEC-notifications.md) |
| 2.13 | Activity log: what each person achieves, who may see it, and "No publicar" | [SPEC-activity-log](../specs/groups-goals/SPEC-activity-log.md) |
| 2.14 | Block and report: two people who do not see each other anywhere, reports with a review, and friends' activity open on the server | [SPEC-social-safety](../specs/groups-goals/SPEC-social-safety.md) |
| 2.15 | The Muro: what friends achieve, one card each; friends and shared tasks move to Amigos | [SPEC-feed](../specs/groups-goals/SPEC-feed.md) |
| 2.16 | Reactions: five of them, offline too, and one notice per card | [SPEC-reactions](../specs/groups-goals/SPEC-reactions.md) |
| 2.17 | Profiles: the streak, the week, the photos and the activity of each person; Yo becomes mine, with the settings behind a gear | [SPEC-social-profile](../specs/groups-goals/SPEC-social-profile.md) |

## Next modules

Each needs its spec approved first. Kairo social is complete; `groups` is next. The [capability map](../specs/groups-goals/MAP.md) has the full build order.

```mermaid
flowchart LR
  P[supabase-platform ✓] --> S[streak ✓]
  S --> R[kairo-redesign ✓]
  P --> N[notifications ✓]
  R -. then .-> N
  P --> G[groups]
  G --> GT[group-tasks]
  GT --> GG[group-goals]
  Goals[goals ✓] --> GG
  C[calendar-sync]
```

| Order | Module | Outcome | Depends on | Version |
| --- | --- | --- | --- | --- |
| 1 | `groups` | Groups of up to 20 people, roles (owner, admin, member), invite by link, group settings, a Grupos section in Amigos | `supabase-platform` ✓ (Presence); adds its invite tokens | — |
| 2 | `group-tasks` | Tasks for the whole group or some members, visibility rules per group (the strictest of group and personal privacy wins), group push | `groups` | — |
| 3 | `group-goals` | Goals owned by a group, progress across members, each member's part | `goals`, `group-tasks` | — |
| any | `calendar-sync` | Kairo tasks in a "Kairo" calendar on the phone (Apple Calendar and Google accounts), one-way, opt-in from Ajustes, ready for two-way later | — | — |

Invite links need the portfolio (`listerineh.dev`) to host `apple-app-site-association` and `assetlinks.json` before `groups` ships.

## Store release (last)

The first TestFlight and Google Play release comes after the modules above, by the owner's decision (2026-12-29). It ships everything built by then. Before tagging it:

| # | Step | Owner | Where |
| --- | --- | --- | --- |
| 0 | ~~Apply the `goals` and `task_photos` migrations to production and deploy `delete-account`~~ Done 2026-12-29 | Engineering | [Migrations](../operations/migrations.md#pending-in-production) |
| 1 | ~~Clear the offline copy fully on account deletion~~ Done in 2.8.3 | Engineering | [Privacy](../security/privacy.md#deletion) |
| 2 | Try photos on a real iPhone: camera permission, offline capture, a friend sees the photo | Owner | [Task photos spec](../specs/groups-goals/SPEC-task-photos.md) |
| 3 | Store leftovers: the terms link (404), localized sign-in strings, Spanish `InfoPlist.strings`, photos in the App Store and Play privacy answers | Engineering + owner | [Store listing](../product/store-listing.md) |
| 4 | Community rules page on listerineh.dev, linked from the report sheet and the stores | Engineering + owner | [Social safety spec](../specs/groups-goals/SPEC-social-safety.md) |
| 5 | The one-time console steps still open (SMTP, demo password, Play upload key and AAB) | Owner | [Launch checklist](../operations/launch-checklist.md) |

Then tag the latest version ([release](../operations/release.md)).

## Later

Ideas with no module or spec yet:

- **Recap ("wrapped"):** a monthly or yearly look back built from completed tasks, streaks and their photos. Builds on `task-photos` and `streak`.
- **Admin panel:** a web panel for the owner with usage and health metrics.
- **Subtasks**, a **home screen widget** and **Live Activities** for focus rounds.
- **Drag a task from Algún día onto a day** in Planear.
- **Two-way calendar sync**, after `calendar-sync`.

## Out of scope for now

Google Calendar server API and an `.ics` feed. Groups do not replace one-to-one sharing, which stays as it is.
