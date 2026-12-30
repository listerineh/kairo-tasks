# ADR 0004: drift (SQLite) for the local store

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12 (V 02.04) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

The first offline version kept the task copy and outbox as JSON in `SharedPreferences`. It grew with every feature, offered no schema or migrations, and rewrote whole lists on each change.

## Decision

Use drift on SQLite (`kairo.sqlite`) for every cached table and outbox, keyed by user. Schema versions are exported to `drift_schemas/` and every upgrade is tested with `SchemaVerifier`. Data from 1.x preferences is imported once.

## Consequences

- Typed queries, transactions and tested migrations ([data model](../engineering/data-model.md#on-the-device-drift-schema-v4)).
- One more code generator; `drift_dev` is pinned below 2.32 until `injectable_generator` supports analyzer 10.
- Each new offline feature adds tables and a schema version.
