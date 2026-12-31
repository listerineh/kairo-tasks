# Spec: `notifications`

> Module of [MAP.md](MAP.md). Status: approved 2026-12-30 with the recommended answers (see Decisions). Designed on the canvas first (inbox, in-app banner, settings); the owner picks a direction before any code.

## Objective

Make in-app and push notifications a professional system: one catalog of every notification, delivered to every device of the person, in their language, respecting what they turned off and when they sleep, grouped instead of piled up, with an inbox that survives a reinstall and taps that open the right screen. The social modules (`feed`, `reactions`, `groups`) add many new notifications; they must plug into this system instead of adding more triggers with hard-coded text.

## What exists today (reviewed 2026-12-30, `V 02.10.02`)

| Area | Today | Problem |
| --- | --- | --- |
| Devices | One token per account, in `private.push_tokens` since `V 02.10.03`; the app still writes it through `profiles.fcm_token` | Only the last device that signed in gets pushes; signing in on a tablet silences the phone |
| Copy | Title and body written in Spanish inside SQL triggers (`fcm_friendship_inserted`, `fcm_shared_task_inserted`); only nudges follow `profiles.language` | English users get most pushes in Spanish; changing a word needs a migration |
| Preferences | "Actividad de amigos" and "Tareas compartidas" switches saved in `SharedPreferences` | Nothing reads them: the server sends every push and the app shows it. The switches do nothing |
| Inbox | `NotificationStore` keeps the list in `SharedPreferences`, only for pushes seen while the app ran or was opened from one | Lost on reinstall or a new phone; pushes dismissed from the lock screen never reach it; no sync between devices |
| Foreground | A push in the foreground becomes a system notification | Interrupts the person while they are in the app; no in-app banner |
| Channels | One Android channel, `high_importance_channel`, for everything | Nobody can mute "social" and keep "reminders" from the phone's settings; every push is high priority |
| Grouping | None: no `collapse_key`, `tag`, `thread-id`, no rate limit | Three nudges show as three notifications; future reactions would flood |
| Taps | `_navigateFromMessage` sends shares to `/calendar?view=list` and friend events to `/social` | Never opens the task, friend or nudge itself |
| Code | `NotificationService`: one 1064-line singleton holding push, local schedules, the store, preferences and routing | Hard to test; outside Clean Architecture and DI |
| Privacy | Foreground handling logs the notification title (can be a task title) | Task titles end up in `logs` |
| Leftovers | The old `fcm` Edge Function next to `push` | To be removed after 2027-01-06 with the owner's OK |

What works and stays: the `pgmq` `push` queue with retries and stale-token cleanup (`supabase-platform`), the `push` drain function and its tests, local reminders (task start and due, morning summary, inactivity nudge, streak 23:00 and lost) and the Focus alarm port.

## Proposal

### 1. One catalog

A single list of notification types, mirrored in Dart and SQL, each with: category, channels it may use (push, in-app, local), default on or off, priority, the copy keys, where a tap goes, and its group key.

| Category | Types now | Types the social modules add |
| --- | --- | --- |
| `tasks` | task reminder, due soon, morning summary, shared with me, shared task completed or edited, unshared | — |
| `social` | friend request, friend accepted, nudge | reaction, group invite, group task assigned |
| `streak` | 23:00 warning, streak lost, milestone | — |
| `focus` | round finished | — |
| `system` | account and app messages | — |

### 2. Server inbox

A `notifications` table (one row per person and notification: type, actor, task or other target, data, `read_at`, `created_at`), readable and updatable only by its owner, sent to the app through Realtime and cached in drift for offline use. It replaces `NotificationStore`. The bell badge and the app icon badge come from the unread count. Rows older than 90 days are removed by a `pg_cron` job.

### 3. One entry point on the server

`private.notify(user, type, data)` replaces `fcm_send`. It:

1. writes the inbox row;
2. reads the person's preferences and quiet hours;
3. enqueues the push only when that category is on, delayed to the end of quiet hours when it falls inside them;
4. applies the type's rate limit (nudges keep today's rule: one per sender and task every 30 minutes, enforced when the nudge is inserted).

Every trigger calls it with a type and data, never with text.

### 4. Every device, in its language

A `private.push_devices` table (person, token, platform, locale, app version, last seen) replaces `private.push_tokens`. The app registers through a function, never by reading or writing the table; installed versions that still write `profiles.fcm_token` keep working through the existing trigger, which fills `push_devices`. The `push` drain sends to each device, writes the title and body from the type's template in that device's language (es, en), and removes tokens FCM rejects.

### 5. Preferences that work

`notification_preferences` on the server: per category, push on or off and in-app on or off, plus quiet hours (start, end, time zone). The Yo › Notificaciones sheet edits them, offline through the outbox. Local reminders keep their device switches. An "Ocultar contenido" option shows "Kairo: tienes una novedad" on the lock screen instead of the task title.

### 6. Grouped, not piled up

Pushes carry a group key per target (`collapse_key` and `tag` on Android, `thread-id` on iOS), so a second nudge replaces the first. Android gets one channel per category (Tareas, Social, Racha, Foco), and the phone's settings can mute each. Streak and Focus use default priority; only reminders and direct actions are high.

### 7. In the app

- In the foreground, a Kairo banner slides in from the top instead of a system notification (tap opens, swipe dismisses, VoiceOver announces it).
- The notifications page becomes an inbox: grouped by day, unread first, swipe to mark read, "marcar todo", an empty state with Kairo.
- A tap opens the exact place: the task's detail, the friend, the nudge's task, the streak view.

### 8. Code

`NotificationService` is split inside `lib/features/notifications/` along Clean Architecture:

- `PushRegistrar` (permission, tokens, devices);
- `LocalScheduler` (every local reminder, behind the existing ports);
- `NotificationsRepository` (inbox and preferences; drift cache and outbox);
- `NotificationRouter` (deep links);
- `InAppBanner`.

All of them are registered in DI. No titles or bodies are logged.

## Tech stack

Flutter 3.47, flutter_bloc, get_it, drift, `firebase_messaging`, `flutter_local_notifications`; Supabase Postgres (`pgmq`, `pg_cron`, Realtime), the `push` Edge Function (Deno), FCM HTTP v1. No new dependencies.

## Commands

```bash
flutter analyze
flutter test
supabase test db                  # pgTAP: notify, preferences, quiet hours, RLS
deno test supabase/functions/push # templates, fan-out, stale tokens
```

## Project structure

- `lib/features/notifications/{domain,data,presentation}`: catalog, repositories, inbox, banner, settings.
- `supabase/migrations/`: `notifications`, `push_devices`, `notification_preferences`, `private.notify`, triggers moved to it, the retention job, move the rows of `private.push_tokens` to `private.push_devices`; drop `profiles.fcm_token` after a release that registers devices.
- `supabase/functions/push/`: templates (`templates.ts`) and fan-out per device.
- `supabase/tests/`: pgTAP for every rule above.

## Testing strategy

- **pgTAP:** an owner reads and marks only their rows; `notify` respects every preference, quiet hours and rate limits; nobody but the service role reads `push_devices`.
- **Deno:** a template exists for every type in both languages; every device gets the push; tokens FCM rejects are removed.
- **Dart unit and bloc tests:** the inbox repository (cache, outbox, Realtime), the preferences repository, the router for every type.
- **Widget and golden tests:** the inbox, the banner, the settings sheet.
- **On a device:** two phones on one account, a push with the app in the foreground, the background and closed, quiet hours, a muted category.

## Boundaries

- **Always:** new notifications go through the catalog and `private.notify`; copy lives in templates and `.arb` files; payloads carry ids, not task text.
- **Ask first:** applying the migrations to production; deleting the old `fcm` function; dropping `profiles.fcm_token`.
- **Never:**
  - send a push the person turned off;
  - put task titles in logs;
  - copy another app's notification design or sounds.

## Success criteria

1. A push reaches every signed-in device, in that device's language.
2. Turning off a category stops its pushes from the server; this is proven by pgTAP.
3. Nothing is pushed during quiet hours, except the 23:00 streak warning. What arrives then is delivered when they end.
4. The inbox is the same on two devices and after a reinstall, and works offline from cache.
5. Three nudges about one task show as one notification.
6. Every notification tap opens its target screen.
7. In the foreground, a banner shows instead of a system notification.
8. `NotificationService` no longer exists; the analyzer and every test pass; no notification text appears in `logs`.

## Decisions (owner, 2026-12-30)

1. **Quiet hours** are on by default, 22:00 to 08:00 in the person's time zone; they can change or turn them off. The 23:00 streak warning is the one exception: it still fires, when today is not earned and the Racha category is on, because it is useless the next morning.
2. **Hide content on the lock screen** is off by default.
3. **Notification actions** ("Completar", "Aceptar") are a later module, not this one.
4. **The inbox keeps 90 days.**
5. **Categories:** Tareas, Social, Racha, Foco and Sistema. Nudges belong to Social.
6. **Order:** after `kairo-redesign`, before `activity-log`.
7. **Design:** A, "Buzón".

## As built (`V 02.12.00`)

Where this section and the proposal disagree, this section wins.

1. **Preferences are one level per category** (`all`, `in_app`, `none`) instead of two switches. Foco has no inbox, so only all or none. They are a page, not a sheet.
2. **The time zone** comes from the device used last, not from the preferences.
3. **The queue holds only the notification's id**, so no title waits in it.
4. **Local notifications are not in the inbox.** Quiet hours move the morning summary and "streak lost"; task reminders, "remind me in…" and the end of a focus round keep the time the person gave them.
5. **Inbox only, never pushed:** a shared task edited and streak milestones.
6. **The owner hears it when a friend completes a shared task**; before, only friends did.
7. **The inbox and settings use `JsonCache`**, not tables of their own: they are read whole and never queried.
8. **`profiles.fcm_token` stays** for installed apps; dropping it waits for a release that registers devices.
9. **Found on the way:** the share policy recursed since `20261229000003`, so owners could not share; fixed in `20261230000003`.
