# ADR 0001: Clean Architecture, feature-first, with BLoC

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-08 (V 01.00) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

The app has several features (tasks, calendar, social, focus) that share data and grow independently. Business rules such as offline merging, streaks and the mascot's mood need to be testable without Flutter or Supabase.

## Decision

- Each feature is a folder with `domain/` (pure Dart: entities, repository contracts, use cases), `data/` (implementations, data sources, models) and `presentation/` (pages, widgets, BLoCs/Cubits).
- Dependencies point inward: presentation and data depend on domain, never on each other.
- State is managed with `flutter_bloc`: `Bloc` for event-driven flows, `Cubit` for simple state. Dependencies are wired with `get_it` + `injectable`.
- Repositories return `Either<Failure, T>` (`dartz`) or streams; exceptions stay in the data layer.

## Consequences

- Domain rules are unit-tested without widgets or network, which is why the outbox, goal progress and focus session have pure tests.
- More files per feature than a flat structure; new features follow a known template ([architecture](../engineering/architecture.md#adding-a-feature)).
- Code generation (`build_runner`) is part of the workflow.
