# Spec: `streak`

> Module of [MAP.md](MAP.md). Status: approved 2026-12-30 with the owner's answers (see Decisions); built 2026-12-30 in V 02.10.00 with canvas direction A ("Llama"). The `streak_days` migration was applied to production on 2026-12-30.

## Objective

Make the streak a moment, not a number. Today it is a tile on Hoy, a small dialog when the day's first task is done, and two local notifications (23:00 "close it", 00:00 "lost"). After this module:

- the streak has its **own view**: current and best streak, this week, and a calendar of the month;
- earning the day's streak is a **full-screen celebration**: Kairo reacts, the counter rolls up, apricot confetti, haptics;
- **milestones** (7, 30, 100 and 365 days) get a bigger version of that moment;
- a **gentle evening reminder** keeps it alive.

The look is our own, inspired by how lively Duolingo makes its streak, with none of its flame, characters or screens. The flame we already use (`apricot`, never text) and Kairo the calico carry it.

### Slice 0: design on the canvas (gate)

Before any code, two or three directions on the Kairo 2.0 canvas (published as an artifact, as with *Loader con Kairo*):

- the streak view;
- the daily celebration;
- one milestone.

Each direction is shown in light and dark and at 200% text. **The owner picks one**; the criteria below then follow the chosen direction. Where the directions can differ:

- how the month is drawn (dots vs filled days);
- what Kairo does in the celebration (jump, purr with closed eyes, play with the flame);
- how the counter rolls (odometer vs scale-and-settle).

### Acceptance criteria

1. **Streak view** at `/dashboard/streak`. It opens from the streak tile on Hoy (the tile becomes a button), and opening the counter in the celebration leads there too. It shows:
   - current streak (large, tabular) and best streak;
   - this week: a strip of Mon–Sun with the done days filled, today marked;
   - the month: a calendar grid with done days marked. Swiping or arrows go to earlier months, back to the first month with a completion. A tap on a done day shows how many tasks were completed that day.
   - Kairo's state: happy if today is done, sad from 20:00 when the streak is at risk (reuses the `MascotMoodResolver` rules), calm otherwise.
   - Empty state: no completions yet. Kairo invites you to finish a task, with no zeros screaming.
2. **The streak is stored, not recalculated.** Each earned day is a row in `streak_days`:
   - **Columns:** `user_id`, `day` (the phone's local date), and `earned_at` (the first completion of that day).
   - **Written once, never removed:** the row is written the first time a task is completed that day. Deleting the task later does not remove the day, and neither does unchecking it or editing its date ("lo ganado se queda").
   - **Offline:** written locally first (drift table `streak_days` with a `synced` flag) and sent when the connection returns. Rows are insert-only, so the flag replaces an outbox table.
   - **Backfill:** on the first launch after the update, the days are filled from the completed tasks the device already has, and from the server's rows. This runs once per user and device and inserts only.
   - **Pure functions:** `Streak` keeps them over a set of days: `fromDays` (current), `best`, `week`, `month`. Per-day counts for the calendar come from the tasks still there; the day stays marked even when that count is 0.
3. **Daily celebration** replaces the current dialog with a full-screen moment, triggered as today (`TasksState.streakToCelebrate` on the day's first completion):
   - Kairo reacts;
   - the counter rolls from yesterday's count to today's;
   - confetti in `apricot` with a little `pine`/`lime`;
   - a medium haptic (`HapticsService.celebrated`) at the roll's end.

   It closes on tap, swipe down, or after about 3.6 s (5.2 s for a milestone). "Ver mi racha" opens the view. It is shown once per day, even if the day's only task is unchecked and checked again.
4. **Milestones** at 7, 30, 100 and 365 days: the same moment, bigger (more confetti, a lime ring filling around Kairo, a milestone line such as "¡Una semana entera!" and the next milestone, a second haptic beat; `HapticsService` has no heavy impact on purpose). Milestone days are marked in the month calendar.
5. **Evening reminder**: the existing local notification fires at **23:00** (built at 20:00, moved back to 23:00 by the owner on 2026-12-30, `V 02.10.02`) and says the streak is about to go out. It only fires if today is not done and the streak is ≥ 1. It is a one-shot notification for today: after 23:00 it is not scheduled for tomorrow (this also fixes both notifications landing a day late when rescheduled after the hour). The 00:00 "streak lost" notification stays. Both are already rescheduled on every task change and work offline.
6. **Reduced motion** (`context.motion`): no confetti or roll. The final number shows at once and Kairo appears in his happy pose. Haptics stay.
7. **Accessibility**:
   - the celebration announces "Racha de {n} días" once;
   - the calendar days have labels ("3 de diciembre, 2 tareas completadas");
   - 44 pt touch targets;
   - the view reads at 200% text.
8. **Strings** in es and en, in Kairo's voice (short, warm, no guilt).

## Tech stack

Flutter 3.47, `CustomPainter` for the confetti and flame (no Lottie or Rive), springs from `app_motion.dart`, existing `HapticsService`, `NotificationService`, `MascotPainter`. No new packages.

## Commands

```bash
flutter analyze
flutter test
flutter test --update-goldens test/goldens/streak_page_golden_test.dart test/goldens/streak_celebration_golden_test.dart
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

- `supabase/migrations/2026123000000x_streak_days.sql`: the table described in the Data section below.
- `lib/core/database/app_database.dart`: schema v4 adds `StreakDays` (`userId`, `day` as `yyyy-MM-dd`, `earnedAt`, `synced`, PK user + day); `clearUser` clears it.
- `lib/features/streak/domain/`: `StreakRepository` (`watchDays()`, `recordDay(at)` returning whether the day is new, `backfill(days)`).
- `lib/features/streak/data/`: local store, remote datasource, repository impl (same pattern as goals).
- `lib/features/tasks/domain/streak.dart`: new pure functions (best, week, month).
- `TasksBloc`: holds `streakDays` from `watchDays()`; on every completion it calls `recordDay` and celebrates only when the day is new. `TodaySummary` takes the union of stored days and completion days.
- `lib/features/streak/presentation/pages/streak_page.dart`: the view, from `TasksState` (`streakDays` plus the tasks for per-day counts); no separate cubit, so no new providers.
- `lib/features/streak/presentation/widgets/`: `week_strip.dart`, `streak_month.dart`, `streak_counter.dart` (roll), `streak_celebration.dart` (moved from `dashboard/`, rewritten), `streak_confetti.dart`.
- `lib/app/router/app_router.dart`: `streak` under `/dashboard`.
- `lib/core/services/streak_reminder_times.dart` (pure, tested) and `notification_service.dart`: the reminder hour and copy.
- Tests: `test/features/tasks/domain/streak_test.dart` (extended), `test/features/streak/...`, goldens.

## Data

```sql
create table public.streak_days (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  earned_at timestamptz not null default now(),
  primary key (user_id, day)
);
-- RLS: select and insert own rows only; no update or delete policy, so a day is never taken back.
-- Insert check: day <= (now() at time zone 'utc')::date + 1 (no future days beyond the widest time zone).
```

The app inserts with `on conflict do nothing`; a retry or a second device is harmless. Account deletion removes the rows through the cascade. The migration goes to production only with the owner's OK.

## Code style

Pure domain functions, as `Streak` already is:

```dart
/// The longest run of consecutive days in [days], 0 when empty.
static int best(Iterable<DateTime> days) {
  final sorted = days.map(_day).toSet().toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in sorted) {
    run = prev != null && d == DateTime(prev.year, prev.month, prev.day + 1) ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}
```

Days are built with `DateTime(y, m, d)`, never by adding 24 h, so daylight-saving changes don't break runs.

## Testing strategy

- **Unit (`Streak`):**
  - `best` with gaps, a single day and a run across a month change;
  - `week` from Monday to Sunday;
  - `month` with a leading offset;
  - counts per day;
  - a DST weekend;
  - milestone detection.
- **Repository/store:** `recordDay` twice is one row; unsynced days are sent on reconnect; the backfill inserts only the missing days and runs once; deleting or unchecking a task leaves the day.
- **pgTAP:** a user reads and inserts only their own days; update and delete are denied; a future day beyond +1 is rejected; the cascade on user delete.
- **Bloc:** a stored day is not celebrated again; stored days count after their tasks are gone; load backfills once.
- **Widget:**
  - the Hoy tile opens the view;
  - the celebration shows once per day, closes on tap and after its timeout;
  - the milestone variant at 7;
  - reduced motion shows the final number with no animation;
  - the notification hour is 23:00 (a fake clock on the reminder scheduler).
- **Golden:** the view (empty, mid-streak, with a milestone) and the celebration at a fixed frame, light, dark and 200% text.

## Boundaries

- Always: run analyze and tests, review the goldens, check on the simulator in light and dark, respect reduced motion.
- Ask first: adding a package for animation; applying the migration to production; changing how a day counts.
- Never: copy Duolingo's flame, characters, colors or layout; shame the user in copy ("perdiste todo"); use `apricot` for text.

## Success criteria

- The owner picked a direction on the canvas.
- All acceptance criteria pass, the goldens are reviewed, and the full suite is green.
- Checked on the simulator in light and dark.
- `V 02.10.00` is in `CHANGELOG.md`, and the roadmap and MAP are updated.

## Decisions (owner, 2026-12-30)

1. **History is stored.** `streak_days` keeps every earned day. Deleting or changing a task never takes a day back.
2. **No server push.** The 23:00 warning stays a local notification.
3. **Warning at 23:00** (first decided at 20:00, changed by the owner on 2026-12-30).
4. **Milestones** at 7, 30, 100 and 365.
5. **No freeze or repair.**
6. **Lost streak screen** (added 2026-12-30, `V 02.10.02`, direction A on the canvas): when neither today nor yesterday is earned, opening the app shows "Ups, se apagó la racha" once for the last run, if it lasted two days or more and ended at most a week ago. Full screen on ink, grey flame with smoke, the number rolls down to 0, Kairo sad; "Empezar una nueva" opens a new task and "Ver mi racha" the streak view. Which run was shown is kept per user on the device (`LostStreakSeen`); the 00:00 "streak lost" notification stays.

## Assumptions (correct now or they stand)

- A day counts in the phone's local time zone at the moment of completion. Travelling does not rewrite past days.
- Today's day stays earned even if its only task is unchecked the same day. This matches "lo ganado se queda".
