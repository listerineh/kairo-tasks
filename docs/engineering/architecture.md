# Architecture

| | |
| --- | --- |
| **Purpose** | How the app is built: layers, features, state, navigation, realtime |
| **Audience** | Engineers working on the app |
| **Last reviewed** | 2026-12-30, V 02.10.03 |

Kairo is a Flutter app (iOS and Android) on Supabase. Within each feature it follows Clean Architecture, the code is organized by feature, and state lives in BLoC/Cubit. The reasons for these choices are recorded in [ADR 0001](../adr/0001-clean-architecture-and-bloc.md) and [ADR 0002](../adr/0002-supabase-backend.md). Related pages:

- [Data model](data-model.md): tables, buckets, access rules, device schema.
- [Offline sync](offline-sync.md): caches, outboxes, conflicts.
- [Design system](design-system.md): tokens and components.
- [Testing](testing.md).

## System context

```mermaid
flowchart LR
  subgraph Device["Phone (Flutter)"]
    UI["Presentation<br/>pages · widgets · blocs"] --> Domain["Domain<br/>entities · contracts · use cases"]
    Data["Data<br/>repositories · data sources"] --> Domain
    Data --> Drift[("drift / SQLite<br/>cache + outboxes")]
    Data --> Files[("Photo files")]
  end
  Data -- "PostgREST (RLS)" --> PG[("Postgres")]
  Data -- "Realtime" --> RT["Realtime"]
  Data -- "Auth" --> Auth["Auth<br/>email · Google · Apple"]
  Data -- "Storage" --> ST[("avatars · task-photos")]
  Data -- "Functions" --> EF["Edge Functions<br/>push · storage-cleanup · logs · delete-account"]
  PG -- "pg_net triggers" --> EF
  EF --> FCM["Firebase Cloud Messaging"] --> Device
```

## Layers and the dependency rule

| Layer | Contains | May import |
| --- | --- | --- |
| Presentation | Pages, widgets, BLoCs/Cubits | Domain; DI to obtain repositories |
| Domain | Entities, repository contracts, use cases | Pure Dart, `equatable`, `dartz` only |
| Data | Repository implementations, data sources, models | Domain, Supabase, drift, platform packages |

Presentation never imports Data, and Data never imports Presentation. Repositories return `Either<Failure, T>`; exceptions never cross into presentation.

## Code layout

```
lib/
├── main.dart                 bootstrap: env, Supabase, Firebase, DI, initial route
├── app/
│   ├── app.dart              root providers (Auth, Tasks, Goals, Photos) and app-wide listeners
│   ├── di/                   get_it + injectable (injection.config.dart is generated)
│   ├── router/               go_router, StatefulShellRoute, KairoTabBar shell
│   ├── locale/  theme/       locale and theme persistence; tokens, typography, motion
│   ├── gallery/              debug-only component gallery (/gallery)
│   └── widgets/              app-level widgets (NotificationBell)
├── core/
│   ├── cache/                JsonCache (read-through cache for online-only data)
│   ├── database/             AppDatabase (drift), prefs import from 1.x
│   ├── network/              guardRemote, Reachability, NetworkInfo
│   ├── errors/               Failure and exception types
│   ├── services/             notifications, haptics, preferences, logger
│   ├── session/              CurrentUser
│   ├── widgets/              shared components (KairoButton, KairoCard, KairoSheet, …)
│   └── constants/ extensions/ models/ utils/
├── features/
│   ├── auth/                 sign in (email, Google, Apple), session
│   ├── onboarding/           first-launch tour
│   ├── dashboard/            Hoy and Kairo the cat (mascot/)
│   ├── tasks/                tasks, outbox, task form and detail, search
│   ├── goals/                goals with bead progress
│   ├── photos/               complete a task with a photo
│   ├── calendar/             Planear: day, week, month, list
│   ├── social/               Juntos: friends, shared tasks, nudges
│   ├── streak/               stored streak days, streak view, celebration, lost streak
│   ├── focus/                focus rounds and rests
│   ├── notifications/        in-app notification list
│   └── profile/              Yo: profile, settings, Kairo's page
└── l10n/                     ARB files (es is the template)
```

Each feature has `data/`, `domain/` and `presentation/` folders. A feature may use another feature's **presentation** widgets (a task row shows a photo thumbnail) or **domain** entities, never its data layer.

## Data flow

State flows one way: widgets send events (or call Cubit methods), the BLoC asks a use case or repository, and emits a new immutable state that the widgets rebuild from.

```mermaid
flowchart LR
  W[Widget] -- event --> B[BLoC / Cubit]
  B -- calls --> U[Use case] --> R[Repository contract]
  R -. implemented by .-> I[Repository impl]
  I --> L[(Local store)]
  I --> S[(Supabase)]
  I -- "Stream / Either" --> B
  B -- state --> W
```

Repositories are written against the contract in `domain/` and return `Either<Failure, T>`, or a stream for data that changes:

```dart
abstract class GoalRepository {
  Stream<List<Goal>> watchGoals();
  Future<Either<Failure, Goal>> createGoal(GoalDraft draft);
}
```

`GoalRepositoryImpl` emits the stored goals first, then the server's, and queues writes in its outbox ([offline sync](offline-sync.md)).

## Realtime

Repositories subscribe to Supabase Realtime streams on their tables and, on any change, refetch and store the fresh rows (see [offline sync](offline-sync.md#reading)). The published tables are listed in the [data model](data-model.md#realtime).

```mermaid
sequenceDiagram
  participant A as User A
  participant DB as Postgres
  participant RT as Realtime
  participant B as User B
  participant F as push function
  A->>DB: update a shared task
  DB-->>RT: change
  RT-->>B: change event, B refetches and redraws
  DB->>DB: trigger enqueues the push (pgmq)
  DB->>F: kairo-push-drain, every 10 s (pg_net)
  F-->>B: push, when the event is one that notifies
```

"En foco" uses Realtime Presence on private channels, `focus:<user id>`. `FocusPresenceSync` (in `lib/app/`) shares a running focus round through the `FocusPresence` service, and `FriendsFocusCubit` shows the friends who are focusing in Juntos. The policies on `realtime.messages` decide who may track and listen ([data model](data-model.md#access-matrix)).

## Localization

Spanish and English, with Flutter's `flutter_localizations`:

- Strings live in `lib/l10n/app_es.arb` (the template, which also carries placeholder metadata) and `lib/l10n/app_en.arb`
- `flutter gen-l10n` generates `AppLocalizations` into `lib/generated/`
- UI code reads strings through `context.l10n`; no user-facing string is hard-coded
- Spanish (`es`) is the default; the user can switch the language from Yo
- `LocaleService` (in `lib/app/locale/locale_service.dart`) manages and persists the selected `Locale` in `SharedPreferences` under the key `app_locale`
- `KairoApp` wraps the `MaterialApp` in a `ValueListenableBuilder<Locale>` that rebuilds from `LocaleService.instance.locale`
- The language switcher in `ProfilePage` calls `LocaleService.instance.setLocale(...)` and applies the change immediately, without a restart
- Adding a new string requires updating both ARB files and regenerating localizations

## Dependency injection

`get_it` with `injectable`; run `dart run build_runner build --delete-conflicting-outputs` after adding an annotation.

| Kind | Annotation |
| --- | --- |
| Supabase client, database | `@module` providers, `@lazySingleton` |
| Data sources, repositories | `@LazySingleton(as: Contract)` |
| App-wide state (`FocusCubit`) | `@lazySingleton` |
| BLoCs and Cubits | `@injectable` (a new instance per provider) |

Constructor parameters that are not services (clocks, id generators, retry delays) take `@ignoreParam`, so tests can pass fakes.

## Navigation

`go_router` with a `StatefulShellRoute`: four tabs keep their own stacks under the floating `KairoTabBar`, whose ＋ opens the task form.

| Route | Screen |
| --- | --- |
| `/login`, `/onboarding` | Sign in, first-launch tour |
| `/dashboard` | Hoy |
| `/dashboard/search` | Buscar (every task) |
| `/dashboard/goals`, `/dashboard/goals/:id` | Goals, goal page |
| `/dashboard/streak` | Racha |
| `/calendar` | Planear (`?view=` day, week, month or list; `&show=` a list segment) |
| `/social` | Juntos |
| `/profile`, `/profile/kairo` | Yo, Kairo's page |
| `/notifications` | Notification list |
| `/focus` | Foco (optional task as `extra`) |
| `/gallery` | Component gallery, debug builds only |

- Old links `/tasks` and `/dashboard/tasks?show=` redirect to Planear → Lista.
- Tasks and goals are created and edited in sheets, not routes.
- `main` computes the initial route once. A redirect keeps signed-out users on `/login` and signed-in users away from it.

## Notifications

- `NotificationService` is a singleton in `lib/core/services/notification_service.dart`
- FCM token (one per account, the last device that signed in) written to `profiles.fcm_token`, which a trigger moves to `private.push_tokens`; refresh does the same
- Foreground messages are shown as local notifications
- `onMessageOpenedApp` and `getInitialMessage` navigate with the app's router
- Payload `type` values (`friend_request`, `shared_task`, `task_due`, etc.) map to routes (`/social`, `/calendar?view=list`, `/calendar`); a nudge opens `/social`
- iOS: delivered through APNs; setup in [release](../operations/release.md)
- Streak notifications (local, only while today is not earned and the streak is 1 or more): 23:00 "about to lose it" and 00:00:01 "lost". `streakReminderTimes` holds the times; every task change reschedules them
- `KairoApp` shows the full-screen celebration when today is earned, and the lost-streak screen once per lost run (`LostStreakSeen`)
- The `NotificationBell` on Hoy shows the unread badge and opens `/notifications`
- Focus round-end notifications are scheduled locally with `zonedSchedule` (through the `FocusAlarm` port)
- Soft persistent reminders (`scheduleSoftReminder`) are scheduled from `TaskDetailSheet` and cancelled when a new one replaces it

## Focus

`FocusSession` (pure domain) holds four 25-minute rounds, with 5-minute rests and a 15-minute rest after the fourth, plus "+5". It stores the **end timestamp**, so the countdown survives backgrounding. `FocusCubit` is a lazy singleton, so a session keeps running when the user leaves the screen. The round-end alarm sits behind the `FocusAlarm` port.

## Adding a feature

1. `domain/`: entities, the repository contract, use cases when there is logic beyond a call.
2. `data/`: remote data source (every call through `guardRemote`), local store if it works offline, repository implementation.
3. `presentation/`: BLoC or Cubit, pages, widgets built from `core/widgets`.
4. DI annotations, then `dart run build_runner build --delete-conflicting-outputs`.
5. Routes in `app/router/app_router.dart`; strings in both ARB files, then `flutter gen-l10n`.
6. Tests next to each layer, plus goldens for new screens.

Write the spec first for anything non-trivial ([ADR 0007](../adr/0007-spec-driven-delivery.md)), and add the feature to this page, the [data model](data-model.md) and the [changelog](../../CHANGELOG.md).

## Testing

Strategy, golden tests and migration tests are in [testing](testing.md).
