# Spec: `kairo-loader`

> Module of [MAP.md](MAP.md). Status: approved 2026-12-28, implemented in V 02.02.00.

## Objective

One loader for the whole app, "Ovillo" (chosen on the Kairo 2.0 canvas, board *Loader con Kairo*): Kairo sits, bats a ball of yarn with his paw, the ball rolls away and back, and his head turns to follow it. Every spinner and loading state in the app uses it, so waiting feels like Kairo and not like the platform.

### Acceptance criteria

1. `KairoLoader` lives in `lib/core/widgets/kairo_loader.dart` and has two forms:
   - **Scene** (`KairoLoader()`, default 120 pt): the full Ovillo scene, for screens and sections that are loading.
   - **Inline** (`KairoLoader.inline()`, 20 pt): only the ball of yarn, rolling and bouncing, for buttons, pills and list rows, where a whole cat would be unreadable.
2. The scene reuses the existing calico (`MascotPainter` + `MascotPose`: `paw`, `headTilt`, `pupilX`, `tailAngle`) driven by one looping 1.8 s timeline; the ball is drawn by a small painter of its own. No new image or Lottie dependency.
3. Colors come from `KairoColors`: the yarn is clay (`#C26A3D`) with light strands on light and dark surfaces; on `ink` the inline ball uses `lime`.
4. Reduced motion (`context.motion`): a still frame (paw down, ball beside him); the inline form shows a still ball.
5. Semantics: announced once as "Cargando" / "Loading" (localized), not per frame; the animation is excluded from the semantics tree.
6. Every current loading spot uses it (9 today):
   - Scene: `today_page.dart:105`, `tasks_page.dart:64`, `social_page.dart:74`, `profile_page.dart:126`, `notifications_sheet.dart:121`.
   - Inline: `kairo_button.dart:88` (`loading` state), `sync_status_pill.dart:85`, `add_friend_sheet.dart:75` (search field suffix), `profile_page.dart:314` (deleting account).
7. A test fails if `CupertinoActivityIndicator` or `CircularProgressIndicator` appears under `lib/` outside `kairo_loader.dart`.
8. The ticker stops when the loader is off screen or the app is in the background (`TickerMode`), so it costs nothing while hidden.

## Tech stack

Flutter 3.47, `CustomPainter`, one `AnimationController` per loader. No new packages.

## Commands

```bash
flutter analyze
flutter test
flutter test --update-goldens test/goldens/kairo_loader_golden_test.dart
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

- `lib/core/widgets/kairo_loader.dart`: widget, both forms.
- `lib/core/widgets/kairo_loader_painter.dart`: ball painter and the scene timeline (pure function `ovilloPoseAt(t)` → `MascotPose` + ball offset/rotation).
- `MascotPainter` stays in `features/dashboard/.../mascot/`; the loader imports it, as `core/widgets/priority_badge.dart` already imports from `features`. The batting paw is drawn by the loader's painter, so `MascotPainter` is unchanged.
- Tests: `test/core/widgets/kairo_loader_test.dart`, `test/goldens/kairo_loader_golden_test.dart`.

## Code style

Same as the mascot: plain numbers in the pose, timeline as a pure function so tests sample it at fixed `t`.

```dart
/// Pose of the Ovillo scene at [t] in [0, 1) of one 1.8 s loop.
OvilloFrame ovilloFrameAt(double t) {
  final bat = _window(t, 0.18, 0.46);      // paw goes out and back
  final roll = _window(t, 0.40, 1.0);      // ball rolls away and returns
  return OvilloFrame(
    pose: MascotPose(paw: _bump(bat), headTilt: 0.15 * _bump(roll), pupilX: 0.6 * _bump(roll)),
    ballDx: 18 * _bump(roll),
    ballTurn: 2.6 * _bump(roll),
  );
}
```

## Testing strategy

- Unit: `ovilloFrameAt` at t = 0, 0.3, 0.62 (paw out, ball out, head turned) and loop continuity (t = 0 equals t → 1).
- Widget: reduced motion shows a still frame and no ticker; semantics label present once; `KairoButton(loading: true)` shows the inline loader and ignores taps.
- Golden: scene and inline at a fixed frame, light, dark and 200% text.
- Guard test from criterion 7.

## Boundaries

- Always: run analyze and tests; review goldens; keep the 44 pt touch target on buttons while loading.
- Ask first: adding a dependency (Lottie, Rive); changing `MascotPainter` drawing beyond the move.
- Never: hide content behind the loader when cached data exists (that rule belongs to `offline-first`, but the loader must not encourage it).

## Success criteria

All acceptance criteria pass; no platform spinner left in `lib/`; goldens reviewed; checked on the simulator in light and dark; version `V 02.02.00` in `CHANGELOG.md`.

## Open questions

None. (Where loading should become cached content instead is decided in `SPEC-offline-first.md`.)
