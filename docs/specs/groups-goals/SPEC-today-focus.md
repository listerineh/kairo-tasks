# Spec: Hoy is only today (`today-focus`)

> Status: approved and built, 2026-12-29. Chosen on the canvas board "Hoy sin «Ver todas»": option B (Todas moves into Planear as "Lista") with option A's search icon on Hoy.
> Target: `V 02.07.00`.

## Objective

Hoy ends with a plain "Ver todas las tareas" button. It reads as an afterthought, and it makes Hoy look like a doorway to everything instead of the screen for today.

- **Hoy shows today and nothing else.** Every task, whatever its date, lives in **Planear → Lista**.
- **Finding a task stays one tap away:** a search icon in Hoy's header searches every task.
- This closes the open decision in `docs/history/redesign-plan-2.0.md` §5 ("Does a Todas view still need to exist?"): it exists, inside Planear.

User: the owner and anyone with ADHD who needs Hoy calm. Success: Hoy has no generic link to all tasks, and any task can be found from Hoy in one tap plus typing.

## Acceptance criteria

### Hoy

1. The "Ver todas las tareas" button is gone.
2. **Search icon** in the header, before the notification bell:
   - 44 × 44 pt, same outline capsule as the bell, semantics label "Buscar tareas".
   - It opens **Buscar** (criterion 5).
3. "Algún día · N" opens Planear → Lista on Sin fecha (it used to open Todas).
4. Nothing else on Hoy changes: hero, metrics, Metas, Ahora, Pendientes, Algún día and Hechas (today's done tasks) stay as they are.

### Buscar (from Hoy)

5. A pushed page inside the Hoy tab (`/dashboard/search`), so the tab bar stays and back returns to Hoy.
   - The search field is focused and the keyboard is up when the page opens.
   - It searches title and description, ignoring case and accents, across every task in the list (mine and shared with me). This is the search Todas already has.
   - Results are grouped like Lista: Vencidas, Hoy, Próximas, Sin fecha, Hechas. A group with no results shows no title.
   - With an empty query it shows a short hint ("Busca por título o nota") and no list.
   - Tapping a result opens its detail sheet, the same as everywhere else.
   - It works offline, because it reads the local task list.

### Planear → Lista

6. Planear's segmented control becomes **Día · Semana · Mes · Lista**.
7. **Lista is today's Todas:** the segments Todas · Con fecha · Sin fecha · Hechas as chips, search, the priority filter, pull to refresh, swipe actions and empty states. Only the frame changes: it sits under Planear's header instead of its own large title.
8. The selected view (including Lista) is remembered while the app is open, as Día/Semana/Mes are now.
9. Planear's "Algún día" button opens Lista on Sin fecha, without leaving the tab.

### Routes and links

10. `/calendar?view=list&show=someday|dated|done|all` opens Planear on Lista and that segment.
11. The old `/dashboard/tasks` (and `?show=`) redirects to `/calendar?view=list…`, so existing links and notifications keep working.
12. The Todas page and its route under Hoy are removed once nothing links to it.

### Accessibility and motion

13. The segmented pill slides to Lista with the usual spring, and respects reduced motion.
14. Lista and Buscar scale to 200% text without overflow. The search icon has a label, and results read as "title, priority, date".

## Tech stack

Flutter 3.47, flutter_bloc, go_router (StatefulShellRoute). No new packages, no Supabase changes.

## Commands

```bash
flutter analyze
flutter test
flutter test --update-goldens test/goldens
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

- `lib/features/tasks/presentation/widgets/task_list_view.dart`: Todas' body (chips, search, filter, sections) taken out of `TasksPage` into a widget without its own scaffold, used by Lista and Buscar.
- `lib/features/tasks/presentation/pages/task_search_page.dart`: Buscar.
- `lib/features/calendar/presentation/`: a presentation-only `PlanView { day, week, month, list }`. `CalendarViewType` and the date-range logic stay untouched.
- `lib/features/dashboard/presentation/pages/today_page.dart`: search icon, button removed, new Algún día link.
- `lib/app/router/`: the search route, the redirect, and Todas removed.

## Code style

Same as the rest: shared components (`KairoSegmentedControl`, `KairoChip`, `GroupedSection`, `EmptyState`), `context.l10n`, `context.motion`. No new colors.

## Testing strategy

- Widget tests:
  - Hoy shows the search icon and no "Ver todas" button.
  - Algún día opens Lista on Sin fecha.
  - Buscar focuses the field, finds by accent-free text and hides empty groups.
  - Lista keeps Todas' tests (segments, search, empty states).
  - The `/dashboard/tasks?show=someday` redirect lands on Lista.
- Goldens (light, dark, 200%): Planear on Lista, Buscar with results, Hoy's header.
- The existing Todas tests move to `TaskListView`.

## Boundaries

- **Always:** keep Todas' behavior identical inside Lista; run analyze and tests before each commit.
- **Ask first:** removing any filter, changing Hoy's other sections.
- **Never:** touch Supabase, change the calendar's date logic.

## Success criteria

- Hoy has no "Ver todas" button; the search icon opens Buscar.
- Planear has Lista with everything Todas had.
- Old links land on Lista.
- Analyze clean, tests green, goldens reviewed; `V 02.07.00` in the changelog.

## Open questions

1. **Should Buscar also find goals** (and open the goal page)? Default: no, tasks only for now.
2. **Remember Planear's view across launches?** Default: no, only while the app is open, like today.
3. **Keep the search field inside Lista too?** Default: yes. Lista keeps its own search, and Buscar is the shortcut from Hoy.

## Deviations (as built)

- The search icon is a plain icon button, the same as the notification bell next to it, instead of an outline capsule.
- Lista's priority filter moved from the navigation bar to the end of the search row, because Lista has no navigation bar of its own.
- A link to Lista carries a nonce in the route's `extra`, so tapping "Algún día" again switches back to Sin fecha even when Lista is already open.
