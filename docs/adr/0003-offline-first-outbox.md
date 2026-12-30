# ADR 0003: Offline first with an outbox and last-write-wins

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-10 (V 02.00) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

People use Kairo on the subway, in elevators and on flaky Wi-Fi. A task app that spins or fails while offline loses trust. Edits come mostly from one person on one or two devices.

## Decision

- Every screen renders from data stored on the device, then refreshes from the network.
- Writes go into a per-feature outbox and are shown at once; they are sent in order when the server is reachable.
- Ids are generated on the device (UUID v4), so offline creates keep their identity.
- Conflicts resolve by last-write-wins on `updated_at`.
- Online-only actions (profile edits, friend requests) are disabled inline rather than queued.

## Consequences

- The app is usable with no connection; see [offline sync](../engineering/offline-sync.md).
- Each feature that writes offline needs an outbox, order rules (goal before task, task before photo) and tests for its error codes.
- Last-write-wins can drop a concurrent edit; acceptable for personal use, revisited for groups (`group-tasks`).
