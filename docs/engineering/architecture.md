# Architecture

| | |
| --- | --- |
| **Purpose** | How the app is built: layers, features, state, navigation, realtime |
| **Audience** | Engineers working on the app |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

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
│   └── widgets/              app-level widgets
├── core/
│   ├── cache/                JsonCache (read-through cache for online-only data)
│   ├── database/             AppDatabase (drift), prefs import from 1.x
│   ├── network/              guardRemote, Reachability, NetworkInfo
│   ├── errors/               Failure and exception types
│   ├── services/             haptics, preferences, logger
│   ├── session/              CurrentUser, PeopleChanges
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
│   ├── safety/               report and block: the sheet, the dots, blocked people
│   ├── feed/                 the Muro and each person's profile: cards, pages, "Hay novedades", reactions
│   ├── social/               Amigos: friends, shared tasks, nudges
│   ├── groups/               groups, their people, invitations and links; its section sits in Amigos
│   ├── streak/               stored streak days, streak view, celebration, lost streak
│   ├── focus/                focus rounds and rests
│   ├── notifications/        inbox, banner, settings, push devices, local schedules
│   └── profile/              Yo, the settings, Kairo's page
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

Blocking or reporting changes what the person may see without changing a row they can read, so Realtime says nothing. `SafetyRepositoryImpl` announces it through `PeopleChanges` (`core/session/`): the friends and calendar repositories refetch when they hear it, and `PeopleChangesSync` (in `lib/app/`) reloads tasks and photos.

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

"En foco" uses Realtime Presence on private channels, `focus:<user id>`. `FocusPresenceSync` (in `lib/app/`) shares a running focus round through the `FocusPresence` service, and `FriendsFocusCubit` shows the friends who are focusing, in the Muro and in Amigos. The policies on `realtime.messages` decide who may track and listen ([data model](data-model.md#access-matrix)).

"Hay novedades" uses Realtime Broadcast on a private channel per person, `feed:<user id>`. A trigger on `activities` sends an empty message, and `FeedBloc` listens only while the Muro is on screen; the list changes when the person asks for it. What it may show comes only from `get_feed`.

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
| `/social` | The Muro |
| `/social/friends` | Amigos |
| `/social/person/:id`, `/social/person/:id/photos` | A friend's profile, all their photos |
| `/social/group/:id` | A group |
| `/kairo/g/:code` | The link of a group: opens Amigos with who is in it |
| `/profile`, `/profile/photos` | Yo (my profile), all my photos |
| `/profile/settings`, `/profile/kairo` | Ajustes, Kairo's page |
| `/notifications` | Novedades, the inbox |
| `/profile/notifications` | Notification settings |
| `/focus` | Foco (optional task as `extra`) |
| `/gallery` | Component gallery, debug builds only |

- `/social`, `/social/friends`, `/social/group/…` and `/social/person/…` sit in a `ShellRoute` with `SocialScope`, so they share one `SocialBloc` and one `FriendsFocusCubit`: two would join the same Realtime channels twice.
- `PersonBloc` belongs to one profile on screen. A reaction made there reaches the Muro through `FeedRepository.reacted`, and a profile never opens on top of itself: `openPerson` decides between pushing and changing tab.
- Old links `/tasks` and `/dashboard/tasks?show=` redirect to Planear → Lista.
- **Group links** (`https://listerineh.dev/kairo/g/<code>`) reach `go_router` through Flutter's deep linking: `applinks` in `Runner.entitlements` and a verified intent filter in the Android manifest. `PendingGroupLink` keeps the code, through sign-in if needed, and Amigos takes it once. They also need two files on the domain ([launch checklist](../operations/launch-checklist.md#3-group-links)).
- `GroupsCubit` (my groups) lives in Amigos and `GroupCubit` in each page; both follow `GroupsRepository.changes`. Blocking or reporting someone fetches the groups again (`PeopleChangesSync`).
- Tasks and goals are created and edited in sheets, not routes.
- `main` computes the initial route once. A redirect keeps signed-out users on `/login` and signed-in users away from it.

## Notifications

The `notifications` feature. Every type is in one catalog: `NotificationType` in Dart, `private.notification_types` in SQL, and `push/templates.ts` for the words of a push.

```mermaid
flowchart LR
  T[Triggers] --> N["private.notify"]
  N --> I[(notifications)]
  N -- "topic on, after quiet hours" --> Q[push queue]
  Q --> P[push function] --> D[Every device]
  I -- Realtime --> R[NotificationsRepository] --> C[InboxCubit]
  C --> U["Inbox, bell, icon badge, banner"]
```

| Piece | Role |
| --- | --- |
| `DeviceNotifications` | The only code that touches Firebase Messaging and the local notifications plugin: permission, token, taps, schedules, icon badge, one Android channel per category (`kairo_<category>`) |
| `NotificationSession` | Registers this phone after sign-in (`register_push_device`: token, language, time zone) and forgets it, with everything scheduled, just before sign-out |
| `LocalScheduler` | Every notification the phone schedules itself, behind the `TaskReminders` and `FocusAlarm` ports. It follows the same settings as the server |
| `NotificationsRepository` | Inbox and settings over the device cache; marks and settings wait there until sent |
| `InboxCubit` | The one inbox in memory: the bell, the page, the icon badge and what the banner shows |
| `NotificationDestination`, `NotificationRouter` | Where each type goes, and going there: the task's detail, the friend's profile, the streak |
| `InAppBannerHost` | Shows what arrives while the app is open, over any screen except Focus and the inbox |

- In the foreground a push shows nothing by itself: the inbox row arrives through Realtime and becomes the banner. A streak milestone gets no banner, because the celebration is on screen.
- Payloads carry a type and ids, never text. Titles and bodies are never logged.
- Local notifications are not in the inbox. While today is not earned and the streak is 1 or more: 23:00 "about to lose it" and 00:00:01 "lost" (`streakReminderTimes`).
- Quiet hours delay pushes on the server; on the phone, they move the morning summary and "lost". They never move what the person timed (task reminders, a focus round) nor the 23:00 warning.
- `KairoApp` shows the full-screen celebration when today is earned, and the lost-streak screen once per lost run (`LostStreakSeen`).
- iOS pushes are delivered through APNs; setup in [release](../operations/release.md).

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
