# Spec: `offline-first`

> Module of [MAP.md](MAP.md). Status: draft, pending review.

## Objective

With no connection the app opens and shows what the user last saw, everywhere. Only actions that truly need the network pause, with a quiet inline note; nothing sits on an endless loader or a full-screen "sin conexión".

## What happens today (audit, 2026-12-29)

| Area | Today offline | Why |
| --- | --- | --- |
| Tasks (Hoy, Planear own tasks, Algún día) | Works: cached copy + outbox | `TaskRepositoryImpl` is offline-first (V10) |
| Yo (profile) | Loader forever | `ProfileRepositoryImpl._run` catches only Postgrest/Storage/Auth/Function errors; a network error (`ClientException`, `SocketException`) escapes, the cubit never leaves `loading` |
| Juntos (friends, requests, shared) | Loader forever | Same in `FriendsRepositoryImpl._run` (catches only `PostgrestException`) |
| Planear, friends' calendars | Loader or missing layer | `CalendarRepositoryImpl.loadFriendCalendar` catches only `PostgrestException` |
| Avatars | Blank circles | `Image.network` with no disk cache |
| "Lie-fi" (connected Wi-Fi, no internet) | Up to 15 s of loader when nothing is cached | Remote timeout is 15 s; reads wait for it |
| Startup | Should open; not yet verified on a device in airplane mode | `LocaleService.init` queries `profiles` with no timeout on a first launch with no saved locale |

## Acceptance criteria

1. **Errors never escape a repository.** Every remote call in profile, friends and calendar maps network failures (`ClientException`, `SocketException`, `TimeoutException`, `AuthRetryableFetchException`) to `NetworkFailure`, through one shared helper in `core/network/` (the tasks datasource already has the logic; it moves there and both use it). Every bloc/cubit turns a failure into a state, never a stuck `loading`.
2. **Read-through cache for online-only data.** A small `JsonCache` in `core/cache/` (SharedPreferences, keyed by user id, like `TaskLocalStore`) stores the last good result of: profile, friends, incoming and sent requests, the friend calendar (palette + friend tasks). Reads emit the cached value at once, then refresh; a failed refresh keeps the cached value and marks it stale.
3. **States carry staleness, not errors.** Cubits/blocs expose `data` + `isStale` (or `offline`); a full-screen error appears only when there is no cached data at all *and* the fetch failed. That empty state is the shared `EmptyState` with the Kairo loader's still frame, the text "Sin conexión. Lo verás en cuanto vuelva." and no retry button: it reloads by itself when connectivity returns.
4. **Online-only actions pause inline.** Offline, these are disabled with a one-line note under them ("Necesita conexión"): sign out, edit profile and photo, delete account, friend search/requests/accept/remove, nudges, friend color, calendar visibility. Task create/edit/complete/delete keep working (outbox).
5. **One connectivity source.** A `ConnectivityCubit` (from `NetworkInfo` plus the result of the last request, so lie-fi counts as offline after the first failure) drives the existing `SyncStatusPill` on every tab root, and refreshes all features when it comes back.
6. **No waiting on lie-fi when a cache exists.** Cached reads never wait for the network; the 15 s timeout only affects the background refresh. Reads with no cache use 8 s.
7. **Avatars cache to disk** (`cached_network_image`, new dependency, ask-first item approved by this spec) with initials as the offline fallback.
8. **Startup never blocks on the network.** `LocaleService.init` gets a 3 s timeout; an expired access token while offline does not sign the user out (verified on device; fixed if it does).
9. **Sign-out and account deletion clear the new caches** as they clear the tasks copy.

## Tech stack

Flutter 3.47, flutter_bloc, SharedPreferences (already used), `connectivity_plus` (already used). New: `cached_network_image`.

## Commands

```bash
flutter analyze
flutter test
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

- `lib/core/network/network_errors.dart`: `guardRemote(...)` maps exceptions to `NetworkException`/`ServerException`.
- `lib/core/cache/json_cache.dart`: `JsonCache` (read/write/clear per user and key).
- `lib/core/network/connectivity_cubit.dart`.
- Changes in `features/profile`, `features/social`, `features/calendar` repositories and their cubits/blocs; `KairoAvatar`; `LocaleService`.
- Tests next to each in `test/`.

## Code style

```dart
@override
Stream<Cached<Profile>> watchProfile() => _cache.readThrough(
  key: 'profile',
  fetch: () => guardRemote(() => _client.from('profiles')...single()),
  decode: Profile.fromJson,
  encode: (p) => p.toJson(),
);
```

`Cached<T>` = `{T value, bool stale}`; repositories return it, UI reads `stale` to show the pill, never an error screen.

## Testing strategy

- Unit: `guardRemote` maps each exception type; `JsonCache` read/write/clear and per-user isolation; read-through emits cache then fresh, keeps cache on failure.
- Bloc: profile, social and calendar with a fake remote throwing `NetworkException`: cached → ready + stale; no cache → offline empty state; never stays `loading`.
- Widget: Yo and Juntos offline show cached content and disabled online-only actions with the note.
- Manual: device in airplane mode after one online session: every tab renders; Wi-Fi with no internet; coming back online refreshes.

## Boundaries

- Always: run analyze and tests; keep the tasks outbox behavior unchanged.
- Ask first: queuing online-only writes (friend requests, profile edits) offline; caching other people's data beyond what the screens show.
- Never: show stale data without the offline pill; cache tokens or secrets.

## Success criteria

Every tab renders from cache in airplane mode; no screen stays on a loader past 8 s without a cache; online-only actions are disabled with the note; analyze clean, tests green; checked on a physical device in airplane mode; `V 02.03.00` in `CHANGELOG.md`.

## Deviations (implementation)

- **Sign out stays enabled offline.** It falls back to forgetting the local session when the server can't be told, so it works without a connection.
- **The empty offline state has no icon of its own:** it reuses `EmptyState` with `wifi_slash` (`OfflineState` in `core/widgets`).
- **Friend color and remove** in the friend sheet pause instead of hiding; the color picker dims.
- **Device check pending:** the simulator session was signed out, so the airplane-mode check on a signed-in device is still open.

## Open questions

1. Should profile edits (name, photo) queue offline like tasks instead of pausing? The spec pauses them for now (simpler, no conflict rules).
