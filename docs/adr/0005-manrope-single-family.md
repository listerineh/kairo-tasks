# ADR 0005: Manrope as the single font family

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-10 (V 02.00) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

1.x used platform fonts and two display families, so iOS and Android looked different and golden tests depended on the machine.

## Decision

Bundle Manrope (OFL, weights 400–800) and use it for every text style on both platforms, through `KairoTypography`.

## Consequences

- Identical rendering on iOS and Android, and deterministic goldens (the test suite loads the same font).
- A few hundred KB of font assets in the app.
- Type scale and tracking are defined once ([design system](../engineering/design-system.md)).
