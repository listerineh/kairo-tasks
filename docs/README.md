# Kairo handbook

| | |
| --- | --- |
| **Purpose** | The index of every document, by who needs it |
| **Audience** | Everyone |
| **Last reviewed** | 2026-12-30, V 02.11.00 |

## Start here

| If you want to… | Read |
| --- | --- |
| Understand what Kairo is and does | [Product overview](product/overview.md) |
| Run the app on your machine | [Development](engineering/development.md) |
| Understand how it is built | [Architecture](engineering/architecture.md) |
| Ship a release | [Release](operations/release.md) |
| Review data handling | [Privacy and data protection](security/privacy.md) |

## Product

- [Overview](product/overview.md): who it is for, principles, capabilities.
- [Roadmap](product/roadmap.md): shipped, built, next.
- [Store listing](product/store-listing.md): copy and answers for both stores.

## Engineering

- [Architecture](engineering/architecture.md): layers, code layout, state, navigation, realtime.
- [Data model](engineering/data-model.md): tables, buckets, access matrix, error codes, device schema.
- [Offline sync](engineering/offline-sync.md): caches, outboxes, conflict rules.
- [Design system](engineering/design-system.md): tokens, type, motion, components, Kairo the cat.
- [Development](engineering/development.md): setup, configuration, commands, generated code.
- [Testing](engineering/testing.md): levels, goldens, migration tests, the bar for merging.

## Operations

- [Supabase](operations/supabase.md): standing up a backend, Edge Functions, auth providers.
- [Database migrations](operations/migrations.md): writing, testing, approving, applying, rolling back.
- [Release](operations/release.md): versioning, Android and iOS pipelines, secrets, local installs.
- [Launch checklist](operations/launch-checklist.md): one-time store steps.

## Security

- [Privacy and data protection](security/privacy.md): data inventory, protections, deletion, store declarations.
- [Reporting a vulnerability](../SECURITY.md).

## Decisions and history

- [Architecture Decision Records](adr/README.md).
- [Capability map and specs](specs/groups-goals/MAP.md): every module of the current initiative and its approved spec.
- [Kairo 2.0 redesign plan](history/redesign-plan-2.0.md) (archived).
- [Changelog](../CHANGELOG.md).

## Keeping docs current

A change that alters behavior updates the docs it touches in the same pull request, and bumps their **Last reviewed** line. `test/docs/links_test.dart` fails on any broken relative link or anchor.
