# Spec: someday-visibility (undated tasks always in sight)

> Module `someday-visibility` of the [capability map](MAP.md). No dependencies. Status: approved 2026-12-29 and implemented.

## Objective

A task without a date tends to disappear today:

- Hoy shows only today and overdue.
- The undated tasks live behind a button in Planear ("Algún día" sheet) and at the bottom of "Ver todas las tareas".

The owner wants to see them all the time, plus a better general view of every task.

For the user, success means:

1. Hoy always shows how many undated tasks wait and the most important ones, with one tap to give one a day.
2. "Todas" is a real view: filter by when (con fecha, sin fecha, hechas), by priority, and by text, from Hoy and from Planear.
3. Giving an undated task a day takes one gesture, not opening the form.

## Acceptance criteria

1. **"Algún día" card on Hoy**, below Pendientes, above Hechas:
   - Header "Algún día · N" with a chevron that opens Todas filtered to Sin fecha.
   - Up to 3 rows: my unfinished undated tasks sorted by priority (urgent first), then the oldest created first.
   - Each row has its priority dot and label (never color alone) and a trailing "Darle un día" button.
   - Hidden when N = 0. Shared tasks from others are excluded, as in Planear today.
2. **"Darle un día"** opens a small menu: Hoy, Mañana, Este fin de semana (`QuickDate`), and "Elegir fecha…" (the date picker the form already uses).
   - Picking an option sets `dueDate` with no time and keeps everything else.
   - It goes through the existing `TaskEdited` path, so it works offline (outbox).
   - Feedback: the row slides out, a light haptic plays, and a snackbar offers "Deshacer" (the existing undo).
3. **Swipe on an undated row** (on Hoy and in Todas) gives the same "Darle un día" action next to the existing ones. Changed in `V 02.10.02`: swipe left shows only Editar and Eliminar; "Darle un día" lives in the task detail's buttons and the long-press menu.
4. **Kairo's suggestion** when nothing is pending today but undated tasks exist: "Hoy está libre. ¿Le das un día a '<título>'?" Tapping it opens "Darle un día" for that task. `MascotMoodResolver` stays as is; only the suggestion text changes.
5. **Todas view** (`/dashboard/tasks`, already linked from Hoy as "Ver todas las tareas"):
   - Segmented control on top: **Todas · Con fecha · Sin fecha · Hechas**, with the sliding `KairoSegmentedControl`.
   - The priority filter stays in the navigation bar.
   - **Search field** (pull down to reveal, as on iOS) filters by title and description, case- and accent-insensitive.
   - Sections stay as today (vencidas, hoy, próximas, sin fecha, hechas), limited to the segment.
   - Empty states per segment with Kairo, plus "Sin resultados para '<texto>'".
   - The open segment and filter come from the route (`?show=someday`), so Hoy and Planear can deep-link.
6. **Planear:** the "Algún día" button opens Todas on Sin fecha instead of the separate sheet, and the old `_SomedaySheet` is removed: one place for undated tasks.
7. **State:** filtering lives in a small pure function (`filterTasks(tasks, segment, priority, query, now)`) in `features/tasks/domain`, tested on its own. `TasksBloc` keeps the priority filter. The segment and query live in a `TasksViewCubit` scoped to the page.
8. **Accessibility:**
   - Every new control has a label.
   - "Darle un día" is reachable without swiping (the button, plus swipe actions exposed as semantics actions, as today).
   - 44 pt targets.
   - Text scales to 200% without clipping; check the card in the largeText golden.
9. **Motion:**
   - The card rises in Hoy's entrance cascade.
   - Rows leave with the existing slide-out.
   - The segment pill slides.
   - Everything respects `context.motion.reduced`.

## Tech stack

Nothing new: flutter_bloc, the existing `core/widgets` (`KairoCard`, `GroupedSection`, `KairoSegmentedControl`, `KairoSheet`, `SwipeActions`), `quick_dates.dart` and go_router query parameters.

## Commands

```bash
flutter gen-l10n
flutter analyze
flutter test
flutter test --update-goldens test/goldens
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

```
lib/features/tasks/domain/task_filter.dart                  → TasksSegment + filterTasks (pure)
lib/features/tasks/presentation/cubit/tasks_view_cubit.dart → segment + query for the Todas page
lib/features/tasks/presentation/widgets/give_a_day_menu.dart → "Darle un día" menu
lib/features/tasks/presentation/pages/tasks_page.dart       → segmented control, search, empty states
lib/features/dashboard/presentation/widgets/someday_card.dart → card on Hoy
lib/features/dashboard/domain/today_summary.dart            → someday list + suggestion
lib/features/calendar/presentation/pages/calendar_page.dart → button opens Todas, sheet removed
lib/app/router/app_router.dart                              → ?show= on /dashboard/tasks
```

## Code style

```dart
enum TasksSegment { all, dated, someday, done }

/// The tasks the Todas page shows: [segment], then [priority], then [query]
/// (title or description, ignoring case and accents).
List<TaskEntity> filterTasks(
  Iterable<TaskEntity> tasks, {
  required TasksSegment segment,
  required DateTime now,
  TaskPriority? priority,
  String query = '',
}) { ... }
```

## Testing strategy

- **Unit:**
  - `filterTasks`: each segment, priority, query with accents and case, and the combination.
  - `TodaySummary`: the someday list, order and cap of 3, and the new suggestion.
  - `TasksViewCubit`.
- **Widget:**
  - Someday card: hidden at 0, shows 3, "Darle un día" sets the date through `TaskEdited`, undo works.
  - Todas: switching segments, search, empty states, deep link `?show=someday`.
  - Planear button navigates to Todas.
- **Goldens:**
  - Hoy with the card (light, dark, largeText).
  - Todas on Sin fecha.
  - Todas with an empty search.

## Boundaries

- **Always:**
  - Reuse the existing task edit/undo path and `QuickDate`.
  - Priority is always a dot plus a label.
- **Ask first:**
  - New server fields (for example a "someday" flag separate from "no date").
  - Changing how Hoy decides what is pending.
- **Never:**
  - Touch the database or Supabase.
  - Hide a user's tasks from the Todas view.

## Success criteria

Analyze is clean, tests are green, goldens are reviewed. On the simulator, an undated task is visible on Hoy, gets a day in two taps, and can be found in Todas by search. `V 02.05.00` in `CHANGELOG.md`.

## Deviations (implementation)

- **Search is always visible** under the segments instead of revealed by pulling down: the page already uses pull to refresh, and the two gestures would collide.
- **"Darle un día" on a row is a round icon button** (calendar with a plus) with the full label in semantics and a tooltip, so rows don't squeeze at 200% text.
- **Open questions settled by default:** the three rows go by priority, then oldest first, and Hechas shows every completed task, newest first.
- **Simulator check was read-only:** the card, Kairo's suggestion and the deep link into Sin fecha were checked with real data, but "Darle un día" was not tapped there, to avoid changing a real task. Widget tests cover that path.

## Open questions

1. **Order of the 3 rows:** by priority, then oldest first. Should it be oldest first instead, to surface what has waited longest?
2. **Hechas in Todas:** show every completed task, or only the last 30 days? The spec shows all, newest first.
