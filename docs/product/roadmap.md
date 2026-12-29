# Roadmap

| | |
| --- | --- |
| **Purpose** | What has shipped, what is being built, and what is next |
| **Audience** | Everyone |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

Work is planned as modules in the [capability map](../specs/groups-goals/MAP.md). Each module gets a spec, which the owner approves before it is built ([ADR 0007](../adr/0007-spec-driven-delivery.md)). Versions follow the [changelog](../../CHANGELOG.md).

## Shipped

| Version | Theme |
| --- | --- |
| 1.x | Tasks, calendar, friends, sharing, realtime, push, focus, reminders |
| 2.0 | Kairo 2.0: new design, the calico cat, Hoy / Planear / Juntos / Yo, focus rounds, nudges, offline tasks |
| 2.1 | Store readiness: Sign in with Apple, account deletion, TestFlight pipeline |

## Built, not yet released

| Version | Module | Spec |
| --- | --- | --- |
| 2.2 | Kairo's loader | [SPEC-kairo-loader](../specs/groups-goals/SPEC-kairo-loader.md) |
| 2.3 | Works offline | [SPEC-offline-first](../specs/groups-goals/SPEC-offline-first.md) |
| 2.4 | SQLite on the device | [SPEC-local-db](../specs/groups-goals/SPEC-local-db.md) |
| 2.5 | Algún día always in sight | [SPEC-someday-visibility](../specs/groups-goals/SPEC-someday-visibility.md) |
| 2.6 | Goals | [SPEC-goals](../specs/groups-goals/SPEC-goals.md) |
| 2.7 | Hoy is only today | [SPEC-today-focus](../specs/groups-goals/SPEC-today-focus.md) |
| 2.8 | Complete with a photo | [SPEC-task-photos](../specs/groups-goals/SPEC-task-photos.md) |

## Next

| Module | Outcome |
| --- | --- |
| `supabase-platform` | Scheduled jobs, presence, invite tokens and cleanup that later modules use |
| `streak` | The streak becomes a moment: its own view, a celebration and milestones |
| `groups` | Groups with roles and invite links |
| `group-tasks` | Tasks for a whole group or some members, with visibility rules |
| `group-goals` | Goals owned by a group, with progress across members |
| `calendar-sync` | Kairo tasks in the phone's calendar (Apple and Google accounts) |

## Later

- Subtasks, a home screen widget and Live Activities.
- Dragging a task from Algún día onto a day.
- A yearly or monthly recap built from completed tasks and their photos.
