# ADR 0008: Conventional Commits and the changelog as the version source

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-08 (V 01.00) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

Releases go to two stores and a GitHub Release from tags. The version shown in the app, the build number and the release notes must agree.

## Decision

- Commits follow Conventional Commits (`feat(scope): …`, `fix`, `docs`, `chore`…), written in the author's name only, with no bot attribution.
- The latest `CHANGELOG.md` entry, `V xx.yy.zz` (major · feature · change), is the version of record; `pubspec.yaml` mirrors it as `x.y.z+N`.
- A `vX.Y.Z+N` tag on `main` starts both release pipelines.

## Consequences

- Release notes come from the changelog, written as features land.
- Every meaningful change updates the changelog; forgetting it is caught in review ([CONTRIBUTING](../../CONTRIBUTING.md)).
- Build numbers must always increase, or the store upload fails.
