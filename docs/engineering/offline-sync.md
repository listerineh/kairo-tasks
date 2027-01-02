# Offline sync

| | |
| --- | --- |
| **Purpose** | How Kairo works without a connection, and how changes reach the server |
| **Audience** | Engineers touching repositories, data sources or the local database |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

Principle: **the device is the first copy.** Screens render from what is stored on the phone; the network refreshes it. A write is shown at once and sent later. The only actions that need a connection are those that make no sense without one (signing out, searching for people), and they say so inline ("Necesita conexión") instead of failing.

## What works offline

| Area | Offline | How |
| --- | --- | --- |
| Tasks: create, edit, complete, delete, share, "No publicar" | Yes | Task outbox |
| Goals | Yes | Goal outbox |
| Streak | Yes | Earned days are written on the device, sent later |
| Task photos | Yes | Files on the device, then the photo outbox |
| Notifications: read, mark, change settings | Yes | `JsonCache`; marks and settings wait there and are sent later |
| Search, Lista, Algún día | Yes | Reads the cached tasks |
| Profile, friends, requests, friends' calendars | Read only | `JsonCache` (last good copy) |
| The Muro | Read only | First page in `JsonCache`, shown before the network answers; dropped after a block, a report or the end of a friendship |
| Profiles | Read only | First page in `JsonCache`: mine and the last 20 opened, shown before the network answers; dropped with the Muro's. A person who is no longer available is deleted on that answer. My streak comes from the device |
| Groups | Read only | `JsonCache`: my groups, and the last 20 pages opened. A group that is no longer mine is deleted on that answer |
| Reactions | Yes | Reaction outbox; who reacted needs the network |
| Avatars and others' photos already seen | Yes | `cached_network_image` disk cache |
| Edit profile, friend requests, nudges, anything that changes a group, colors, who sees the calendar and the activity, block, report, delete account | No | Disabled with an inline note |

## Building blocks

| Piece | Where | Role |
| --- | --- | --- |
| `guardRemote` | `core/network/guard_remote.dart` | Wraps every Supabase call. Maps failures to `NetworkException` (never reached: offline, lie-fi, 15 s timeout) or `ServerException` (answered with an error, keeps the Postgres code) |
| `Reachability` | `core/network/reachability.dart` | Learns from `guardRemote` whether the server is reachable, so lie-fi counts as offline after one failure |
| `NetworkInfo` | `core/network/network_info.dart` | `connectivity_plus`; coming back online kicks every outbox |
| `JsonCache` | `core/cache/json_cache.dart` | Read-through cache for online-only data, one JSON value per user and key |
| `PendingOp`, `enqueue`, `overlay`, `updateStillWins` | `features/tasks/data/sync/` | Pure outbox rules, shared by tasks and goals |
| Local stores | `*/data/datasources/*_local_store.dart` | Drift tables per feature ([data model](data-model.md#on-the-device-drift-schema-v5)) |
| `SyncStatusPill` | Hoy and tab roots | "Sin conexión · tus cambios se guardan aquí" or "Sincronizando N cambios" |

## Reading

```mermaid
sequenceDiagram
  participant UI as Bloc / Cubit
  participant R as Repository
  participant L as Local store (drift)
  participant S as Supabase
  UI->>R: watch()
  R->>L: read rows + outbox
  R-->>UI: stored rows with waiting changes on top
  R->>S: fetch (guardRemote)
  S-->>R: rows
  R->>L: store rows
  R-->>UI: fresh rows with waiting changes on top
  S-->>R: realtime change
  R->>S: fetch again
```

- The stored copy is shown first, and waiting changes are always laid over server rows (`overlay`).
- A failed refresh keeps what is shown. An error reaches the UI only when nothing is stored and the fetch failed. Even then it is a calm empty state that reloads by itself.

## Writing

1. The repository builds the change: the whole row for a create, the changed columns for an update, or a delete. Ids are created on the device (UUID v4).
2. Under a lock, `enqueue` merges it with a waiting change for the same row. A change made while that row is in flight is appended instead, so it is never lost.
3. The outbox is written to drift, the UI is told, and a sync is kicked.

A completion carries its own time and local day (`completed_at`, `completed_day`), so a task checked offline on Monday counts for Monday even if it is sent on Wednesday. The server accepts them up to 30 days back.

The repository returns `Right` as soon as the change is stored. The user never waits on the network to see their change.

## Sending

Each outbox is sent in order, one change at a time, under the same lock.

| Outcome | Rule |
| --- | --- |
| `NetworkException` | Stop. The change stays first in line and is sent when the connection returns |
| `23505` on create | The server already has it: sent again as an update |
| `23503` | A row it points at is not there yet: tasks flush the goal outbox first; photos retry after 20 s |
| `KG001` | Task joined someone else's goal: the goal is dropped from the task |
| `KP001` | Photo for someone else's task: dropped and logged |
| Other `ServerException` | Dropped and logged; the next fetch shows the server's version |

### Conflicts: last write wins

An update is sent only if it is still the newest. When the server row's `updated_at` is later than the local edit, or the row no longer exists, the local update loses (`updateStillWins`). Creates and deletes always go through. This suits a personal app where the same person edits on two devices; group editing (module `group-tasks`) will revisit it.

## The four outboxes

| Outbox | Table | Order constraint | Notes |
| --- | --- | --- | --- |
| Tasks | `outbox_ops` | Its goal must exist first | Shares travel with the task change |
| Goals | `goal_outbox_ops` | None | Rewritten whole (goals are few) |
| Reactions | `pending_reactions` | None | One row per card with the last choice, so five taps send one change. Laid over the stored page and every new one. Any answer but "no network" ends it: `KR002` means the card is gone |
| Photos | `photo_outbox_ops` | Its task must exist first | Upload = both files, then the row, then the replaced files are removed. Delete = the row, then the files |

Photo uploads read the bytes from the device copy, so a photo taken offline needs no network until it is sent. Both files are kept afterwards as the local cache.

Streak days need no outbox: rows are only added, so `streak_days` marks the unsent ones (`synced`), and the server's days are merged in on refresh. There is nothing to conflict.

Notifications need no outbox either. A mark is an id and the time of what was seen, so a repeat after it stays unread. The settings are one row, sent whole; a choice not sent yet wins over the server's.

## Sign-out and account deletion

Signing out unregisters the phone for pushes and cancels every scheduled notification. It keeps the rows, keyed by user, so the same account opens instantly next time; another account never reads them.

Deleting the account calls the `delete-account` Edge Function, which removes avatar and photo files from Storage before the database cascade. On the device, `ProfileRepositoryImpl.deleteAccount` then clears everything of that account (below).

Since V 02.08.03, deleting the account first removes the user's photo files (`PhotoRepository.forgetLocal`), then calls `AppDatabase.clearUser`, which wipes that user's rows in every table. Other accounts on the same phone keep theirs. If the server refuses the deletion, nothing local is cleared.

## Testing

Outbox rules are pure functions with unit tests. Each repository has tests with an in-memory drift database and a mocked remote. They cover offline writes, reconnect, conflict loss, and the `23503`, `23505`, `KG001` and `KP001` paths. See [testing](testing.md).
