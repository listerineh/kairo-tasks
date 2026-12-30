# ADR 0007: Spec-driven delivery with a capability map

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12 (V 02.02) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

Kairo 2.2 bundles many capabilities (offline, local database, goals, groups, photos). Building them from loose ideas led to rework and features that drifted from what the owner wanted.

## Decision

- An initiative starts with a capability map ([MAP.md](../specs/groups-goals/MAP.md)): modules with stable ids, dependencies and a build order, approved by the owner.
- Each module gets a spec (objective, acceptance criteria, structure, testing, boundaries, open questions) that the owner approves **before** any code is written.
- Visual work is designed on a canvas first, and the owner picks a direction.
- After building, the spec records its deviations.

## Consequences

- Misunderstandings surface in a short document instead of in code review.
- Specs double as the delivery record; the [roadmap](../product/roadmap.md) links to them.
- A spec costs a round of review even for medium-sized work.
