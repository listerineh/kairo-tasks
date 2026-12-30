# Spec: `ci-speed`

> Module of [MAP.md](MAP.md) (Kairo social revision). Status: approved 2026-12-30, built in V 02.10.01. Revised the same day: goldens moved to Linux after the first measurement (see Results).

## Objective

Pull requests wait too long for CI. Measured on 2026-12-30 with `gh run list` over the last runs:

| What | Time |
| --- | --- |
| Whole CI run, wall clock | 5 to 15 min (11 and 15 min on the last two) |
| `analyze-and-test` job on `macos-latest` | 6.7 min |
| Of that: Setup Flutter / cache save after the job | 89 s / 52 s |
| Of that: `build_runner` / `flutter test` | 43 s / 170 s |
| `database` job on Linux | 1.7 min (94 s starting Supabase) |
| Release Android / iOS | about 6 min / 11 to 13 min |

The gap between the job time and the run time comes from waiting for a macOS runner, which GitHub has fewer of. The fix is to put most of the work on Linux, run each job only when its files change, and cache what does not change.

**Success:**

- A pull request that changes app logic only is green in **4 min or less** of wall clock.
- A pull request that changes screens (goldens run) is green in **7 min or less**.
- A docs-only pull request is green in **1 min or less**.
- A push to `main` still runs everything.
- A broken golden, a failing test, an analyzer issue or a failing pgTAP test still fails the check, as today.

## Decisions

1. **Linux for analyze and unit/widget tests.** A new `flutter` job on `ubuntu-latest` runs code generation, `flutter analyze` and `flutter test` over every folder except `test/goldens/`. All 15 golden test files already live in `test/goldens/`, so the split is by folder, with no test tags.
2. **macOS only for goldens, only when the UI can change.** The `goldens` job keeps `macos-latest` (the PNGs are recorded there) and runs `flutter test test/goldens`. On pull requests it runs only if the change touches `lib/**/presentation/**`, `lib/core/widgets/**`, `lib/app/theme/**`, `assets/**`, `lib/l10n/**`, `test/goldens/**`, `test/helpers/**` or `pubspec.*`. On `main` it always runs.
3. **Path filters at job level, not workflow level.** A first `changes` job (`dorny/paths-filter`, pinned to a commit SHA) decides which jobs run. Skipped jobs report "skipped", which satisfies required checks, while a workflow-level `paths` filter would leave them pending forever.
   - `flutter`: `lib/**`, `test/**`, `pubspec.*`, `analysis_options.yaml`, `l10n.yaml`, `assets/**`, `build.yaml`, `drift_schemas/**`, `docs/**` (the docs link test lives in `test/docs/`).
   - `database`: `supabase/**`.
   - Docs-only changes run only the docs link test, on Linux.
4. **Caches.**
   - Flutter SDK and pub cache through `subosito/flutter-action` (`cache: true`, plus `pub-cache-key` on `pubspec.lock`).
   - `build_runner` outputs: `.dart_tool/build` cached on the hash of `pubspec.lock`, `build.yaml` and the annotated sources, so an unchanged tree skips most generation.
   - ~~The Supabase Docker images~~: dropped while building. Saving and loading about 3 GB of images with `docker save` is usually slower than pulling them on a GitHub runner, and the `database` job now runs only when `supabase/` changes, so its 94 s no longer touch most pull requests.
5. **Sharding only if it pays.** Built as one job. If the first runs show `flutter test` on Linux above 2 min, split it into 2 shards (`--total-shards 2 --shard-index`); each shard pays the setup again.
6. **One required check.** A final `ci-ok` job needs every job above and fails if any failed (skipped counts as passed). Branch protection then needs only `ci-ok`, so adding or renaming jobs never breaks the protection again.
7. **Release pipelines, second.** Android: cache Gradle (`actions/setup-java` with `cache: gradle`). iOS: cache CocoaPods (`ios/Pods` on `Podfile.lock`). Both reuse the pub cache. They run only on tags, so they come after the CI work and get the same before/after measurement.
8. **Concurrency stays:** a new push to a pull request cancels the older run.

## Results (2026-12-30)

| Run | Wall clock | Notes |
| --- | --- | --- |
| Old pipeline (PR 25) | 7.9 min | one macOS job, 454 s |
| New pipeline, goldens on macOS (PR 26, first run) | 13.8 min | the `goldens` job waited 632 s for a macOS runner |
| New pipeline, goldens on Linux (PR 26) | **3.5 min** | every job ran (the workflow changed): `flutter` 137 s, `goldens` 88 s, `database` 97 s, all in parallel |

The macOS queue was the bottleneck, so the follow-up in Open questions was taken at once: the 138 goldens were recorded again on Linux by the new `update-goldens` workflow (reviewed before committing), the `goldens` job moved to `ubuntu-latest`, and `goldenTest` skips them off Linux. Decision 2 and assumption 1 below are superseded.

## Assumptions

1. ~~Goldens stay recorded on macOS.~~ Superseded: they are recorded on Linux (see Results).
2. Generated code stays out of git, as today.
3. GitHub-hosted runners only; no self-hosted runner and no paid larger runners.
4. The owner updates branch protection to require `ci-ok` (a repository setting only the owner can change).

## Commands

```bash
# Locally, what the flutter job runs
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test test/app test/core test/docs test/features test/helpers

# What the goldens job runs
flutter test test/goldens

# Lint the workflow
actionlint .github/workflows/ci.yml

# Measure before and after
gh run list --workflow CI --limit 20 --json conclusion,createdAt,updatedAt,event
```

## Project structure

- `.github/workflows/ci.yml`: jobs `changes`, `flutter`, `goldens`, `database`, `ci-ok`.
- `.github/workflows/release.yml`, `release_ios.yml`: the caches from decision 7.
- `docs/engineering/testing.md`: the "CI" section (which job runs what, when goldens run).
- `docs/operations/release.md`: the required check is now `ci-ok`.
- `CHANGELOG.md`: a `V 02.10.01` entry (CI only, the app does not change).

## Testing strategy

- `actionlint` on every workflow file.
- Proof pull requests on a scratch branch, each closed after it is measured:
  1. a logic-only change: `flutter` runs, `goldens` and `database` are skipped, `ci-ok` is green;
  2. a deliberate golden break in a widget: `goldens` runs and fails, `ci-ok` is red;
  3. a docs-only change: only the link test runs;
  4. a migration-only change: only `database` runs.
- Timings from `gh run list`, before and after, written in the pull request description.

## Boundaries

- **Always:** pin third-party actions to a commit SHA; keep `permissions: contents: read`; keep the same Flutter version as the release workflows.
- **Ask first:** changing branch protection (the owner does it); adding a paid runner; any change to release signing or secrets.
- **Never:** skip goldens on `main`; weaken the golden tolerance to make Linux pass; put secrets in CI logs.

## Open questions

None. The macOS follow-up was done (see Results).
