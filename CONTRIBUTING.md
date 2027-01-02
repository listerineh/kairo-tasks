# Contributing to Kairo

Thanks for helping. This guide covers how work is proposed, built and merged. Setup is in [development](docs/engineering/development.md); code conventions are in [AGENTS.md](AGENTS.md).

## Before you start

- **Bugs:** open an issue with steps to reproduce, what you expected and what happened, the app version (Yo → Ajustes → Acerca de) and the device.
- **Features and non-trivial changes:** they start with a spec. Small fixes can go straight to a pull request. Anything that touches several files, the database or the design is first written up as a spec in `docs/specs/` and approved ([ADR 0007](docs/adr/0007-spec-driven-delivery.md)).
- **Security issues** never go in public issues: see [SECURITY.md](SECURITY.md).

## Branches and commits

- Branch from `main`: `feat/<topic>`, `fix/<topic>`, `docs/<topic>`, `chore/<topic>`.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org/): `<type>(<scope>): <description>`, for example `fix(notifications): skip past reminder dates`.
- Each commit is one logical change that builds and passes tests on its own.
- Commit in your own name, with no generated signatures or bot attribution.

## Definition of done

A pull request is ready for review when:

- [ ] `flutter analyze` reports no issues.
- [ ] `flutter test` passes, including the docs link test. CI runs both on every pull request.
- [ ] New behavior has tests: unit or repository tests for logic, and widget tests and goldens for UI ([testing](docs/engineering/testing.md)).
- [ ] Goldens changed by the PR were reviewed in light, dark and 200% text.
- [ ] User-facing strings are in both ARB files.
- [ ] UI follows the [design system](docs/engineering/design-system.md) and uses the shared components.
- [ ] Database changes follow [migrations](docs/operations/migrations.md), with RLS for every new table.
- [ ] New personal data is reflected in [privacy](docs/security/privacy.md) and the privacy manifest.
- [ ] Docs affected by the change are updated, with their **Last reviewed** line.
- [ ] `CHANGELOG.md` has an entry for the change.

## Pull requests

- Title in Conventional Commits form. The description says what changed, why, how it was tested, and links the spec.
- Keep each PR to one concern. Refactors go in their own PR.
- Screenshots or golden diffs for visual changes.
- Review looks at correctness, tests, security (RLS, secrets, data exposure), accessibility, and whether the docs still match the code.

## Releases

Maintainers tag releases; see [release](docs/operations/release.md).

## License

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE).
