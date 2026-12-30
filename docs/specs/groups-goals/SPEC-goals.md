# Spec: goals (Metas personales)

> Module `goals` of the [capability map](MAP.md). No dependencies; `group-goals` builds on it later. Status: approved 2026-12-29 (UI designed on the canvas first; open questions 2 and 3 keep the spec's defaults until the canvas review).

## Objective

A **meta** (goal) groups tasks toward one result ("Mudarme", "Aprender griego A1") and shows how far along it is.

The owner's decisions (MAP, 2026-12-28):

- A goal holds tasks and shows a progress bar.
- It can have a due date, which its tasks inherit unless they already have one.
- A task belongs to at most one goal.

This module covers **personal** goals. Group goals come in `group-goals`, so the schema leaves room for them without building them.

For the user, success means:

1. Create a goal in a few seconds, add new or existing tasks to it, and see its progress everywhere it shows.
2. A goal with a date gives that date to its undated tasks without extra work.
3. Finishing the last task of a goal feels like an achievement.
4. It works offline like tasks do.

## Acceptance criteria

### Data (Supabase)

1. **New table `public.goals`:**
   - Columns: `id uuid pk`, `owner_id uuid → profiles on delete cascade`, `title text not null` (1–80 chars), `description text`, `due_date date null`, `tone text` (one of the five calendar tones, default `sage`), `completed_at timestamptz null`, `archived_at timestamptz null`, `created_at`, `updated_at` (trigger).
   - Index on `(owner_id, archived_at)`.
2. **`tasks.goal_id uuid null references goals(id) on delete set null`**, with an index. Deleting a goal keeps its tasks.
3. **RLS:**
   - Only the owner can select, insert, update or delete their goals.
   - A task's `goal_id` may only point to a goal of the task's owner: a check trigger raises `KG001` otherwise.
   - A friend who sees a shared task does not see its goal.
4. **No server-side progress:** progress is computed on the device from the tasks it already has, so it stays offline and cheap. `completed_at` is set by the app when the last task is done, and cleared if a task reopens.
5. **The migration (`2026122900000x_goals.sql`) is written and tested locally.** It is applied to production (`kairo-db`) only with the owner's explicit OK, in its own step.

### Device (drift, schema v2)

6. **`cached_goals` table** (same shape as `cached_tasks`: indexed columns plus the full row as JSON) and an **`entity` column on `outbox_ops`** (`task` | `goal`, default `task`). Migration v1 → v2 is tested with drift's `SchemaVerifier`; v1 is exported in `drift_schemas/` first.
7. **Goals work offline:**
   - Create, edit, archive and delete go through the outbox with last-write-wins on `updated_at`, the same rules as tasks.
   - A task created offline inside an offline goal syncs after its goal: the outbox replays in order.

### Domain and state

8. **`Goal` entity** and a **`GoalProgress` value** (done, total, ratio, `isComplete`), computed by a pure function from the goal and the task list.
9. **`GoalsRepository`** (interface in domain, Supabase plus drift implementation in data) and a **`GoalsBloc`** that watches goals and recombines them with `TasksBloc`'s tasks for progress.
10. **Due-date inheritance** (pure function, tested):
    - When a task joins a goal with a due date and the task has none, it gets the goal's date, with no time.
    - When the goal's date changes, tasks that had no date or still had the old goal date move to the new one; tasks with a date of their own keep it.
    - Removing the date from a goal leaves its tasks' dates alone.

### UI

11. **Create or edit a goal** (`KairoSheet`): title, optional note, optional due date (the same quick dates plus picker as tasks), tone (five chips).
12. **Goal page** (`/goals/:id`):
    - Header with the title, due date ("en 12 días", or overdue in `destructive`) and a big progress bar with "4 de 7".
    - The goal's tasks grouped like Todas (pending first, done folded).
    - "Añadir tarea" opens the task form with the goal preset. "Añadir existentes" opens a picker of my unfinished tasks that have no goal.
    - Edit, archive and delete in the menu. Delete asks first and says the tasks stay.
13. **Goals list** (`/goals`): active goals as cards (tone dot, title, progress bar, "4 de 7 · vence el 30 ene"), then "Logradas" and "Archivadas" folded. Empty state with Kairo and "Crear meta".
14. **Where goals show:**
    - On **Hoy**, a "Metas" row of up to 3 small cards (active, nearest due date first), below the metrics. Tapping one opens it, and "Ver todas" opens the list. Hidden when there are no active goals.
    - In **Yo**, a "Metas" entry that opens the list.
15. **Task form:** a new "Meta" row (after Prioridad) to pick a goal or none. Picking a goal with a date fills an empty date and says so ("Toma la fecha de la meta"). A task row shows a small goal chip (tone dot and title) in Todas and on the goal page, not on Hoy, to keep it calm.
16. **Achievement:** when the last task of a goal is completed, show a goal-complete moment with Kairo happy, the bar filling to 100%, a medium haptic and "¡Meta lograda!". It follows `context.motion`. The goal moves to "Logradas".
17. **Accessibility:** every progress bar has a semantics value ("4 de 7 tareas"), the tone is never the only cue (title always shows), targets are 44 pt and text scales to 200%.

## Tech stack

Existing: Supabase, drift (schema v2), flutter_bloc, get_it/injectable, go_router, `core/widgets`. No new packages.

## Commands

```bash
dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/
dart run drift_dev schema generate drift_schemas/ test/core/database/generated/
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n && flutter analyze && flutter test
flutter test --update-goldens test/goldens
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

```
supabase/migrations/2026122900000x_goals.sql
lib/features/goals/
  domain/entities/goal.dart, domain/goal_progress.dart, domain/goal_dates.dart
  domain/repositories/goals_repository.dart
  data/models/goal_model.dart, data/datasources/goal_*_datasource.dart
  data/repositories/goals_repository_impl.dart
  presentation/bloc/goals_bloc.dart
  presentation/pages/goals_page.dart, goal_page.dart
  presentation/widgets/goal_card.dart, goal_form_sheet.dart, goal_picker.dart, goal_complete.dart
lib/core/database/app_database.dart     → cached_goals, outbox entity, schema v2
lib/features/tasks/...                  → goal_id in entity/model/draft, Meta row, goal chip
lib/features/dashboard/...              → Metas row on Hoy
drift_schemas/                          → exported v1 and v2
```

## Code style

```dart
/// Progress of [goal] over [tasks]: only tasks whose goalId is goal.id count.
GoalProgress progressOf(Goal goal, Iterable<TaskEntity> tasks) { ... }

/// The due date a task should get when it joins [goal], or null to keep its own.
DateTime? inheritedDue(Goal goal, TaskEntity task) =>
    task.dueDate == null && task.startDate == null ? goal.dueDate : null;
```

## Testing strategy

- **Unit:**
  - `progressOf` and `inheritedDue`.
  - Re-dating when the goal's date changes.
  - `Goal` JSON round-trip.
  - The outbox replaying goal before task.
- **Repository:** `GoalsRepositoryImpl` with a fake remote and an in-memory drift database (offline create, then sync).
- **Bloc:** `GoalsBloc` (load, create, progress recomputed when tasks change, completion detected once).
- **Drift migration:** v1 → v2 with `SchemaVerifier`.
- **SQL:** run the migration against a local or branch database. RLS checks: another user can't read a goal, and the `KG001` trigger rejects a foreign goal.
- **Widget:**
  - Goal form validation.
  - Goal page add and remove.
  - Meta row in the task form, including the date fill.
  - Metas row on Hoy hidden or shown.
- **Goldens:** goal card, goal page and the Metas row on Hoy (light, dark, largeText).

## Boundaries

- **Always:**
  - Keep tasks working without goals.
  - Never delete tasks with a goal.
  - Keep progress on the device.
- **Ask first:**
  - Applying the migration to production.
  - Adding goal push notifications.
  - Anything that makes a goal visible to friends (that is `group-goals`).
- **Never:**
  - Change `shared_tasks` or friends' visibility rules.
  - Write to the owner's real tasks during checks.

## Success criteria

- Analyze is clean, tests are green and goldens are reviewed.
- The migration is applied to production with the owner's OK and RLS is checked there.
- On the simulator, a goal is created, gets tasks, and its progress moves, also offline.
- `V 02.06.00` in `CHANGELOG.md`.

## Open questions

1. **Design first on the canvas?** The goal card, the goal page and the Metas row on Hoy are new screens. I suggest one canvas board (two or three options for the card and the Hoy row) before building the UI, like the loader. The data layer can start meanwhile.
2. **Manual "lograda":** should a goal also be markable as achieved by hand, with tasks still open? The spec only completes it automatically.
3. **Goal chip on Hoy rows:** the spec keeps Hoy rows clean, with no goal chip. OK?

## Deviations (as built, V 02.06.00)

- **Progress style:** beads, one per task ("Cuentas", chosen on the canvas), instead of a bar. Past 30 tasks the beads become a bar in the goal's tone.
- **Device storage:** goals have their own `cached_goals` and `goal_outbox_ops` tables in schema v2, instead of an `entity` column on `outbox_ops`. The task and goal outboxes stay independent.
- **Ordering offline:** a task that points at a goal created offline retries on a foreign-key error (`23503`) after 2 s and 6 s, then sends without the goal. `KG001` drops the goal at once. Both are logged as `tasks.sync.goalDropped`.
- **Routes:** `/dashboard/goals` and `/dashboard/goals/:id`, inside the Hoy tab, so the tab bar stays and back returns to Hoy. Yo links to the same list.
- **Task form:** the "Meta" row is a reveal chip like Prioridad and Con alguien, shown only when there are active goals.
- **Deferred:** the goal chip on task rows in Todas and on the goal page.
