# Architecture Decision Records

| | |
| --- | --- |
| **Purpose** | Why the architecture is the way it is |
| **Audience** | Engineers and reviewers |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

An ADR records one decision: its context, what was decided and what follows from it. ADRs are not edited after acceptance; a new ADR supersedes an old one and both link to each other.

| ADR | Decision | Status |
| --- | --- | --- |
| [0001](0001-clean-architecture-and-bloc.md) | Clean Architecture, feature-first, with BLoC | Accepted |
| [0002](0002-supabase-backend.md) | Supabase as the backend | Accepted |
| [0003](0003-offline-first-outbox.md) | Offline first with an outbox and last-write-wins | Accepted |
| [0004](0004-drift-local-database.md) | drift (SQLite) for the local store | Accepted |
| [0005](0005-manrope-single-family.md) | Manrope as the single font family | Accepted |
| [0006](0006-private-photo-bucket.md) | Private bucket and signed URLs for task photos | Accepted |
| [0007](0007-spec-driven-delivery.md) | Spec-driven delivery with a capability map | Accepted |
| [0008](0008-conventional-commits-and-changelog.md) | Conventional Commits and the changelog as the version source | Accepted |
| [0009](0009-social-activity-feed.md) | Kairo as a social network: activities, feed and privacy | Accepted |

## Writing a new ADR

Copy an existing ADR, take the next number, and open it in the same pull request as the change it explains. Keep it under a page.
