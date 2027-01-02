# Changelog

All notable changes to Kairo will be documented in this file.

Format: **V xx.yy.zz**

- `xx` = Major version (breaking changes, full redesigns)
- `yy` = New important feature/implementation
- `zz` = Minor change (individual fix, tweak, or small addition)

---

## V 02.18.00 - Groups (unreleased)

People who do things together now have a place in Kairo, friends or not.

### Added in V 02.18.00

- **Groups**, in Amigos: a name, a color and up to 20 people. Each has its page, with who is in it and who is in charge.
- **Invite a friend** with one tap, or **share a link** that works for 7 days. Changing it, or removing someone, ends the old one.
- Whoever opens a link sees which group it is, how many people and which of their friends are in it, before joining.
- The person in charge names admins, hands the group over or deletes it. If they leave, the app says who takes over.
- Novedades for an invitation, for someone who joined (to whoever manages the group) and for being put in charge. Only the invitation sends a push.
- People in a group who are not friends see only name, username and photo of each other.
- A group can be reported for its name. Two people with a block between them do not see each other in a group.
- Your groups show without a connection.

## V 02.17.00 - Profiles (unreleased)

Each person has a page with what they achieve, and **Yo** is now yours.

### Added in V 02.17.00

- **A friend's profile**: their streak, a bar for each day of the week, their photos and their activity. It opens from the Muro, from Amigos, from who reacted and from the notice that they accepted.
- It shows only what that person shares: everything, only how many, or just the streak and the week's total.
- All their photos in a grid. Tapping any achievement opens its card, where you can react.
- **Your own profile in Yo**, with everything you did, a line that says what your friends see, and a crossed eye on what they get nothing of.
- The profiles you opened show without a connection.

### Changed in V 02.17.00

- The settings are behind the gear of Yo, in the same order.
- A friend's color, "Crear tarea juntos", remove, report and block are in the three dots of their profile.

## V 02.16.00 - Reactions (unreleased)

Cheer a friend's achievement from the Muro, without interrupting them.

### Added in V 02.16.00

- **A paw with one tap** on any friend's card. Tap again to take it back.
- **Four more by holding**: Bien hecho, Vas con todo, Cariño and Descansa. With a screen reader, the five are actions of the button.
- Who reacted, under each card. On yours you see everyone; on a friend's, only the people you know, and how many more.
- One line in Novedades per card, however many react, and at most one push an hour. It follows the Amigos setting and your quiet hours.
- Reactions work without a connection and are sent later.

### Development in V 02.16.00

- The local test data has reactions.

## V 02.15.00 - The Muro (unreleased)

Juntos is now the **Muro**: what your friends achieve, one card at a time.

### Added in V 02.15.00

- A card for each task, goal and streak milestone of your friends, with its photo. From whoever shares only how many, one card a day with the number.
- **Hay novedades**, when a friend publishes something while you look. The list never moves by itself.
- Your own cards, exactly as your friends see them.
- **Reportar esta actividad** and **Bloquear**, on every card from someone else.
- A card, once, that offers to share which tasks you complete and not only how many. Nothing changes unless you choose it.
- The last page stays on the phone and shows without a connection, photos already seen included.

### Changed in V 02.15.00

- Friends, requests and "Haciendo juntos" move to **Amigos**, one tap from the Muro. Notifications about them open there.

### Development in V 02.15.00

- `tool/seed_local.sh` fills a local Supabase with people, tasks, goals, friends and photos, to see the app with data.

## V 02.14.00 - Block and report (unreleased)

What the Muro needs before anyone sees anyone's activity.

### Added in V 02.14.00

- **Bloquear** a person, from their sheet, a request or a search result. Neither finds the other or gets anything of theirs again, and nobody is told. What you shared stops being shared; each keeps their own tasks.
- **Reportar** a person or the photo of a shared task, with a reason, and block them in the same step. What you report disappears for you at once.
- **Personas bloqueadas** (Yo › Cuenta), to undo a block.
- Friends' activity can now be read from the server, within what each person allows. The Muro that shows it comes next.

### Fixed in V 02.14.00

- "Cerrar sesión" could do nothing: it waited forever for the notification settings.
- The search for friends said "título o nota".

## V 02.13.00 - The activity log (unreleased)

The base of the Muro. There is no feed to see yet.

### Added in V 02.13.00

- **Quién ve tu actividad** (Yo › Cuenta): Todo, Solo cuántas or Nada. Everyone starts at Solo cuántas.
- **No publicar**, on each task: friends will not see it or count it.
- The server records what each person achieves (tasks, goals, streak milestones) and how many per day.

### Fixed in V 02.13.00

- A task completed offline counts for the day it was completed, not the day it was sent.

### Security in V 02.13.00

- A friend with a shared task could make it theirs. Now only its owner stays its owner.
- Whoever sent a friend request could accept it themselves by writing to the server directly. Now only the person who was asked can.

## V 02.12.00 - Notifications (unreleased)

### Added in V 02.12.00

- **Novedades**: an inbox by day with who did what, the same on every device and after a reinstall. Swipe marks one as read; "Marcar todo", all of them. It works offline.
- **A banner while the app is open**, instead of a system notification: tap opens it, swipe up sends it away. It never interrupts a focus round.
- **Yo › Notificaciones**: how far Tareas, Social, Racha and Foco go, quiet hours (22:00 to 8:00 by default) and hidden content.
- **Every device gets its pushes**, each in its own language, and the iPhone icon shows how many are unread.
- The owner of a shared task hears it when a friend completes it.

### Changed in V 02.12.00

- A tap opens the exact place: the task, the friend, the streak.
- Three nudges about a task are one notification, and Android has a channel per topic.
- "Streak lost" and the morning summary wait for the end of quiet hours. The 23:00 warning does not.

### Fixed in V 02.12.00

- Task owners can share again: the database refused every new share.
- The notification switches did nothing; now the server and the phone obey them.

### Security in V 02.12.00

- Notification titles no longer reach the logs or wait in the push queue.
- Signing out stops the account's pushes and reminders on that phone, and deleting the account clears its inbox.

## V 02.11.00 - A new Kairo (unreleased)

### Added in V 02.11.00

- **Kairo, redrawn ("Bolita")**: rounder and heavier, with real tufts of fur and a different silhouette for every mood. Everywhere he appears, the loader included.
- **He is worried before he is sad**: from 20:00 with the streak at risk he crouches and looks at you; lying down sad is left for a lost streak or a failed sign-in.
- **More cat things**: kneads, scratches an ear, chases his tail, tucks his paws in, blinks slowly and, rarely, shows his belly. None of the last four repeats.
- **Petting**: slide a finger over him and he leans in and purrs with a soft haptic. Three quick taps do it too.
- **A somersault** for the last task of the day, a streak milestone and a finished goal.
- **A greeting** with a slow blink after three hours away.

### Changed in V 02.11.00

- He moves with weight: he crouches before a hop, fur and belly trail behind, and he gathers himself to lie down or get up instead of melting between two drawings.
- On Hoy, tapping Kairo always gets an answer from the cat. On a free day, the suggestion is taken with "Darle un día" under its text, not by tapping him.
- Kairo's page has buttons for twelve cat things; asleep, he gets up to do them.

## V 02.10.03 - Private profile data (unreleased)

### Security in V 02.10.03

- **`profiles` holds only public data.** The push token moves to a private table that only the `push` function reads, and the email is no longer copied from the account. Installed apps keep working: they write the token where they always did and a trigger moves it.

### Fixed in V 02.10.03

- A push whose token cannot be read stays queued for a retry, and clearing a rejected token never removes a newer one.

## V 02.10.02 - Lost streak and task actions (unreleased)

### Added in V 02.10.02

- **"Ups, se apagó la racha"**: once per lost run of two days or more (the run ended before yesterday, at most a week ago), opening the app shows a full screen on ink with a grey flame letting off smoke, the number rolling down to 0 and Kairo sad. "Empezar una nueva" opens a new task; "Ver mi racha" opens the streak view. Shown once per run on each device; never blames, the days stay in the calendar.

- **Task actions in the detail**: under the title, three round buttons: Completar (or Reabrir), Con foto and, for an undated task, Darle un día. They replace the wide "Completar con foto" button. The detail now scrolls when it outgrows the screen.
- **Con foto in the swipe**: a short swipe right on a task shows Completar and Con foto; a full swipe still completes without the camera.
- **Swipe left** shows only Editar and, at the edge, Eliminar. "Darle un día" moved to the detail's buttons and the long-press menu.

### Changed in V 02.10.02

- **The streak warning is at 23:00**, only when today is not earned yet, and says plainly that the streak is about to go out. It was at 20:00.
- **Docs reviewed end to end** for 2.9 and 2.10: architecture, design system, offline sync, privacy, testing, overview, roadmap, operations and AGENTS.md match the code again.

### Fixed in V 02.10.02

- **Task detail chips** showed the status and priority in English ("Pending", "Medium") whatever the app language. They now use the app's strings.
- **Algún día on Hoy** had no way to complete a task except "Completar con foto" in its detail. Its rows now have the same gestures as the task list: swipe right to complete (with undo), swipe left for edit and delete, long press for the menu.

## V 02.10.01 - Faster CI (unreleased)

### Changed in V 02.10.01

- **CI runs on Linux only** and each job only when its files change: analyze and tests on Ubuntu, goldens (now recorded on Linux by the new `update-goldens` workflow, skipped on a Mac) only when screens can change, the database job only for `supabase/`, docs-only changes check just their links. One `ci-ok` check gates the merge. The `build_runner` outputs are cached. A typical run went from 8 to 15 min to about 3.5 min.
- **Release builds cache** the Flutter SDK and pub cache, Gradle (Android) and CocoaPods (iOS).
- Every GitHub Action in the workflows is pinned to a commit.

## V 02.10.00 - The streak as a moment (unreleased)

### Added in V 02.10.00

- **Streak view** (Hoy › Racha, tap the streak tile): the current and best streak on ink with Kairo, this week's days, and a month calendar that marks earned and milestone days; tap a day to see how many tasks it had.
- **Full-screen celebration** when the day's streak is earned: Kairo hops, the number rolls up, apricot confetti, a haptic. Milestones at 7, 30, 100 and 365 days add a lime ring and their own line. Still under reduced motion.
- **Stored streak days** (`streak_days`): each earned day is saved once and never removed, so deleting or unchecking an old task no longer breaks the streak. Works offline and syncs later; existing completions are backfilled once.

### Changed in V 02.10.00

- The evening reminder moves to 20:00 with gentler copy, and after 20:00 it is no longer scheduled for the next day. This also fixes both streak notifications landing a day late.

## V 02.09.00 - Supabase platform (unreleased)

### Fixed in V 02.09.00

- **Private calendars** no longer send task titles or descriptions to friends: the server now returns them only for public calendars or tasks shared with the friend. Before, the app hid them but they were in the response.
- Older policies call `auth.uid()` once per query, `rls_auto_enable` is no longer callable from the API, a duplicate username index is gone, and two foreign keys got their indexes.

### Added in V 02.09.00

- **"En foco" in Juntos**: a friend in a focus round shows "En foco" and the minutes left. Only accepted friends can see it, and only that you are focusing, never on what. Switch in Yo, "Mostrar cuando estoy en foco", on by default.
- **Push queue with retries** (`pgmq`): pushes are queued and sent by the new `push` function; failures are retried, stale tokens are cleared, and a push that keeps failing is archived. Pushes arrive within about 15 seconds.
- **Scheduled jobs** (`pg_cron`): logs older than 90 days are deleted daily, and orphaned photo files are removed weekly by the new `storage-cleanup` function.
- **Database tests**: 43 pgTAP tests (access rules, error codes, jobs, queue, focus channels) and Deno tests for the new functions, run in a new `database` CI job that applies every migration from zero.

## V 02.08.03 - Account deletion clears the phone (unreleased)

### Fixed in V 02.08.03

- **Deleting the account** now leaves nothing of it on the phone: its photo files go first, then every cached table and outbox of that account (tasks, goals, photos, profile and friends caches). Other accounts on the same phone keep theirs; if the server refuses the deletion, nothing local is cleared. Before, only the tasks and the JSON caches were cleared.

## V 02.08.02 - Continuous integration (unreleased)

### Added in V 02.08.02

- **CI workflow** (`.github/workflows/ci.yml`): every pull request and push to `main` generates code and strings, then runs `flutter analyze` and `flutter test` on macOS with Flutter 3.47.1. Golden diffs are uploaded when a golden fails. Goldens tolerate up to 0.1% differing pixels, so antialiasing noise between the runner and a Mac does not fail them. CI badge in the README; testing docs updated.

## V 02.08.01 - Documentation (unreleased)

### Changed in V 02.08.01

- **README** rewritten: overview, capabilities, architecture diagram, a five-command quick start, status, security and contributing.
- **Handbook** in `docs/`, indexed by reader in `docs/README.md`:
  - product (overview, roadmap, store listing)
  - engineering (architecture, data model, offline sync, design system, development, testing)
  - operations (Supabase, migrations, release, launch checklist)
  - security (privacy)
  - eight Architecture Decision Records
  - the archived 2.0 redesign plan
- **New:** `CONTRIBUTING.md` with the definition of done, and `SECURITY.md` with private vulnerability reporting.
- `AGENTS.md` points to the handbook instead of repeating setup and release steps; the personal device details are gone.
- `test/docs/links_test.dart` fails on any broken relative link or anchor in the repository's Markdown, and on a handbook page without its header block.

## V 02.08.00 - Complete with a photo (unreleased)

### Added in V 02.08.00

- **Completar con foto:** in a task's detail sheet and its long-press menu. The camera opens, and the task completes with the photo. The usual check stays one tap, with no photo.
- **Seeing it:**
  - Completed rows with a photo show a small thumbnail.
  - The detail sheet shows the photo large; tap it for full screen with pinch zoom.
  - The owner can change or remove it. Reopening a task keeps its photo.
- **Shared tasks:** friends a task is shared with see its photo. Only the owner can add, change or remove it.
- **Privacy:** photos are resized on the phone (1280 px, about 150 KB, plus a thumbnail) and re-encoded without EXIF, so no GPS or device data leaves the phone.
- **Offline:** a photo is kept on the phone at once (SQLite schema v3 and its own outbox) and uploads once its task is on the server.
- If camera access was refused, Kairo explains it and links to Settings.
- Deleting a task deletes its photo. Deleting the account deletes every photo.

### Database in V 02.08.00

- `task_photos` table: one photo per task. RLS lets anyone who can see the task see its photo, and only the owner write it. A trigger raises `KP001` when a photo points at someone else's task.
- Private `task-photos` bucket: JPEG only, 1 MB per file, read through signed URLs. Reads follow the task's visibility; writes go only to the owner's folder.
- `delete-account` also removes the user's photo files.

## V 02.07.00 - Hoy is only today (unreleased)

### Changed in V 02.07.00

- **Hoy:** the "Ver todas las tareas" button is gone. A search icon next to the bell opens **Buscar**, which searches every task (title or note, ignoring accents). It works offline.
- **Planear → Lista:** Todas moved into Planear as a fourth view (Día · Semana · Mes · Lista), with its segments, search, priority filter and swipe actions.
- "Algún día" on Hoy and Planear's someday button open Lista on Sin fecha.
- Old links to `/dashboard/tasks` and notifications land on Lista.
- With nothing pending, Hoy hides the "Pendientes" title.

## V 02.06.00 - Goals (unreleased)

### Added in V 02.06.00

- **Metas:** a goal gathers tasks toward something bigger, with a title, an optional note and date, and one of five tones.
- **Progress as beads:** one bead per task, filled as each one is done ("3 de 5").
- **Goal page:**
  - Pending tasks, with done tasks folded.
  - "Añadir tarea" and "Añadir existentes".
  - Edit, archive and delete. Deleting keeps the tasks.
- **Goals list** with Logradas and Archivadas folded, and an empty state with Kairo.
- **Hoy** shows up to three active goals, nearest due date first. Yo has a Metas entry.
- **Task form:** a new "Meta" row. An undated task takes the goal's date, and moving the goal's date moves the tasks that followed it.
- **"¡Meta lograda!"**: Kairo hops and the beads fill when the last task is done.
- **Offline:** goals are cached in SQLite (schema v2) with their own outbox.

### Database in V 02.06.00

- Migration `20261229000001_goals.sql`:
  - New `goals` table with owner-only RLS.
  - New column `tasks.goal_id`, set to null when its goal is deleted.
  - The `KG001` trigger stops a task from pointing at someone else's goal.

## V 02.05.00 - Algún día always in sight (unreleased)

### Added in V 02.05.00

- **"Algún día · N" on Hoy:** up to three undated tasks (most important first, then the ones that have waited longest), with a button to give each one a day. The header opens Todas on Sin fecha.
- **"Darle un día":** Hoy, Mañana, Este fin de semana or a picked date. It works offline and can be undone, from the card, by swiping an undated row or from its long-press menu.
- **Kairo** suggests giving an undated task a day when today is free; tapping him does it.
- **Todas:**
  - Segments: Todas, Con fecha, Sin fecha and Hechas.
  - Search by title or description, ignoring case and accents.
  - Empty states per segment.
  - Opens on a segment from a link (`/dashboard/tasks?show=someday`).

### Changed in V 02.05.00

- Planear's "Algún día" button opens Todas on Sin fecha; the separate sheet is gone, so undated tasks live in one place.

## V 02.04.00 - SQLite on the device (unreleased)

### Changed in V 02.04.00

- The device cache moves from SharedPreferences to a SQLite database (drift, `kairo.sqlite`). It holds three tables: tasks, the outbox of pending changes, and the offline copy of profile, friends and calendar. Every row is keyed by user.
- Writing the outbox only appends or deletes the operations that changed, instead of rewriting the whole list.
- The first launch on this version imports the old cache in one transaction and removes the old keys only after it commits; if anything fails, the next launch retries and nothing is lost.

## V 02.03.00 - Works offline (unreleased)

### Added in V 02.03.00

- The profile, friends, friend requests and friends' calendar keep the last copy seen on the device and show it with no connection, refreshing on their own when it comes back.
- Avatars are kept on disk, so friends' photos show offline too.
- One reachability signal for the whole app: it counts both the network and whether the server answered, so a connection that does not reach the server also counts as offline. The "Sin conexión" pill shows on Hoy, Juntos and Yo.

### Changed in V 02.03.00

- Actions that need the server (editing the profile, color, calendar visibility, deleting the account, finding people, answering requests, nudges, friend color and removal) pause with "Necesita conexión" instead of failing.
- With nothing saved yet, offline screens show "Sin conexión. Lo verás en cuanto vuelva." instead of an error or an endless loader.
- Signing in with no connection says "Sin conexión. Revisa tu internet e inténtalo de nuevo." instead of the raw network error.
- Every remote call goes through one guard (`guardRemote`) that tells network errors from server errors; the language lookup at launch gives up after 3 s; signing out works offline.

## V 02.02.00 - Kairo's loader (unreleased)

### Added in V 02.02.00

- **Ovillo**, the app's one loader: Kairo bats a ball of yarn that rolls away and back while his head follows it. Screens and sections that load show the whole scene; buttons, the sync pill, the friend search field and account deletion show the ball alone. Still under reduced motion, announced once as "Cargando", and paused when off screen.
- `docs/specs/groups-goals/`: the Kairo 2.2 capability map (loader, offline, undated tasks, goals, groups, calendar sync) and the loader spec.

### Changed in V 02.02.00

- Every platform spinner (`CupertinoActivityIndicator`) is replaced by the loader; a test keeps new ones out of `lib/`.

## V 02.01.00 - Ready for the stores (unreleased)

### Added in V 02.01.00

- iOS releases go to **TestFlight**: each `v*` tag builds, signs with Xcode's cloud-managed certificates (App Store Connect API key) and uploads the app. No `.p12` or provisioning profile in the secrets anymore.
- **Sign in with Apple** on the iOS login screen ("Continuar con Apple"), above Google, black or white with the theme.
- iOS **push notifications** capability (`aps-environment`) and the remote-notification background mode.
- `docs/operations/release.md`: one-time setup in the Apple and Firebase consoles, the GitHub secrets and how to check a release.
- **Delete account** in Yo: after a confirmation, the `delete-account` Edge Function removes the user, their profile, tasks, shares, friendships, nudges, logs and photo at once, and the app clears its offline copy and signs out. Friends get no "stopped sharing" pushes from it.
- **Privacy policy** links in Yo (Acerca de) and on the login screen, to listerineh.dev/kairo/privacy.
- iOS privacy manifest (`PrivacyInfo.xcprivacy`): no tracking; the data the app keeps and why; the UserDefaults reason.
- `tool/brand/`: the icon's SVG sources and a renderer for the icon and launch images.
- Store screenshots for the App Store (6.9") and Google Play in `store/screenshots/`.

### Changed in V 02.01.00

- **New app icon**: Kairo peeking up from the bottom edge on ink. Android uses it as an adaptive icon on ink.
- **Launch screen**: the icon on Niebla (dark in dark mode) on iOS; Android shows the same colors, and the adaptive icon from Android 12.
- **Login**: it opens on Kairo, a greeting and the ways in (Apple on iOS, Google, "Continue with email"). Email slides a sheet up with the form while Kairo shrinks above it and closes his eyes for the password; back returns to the ways in. The drifting task chips are gone.
- **Tour**: four steps with story bars, a back button and left-aligned copy. Each step plays a small live piece of the app once: Kairo says hello, a task under "Now" gets done, the focus ring draws itself, a shared task fills up and a friend nudges you. Swiping still works.
- Sign-out falls back to a local sign-out when the server session is already gone.

### Fixed in V 02.01.00

- iOS: Firebase never started because `GoogleService-Info.plist` was not in the app bundle, so push notifications did not work on iPhone. Startup also no longer waits on the push that opened the app (it could hang on the launch screen).
- The notification permission is asked after signing in, not at first launch before the tour.
- Logs sent by a device right after its account was deleted no longer fail the whole batch; they are kept without the user.
- iOS builds from CI: "Continuar con Google" crashed with a missing URL scheme, because `Env.xcconfig` (gitignored) did not exist on the runner. The iOS workflow now writes it from `GOOGLE_IOS_CLIENT_ID` and fails the build if it is missing. A failed Google sign-in shows a short message instead of the raw exception.

- The status bar follows the theme everywhere and is light on the dark Focus screen (its time was dark on dark).
- Planear: the "now" line runs under task blocks instead of crossing their titles, and tasks without a date stay in "Algún día" instead of showing in the day agenda of the day they were created.
- iOS push: the app waits for the APNs token before saving the FCM token, so the first sign-in on an iPhone registers for push.

### Removed in V 02.01.00

- The unused microphone permission string on iOS, and `SCHEDULE_EXACT_ALARM` on Android (reminders are inexact). iOS declares `ITSAppUsesNonExemptEncryption = false`.

### Needs before release

- The paid team's ID in `DEVELOPMENT_TEAM`; the personal team cannot sign push or Sign in with Apple.

---

## V 02.00.01 - Fixes from testing 2.0 on device (2026-11-12)

### Changed in V 02.00.01

- Release workflows pin Flutter 3.47.1. The latest stable (3.50.0) could not resolve the locked dependencies, so the 2.0.1 build failed.
- Yo no longer shows the debug-only component gallery row.

### Fixed in V 02.00.01

- On a day with nothing planned, Kairo no longer says "It's late" in the middle of the day. He says it only at night (before 6:00); on a rest day he says he's resting too.
- The "Undo" bar after completing or deleting a task now closes after 4 seconds, when the change is committed. Before, it stayed up and its Undo did nothing.
- Streak wording is right for one day: "1 día de racha" on Hoy, and the streak celebration and notifications no longer say "1 días consecutivos".
- Planear: blocks of 5 to 15 minutes show their title on one readable line instead of cutting it in half.
- Planear, Week: when four or more tasks overlap, each block drops its dot and wraps the title over several lines, so it stays readable.
- Planear: a day with many all-day tasks shows two and a "+N more" chip that expands the strip, so the hours stay on screen.
- Planear: with large text the header no longer breaks "Planear" or the month mid-word; the Someday and Today pills move under the title.
- Hoy: timed tasks run by when they start, not when they end. A task that starts tonight and ends after midnight shows in Hoy, labelled "23:00 – Tomorrow, 1:00".

---

## V 02.00.00 - Kairo 2.0 (2026-11-12)

Kairo 2.0 is a full redesign: "Calma viva, con carácter". It gathers everything shipped in V 01.26 to V 01.35.

### Changed in V 02.00.00

- **New look:** a quiet palette (Niebla, Tinta, Pino) with one dark surface and a lime accent, Manrope type, soft cards, and motion that answers what you do.
- **New structure:** four tabs and a create button in a floating bar: Hoy, Planear, ＋, Juntos, Yo.
- **Kairo is a fluffy calico cat** who reflects your day, suggests what to do next, and does cat things on his own.
- **Hoy** replaces Dashboard and Tasks. **Planear** is the calendar plus "Algún día". **Juntos** adds shared tasks and nudges. **Yo** has grouped settings and Kairo's page.
- **Focus** is a dark screen with four rounds, rests and +5 minutes, and keeps running in the background.
- **Tasks work offline** and sync when the connection returns.
- Login and onboarding were redrawn with Kairo.

### Fixed in V 02.00.00

- The task detail sheet shows "Shared with" / "Shared by" in your language; it was English only.

### Docs in V 02.00.00

- README, `docs/engineering/architecture.md`, `docs/engineering/design-system.md` and `AGENTS.md` now describe the app as it is: features, folders, routes, the `nudges` table, Focus, and golden tests.
- `docs/history/redesign-plan-2.0.md` is marked as shipped and lists what moved to 2.1.

## V 01.35.00 - Kairo 2.0 v2 (V10): offline tasks (2026-10-22)

### Added in V 01.35.00

- Tasks work offline. The list opens instantly from a copy stored on the device. Creating, editing, completing and deleting work without a connection: changes show at once and wait in an outbox that syncs, in order, as soon as the connection comes back.
- Conflicts resolve with last-write-wins on `updated_at`: an offline edit older than the server's version is dropped. Changes to the same task are merged (create then delete sends nothing).
- Hoy shows a quiet hint when you're offline or while changes are syncing.
- Tests for the outbox rules, the local store, the offline repository and the hint.

### Changed in V 01.35.00

- Network failures (offline, 15 s timeout) are told apart from server errors: the first keep the change waiting, the second drop it.
- New tasks get their id on the device, so they work offline.

## V 01.34.00 - Kairo 2.0 v2 (V9): Yo, Kairo, login and onboarding (2026-10-21)

### Changed in V 01.34.00

- Profile is now "Yo", a grouped list in the style of iOS Settings. A profile card at the top opens the edit sheet; a Kairo row shows his mood and opens his page. The sections are Cuenta, Preferencias, Accesibilidad and Acerca de, then Cerrar sesión.
- Appearance and language are segmented controls inside the list. My color picks one of the five calendar tones. Calendar visibility is a switch.
- The edit sheet checks the name and the username before saving, says inline when a username is taken, and changes the photo through an action sheet.
- Login: a dark hero with Kairo, a time-of-day greeting and task chips that drift and check themselves off. Kairo glances at the form, closes his eyes while you type your password ("No miro, lo prometo."), concentrates while signing in, gets sad (and the card shakes) on an error, and hops when you get in. The hero shrinks while you type.
- Onboarding: four slides with Kairo in a different mood on each, pill dots, and one button that becomes "Empezar" at the end.
- Profile data (13 Supabase calls in widgets) now goes through `ProfileRepository` and `ProfileCubit`. Color and visibility apply at once and roll back if the server fails.

### Added in V 01.34.00

- Accessibility settings: reduce motion (on top of the system setting), haptics on or off, and text size from 85% to 200% with a preview. They're saved on the device and apply across the app.
- Kairo's page (`/profile/kairo`): him in today's mood, buttons for his six cat things, and what he does when.
- Tests for `ProfileCubit`, `PreferencesService`, the Yo page and the login; goldens for Yo, Kairo, login and onboarding.

### Removed in V 01.34.00

- The old appearance and color sheets (now inline in Yo).

## V 01.33.00 - Kairo 2.0 v2 (V8): Juntos (2026-10-21)

### Changed in V 01.33.00

- Social is now "Juntos". The header shows how many friends you have, next to a button to add one. Friend requests appear as dark cards with decline and accept. Your friends sit in a row of avatars in their calendar colors.
- "Haciendo juntos" lists the unfinished tasks you share. Each one shows a progress ring, when it is and with whom, and two buttons: Empujoncito and Enfocarnos (opens Focus on that task).
- Adding a friend happens in a sheet with a debounced username search. Each result shows whether you're friends, waiting for an answer, or can accept their request.
- A friend's sheet lets you pick one of the five calendar tones, create a task together, or remove them after a confirmation.
- `social_page.dart` went from 1234 lines with 13 Supabase calls to a page, five widgets, `SocialBloc` and `FriendsRepository`. Answering, removing and recoloring update at once and roll back if the server fails.

### Added in V 01.33.00

- Nudges: the migration `20261021000003_nudges.sql` adds a `nudges` table with RLS (only accepted friends, only about a task both can see), a 30-minute limit per person and task, and a push in the recipient's language. Tapping the push opens Juntos. `20261021000004_private_can_see_task.sql` moves the policy's helper `can_see_task` to a `private` schema so it can't be called through the API. Both are applied to kairo-db.
- Tests for `SocialBloc`, `sharedTasks`, and the Juntos page, plus goldens for the page full and empty.

## V 01.32.00 - Kairo 2.0 v2 (V7): Planear (2026-10-21)

### Changed in V 01.32.00

- The calendar is now "Planear": a large title with the month and chevrons, plus pills for Algún día and Hoy above the Día / Semana / Mes control.
- The week strip uses rounded day pills with up to three colored dots per day. The selected day is inverted and today is green.
- Calendar blocks use five muted tones (salvia, azul, arcilla, iris, arena) with an owner dot instead of a side border. Done tasks fade.
- The month grid sits in a card, and the agenda below it is a grouped list.
- The hour grid and month view leave room for the floating tab bar.

### Fixed in V 01.32.00

- Tasks load right after signing in. Before, Hoy showed "We couldn't load your tasks" until you tapped Retry.

### Added in V 01.32.00

- "Algún día": a sheet listing your unfinished tasks without a date.
- Tests for `CalendarTone`.

## V 01.31.00 - Kairo 2.0 v2 (V6): Focus (2026-10-21)

### Changed in V 01.31.00

- Focus is a dark screen in every theme. A lime ring drains with a dot at its head and breathes softly while the timer runs. Kairo sits inside it, concentrating with you, and cheers when the round ends.
- Sessions come in four rounds of 25 minutes, with 5-minute rests and a 15-minute rest after the fourth. When a round ends you can take a rest or complete the task; after a rest, start the next round.
- Reset, play/pause and +5 minutes; round pills at the top.
- With no task chosen, Focus asks what to focus on (today's tasks first) or lets you just focus. Hoy's "Focus" button opens it on that task.

### Fixed in V 01.31.00

- The countdown no longer drifts when the app goes to the background: the session stores its end time. Leaving the screen keeps the session running.
- A focus session without a task no longer sends a notification with an empty title.

### Added in V 01.31.00

- `FocusSession` (pure) and its tests, plus tests for `FocusCubit` with a fake clock and alarm, the page, and goldens.

---

## V 01.30.00 - Kairo 2.0 v2 (V5): task form (2026-10-21)

### Changed in V 01.30.00

- The task form uses the new style. The title field is large and Kairo peeks over its line: he watches while you type and cheers once there is a title.
- When, priority and sharing are chips; priority chips carry their color dot. The time rows sit in a card under the date chips.
- Saving moved to a full-width button at the bottom that says what it creates ("Create task · Tomorrow 9:00"), or what is missing ("Write what you want to do"). Cancel stays on top.
- Selected chips are inverted (`label` fill), so they stand out in dark mode too.
- `GroupedSection` takes a `margin` for screens that already pad their content.

---

## V 01.29.00 - Kairo 2.0 v2 (V4): navigation and Hoy (2026-10-21)

### Changed in V 01.29.00

- New navigation: a floating bar with four tabs (Hoy, Planear, Juntos, Yo) and a lime ＋ in the middle that opens the task form. The Dashboard and Tasks tabs are gone.
- The full task list now opens from Hoy ("View all tasks", `/dashboard/tasks`) with a back button. Old `/tasks` links redirect there, and login lands on Hoy.

### Added in V 01.29.00

- **Hoy** replaces the dashboard. It shows:
  - Kairo with a suggestion that changes when you tap him (start with the next task, progress, focus, rest) and a progress bar.
  - Three metrics: streak, overdue and % of the day.
  - A dark "Ahora" card with the next timed task and Focus.
  - Today's and overdue tasks with swipe and context menu, plus a collapsible "Done".
- Long-pressing Kairo opens Focus; completing a task makes him hop and say "One less".
- `TodaySummary`: pure domain logic for the day, with tests.

### Removed in V 01.29.00

- The old dashboard page, the streak chip and the focus button widgets.

---

## V 01.28.00 - Kairo 2.0 v2 (V3): Kairo, the calico cat (2026-10-21)

### Changed in V 01.28.00

- Kairo is a fluffy calico: white fur with orange and black patches, a scalloped chest ruff, cheek and ear tufts, green-yellow eyes with slit pupils, and an orange tail with a black tip. The old green loaf is gone.
- A thin white line along the tail shows the day's progress (`KairoMascot.progress`).
- The tail sways gently while he is awake.

### Added in V 01.28.00

- Cat things: every 5-11 s while idle or happy, Kairo stands up, stretches, grooms a paw, yawns, looks aside or flicks his tail. They come from a pure `MascotBehaviorScheduler` that runs on an injected clock and random.
- Tapping him also starts a small cat thing; `KairoMascot.onLongPress` is ready for opening Focus.
- Under reduced motion he keeps a still pose for each mood: no sway and no behaviors.
- Tests for the scheduler and the controller, plus goldens for every mood and the stand, stretch, groom and yawn poses.

---

## V 01.27.00 - Kairo 2.0 v2 (V2): components (2026-10-21)

### Added in V 01.27.00

- `KairoChip`: outline capsule that turns `ink` when selected.
- `KairoCard`: tile, hero and ink styles with the new radius hierarchy and the soft hero elevation.
- `KairoEntrance`: cards rise 14 px and fade in a 60 ms cascade (static under reduced motion).
- `KairoButton` gains the `accent` (lime) and `outline` variants.

### Changed in V 01.27.00

- `KairoTabBar` is now a floating `ink` capsule: the selected tab grows into a pill with a lime label, and an optional lime ＋ sits in the middle.
- Primary buttons are `ink`; disabled ones become a readable `fill` capsule instead of fading.
- Segmented control, grouped sections and sheets use the new radii (14/11, 22, 30); sheets dim the background to 50%. Presses scale to 0.95.
- Golden tests render real blurred shadows.

---

## V 01.26.00 - Kairo 2.0 v2 (V1): visual foundation (2026-10-21)

### Changed in V 01.26.00

- New direction "Calma viva, con carácter", approved from the interactive prototype. `docs/history/redesign-plan-2.0.md` and `docs/engineering/design-system.md` are rewritten for it.
- New palette: Niebla ground, Tinta text, Pino brand, plus `ink`, `onInk`, `onInkSecondary`, `lime`, `onLime` and `apricot` tokens for the dark accent surface and celebrations. Every text pair still passes WCAG AA (tests cover the new pairs).
- Manrope (bundled static weights 400-800) replaces SF/Inter and the DM fonts on every platform, with a new type scale: heavy, tight titles and 600-weight text.
- Removed the `google_fonts` dependency and the Inter files.

---

## V 01.25.02 - Supabase project portability (2026-10-21)

### Fixed in V 01.25.02

- Push notifications no longer depend on the original project: `fcm_send` reads the project URL from the vault secret `project_url` instead of a hardcoded `gatdyxuqmdbllbmzejwh` URL (migration `20261021000001_fcm_project_url_from_vault.sql`). It also runs with an empty `search_path`.
- `supabase/config.toml` deploys `fcm` with `verify_jwt = false`, matching the trigger calls that carry no user JWT; the function keeps checking `x-fcm-internal-key`.
- `20260825000001_initial_schema.sql` had a duplicated `WITH CHECK` line in the "Users can insert own profile" policy, a syntax error that stopped a fresh project at the first migration.
- New migration `20261021000002_harden_functions.sql`:
  - `fcm_send` can no longer be called over the API (anyone could send pushes with any text); only the push triggers call it.
  - The friendship push triggers run as `SECURITY DEFINER` like the others.
  - Trigger functions lose their API grants.
  - Every function has a fixed `search_path`.
  - `get_public_friend_tasks` is for signed-in users only.

### Added in V 01.25.02

- `docs/operations/supabase.md`: step-by-step setup for a new Supabase project (schema, vault secrets, Edge Functions, auth providers, app config, checks).

---

## V 01.25.01 - Fix missing logs table (2026-10-21)

### Fixed in V 01.25.01

- Added migration `20261020000001_logs_table_rls.sql`: idempotently creates `public.logs` (the earlier `20260826000022_logs_table.sql` was never applied remotely, so every log flush returned 500 "Could not find the table 'public.logs'").
- Enabled RLS on `public.logs` with no client policies and revoked `anon`/`authenticated` grants; only the logs Edge Function (service role) can insert.

---

## V 01.25.00 - Kairo 2.0 calendar (4b): new views and drag to reschedule (2026-10-21)

### Added in V 01.25.00

- Day and week views on a new hour grid: pinch to change the hour height, tap an empty slot to create a task there (a 30 minute slot, snapped to 15 minutes), and long-press a block to drag it to a new time or the next day (15 minute steps with a haptic tick). Friends' blocks can't be dragged.
- All-day strip for date-only tasks, side-by-side columns for overlapping tasks, and a "now" line on today.
- Month view with up to three colored dots per day; tapping a day lists its agenda below (all-day first, then by time).
- Tapping one of your tasks opens its detail sheet (it used to toggle it complete).

### Changed in V 01.25.00

- New calendar header: localized month and weekdays, Day/Week/Month segmented control, Today button and labeled previous/next buttons.
- Editing a task updates it right away and rolls back if the server refuses, so a dropped block stays where it was dropped.
- Removed the old day, week and month widgets.

---

## V 01.24.00 - Kairo 2.0 calendar (4a): repository and cubit (2026-10-20)

### Fixed in V 01.24.00

- The calendar no longer re-queries profile, friendships and the friends RPC on every frame: it reloads only on realtime changes, with a debounce.
- Date-only tasks (due at 00:00) now appear on their day; they were hidden before.
- A friend task with unknown visibility is treated as private (only "Busy").

### Changed in V 01.24.00

- `CalendarRepository` + `LoadFriendCalendar` / `WatchCalendarChanges`: colors, friends' tasks and the realtime stream leave the page.
- `CalendarCubit`: view, selected date, navigation and the friends overlay. The page no longer uses `Supabase.instance`.
- Pure date helpers (`startOfWeek`, `stepDate`, `tasksOnDay`, `mergeTasks`) with tests. No visual change.
- Bumped version to `1.24.0+104`.

---

## V 01.23.00 - Kairo 2.0 tasks (3c): one task form (2026-10-20)

### Added in V 01.23.00

- `TaskFormSheet`: one form for creating and editing, opened with `showTaskForm` as a system sheet.
  - **Title first**, with autofocus when creating; Return saves. Add/Save stays disabled until there's a title.
  - **Progressive fields**: Date, Priority and Share with appear when you open them, or right away if the task already uses them.
  - **Date chips**: Today, Tomorrow, This weekend (the coming Saturday, or today if it's already the weekend), and Pick date. Time and start time are optional, chosen with iOS pickers, and the start always stays before the due time.
  - **Sharing** with a list of friends with avatars. Only the owner can change it.
- `TaskEdited` saves the whole draft, so **you can now remove a task's date** (before, an empty value meant "don't change"). Reminders are rescheduled from the bloc through `TaskReminders.taskUpdated`.
- `FriendsRepository` + `GetFriends` (social): the form no longer queries `friendships` directly.
- Tests for quick dates, the form (creating with Return, date chips, removing a date, sharing, owner-only sharing) and the bloc; goldens for the new and edit form.

### Changed in V 01.23.00

- `KairoSegmentedControl` keeps each label on one line and shrinks it if it doesn't fit, instead of splitting words at large text sizes.
- The Social tab opens the new form with the friend preselected.
- `showKairoSheet` opens on the root navigator, so sheets cover the tab bar like system ones.

### Removed in V 01.23.00

- `CreateTaskSheet`, `EditTaskSheet` (about 1,000 duplicated lines) and the `TaskEditRequested` event.
- Bumped version to `1.23.0+103`.

---

## V 01.22.00 - Kairo 2.0 tasks (3b): sections, swipe actions and context menu (2026-10-20)

### Changed in V 01.22.00

- The Tasks list was redesigned: a collapsing large title with ＋ and a priority filter in the bar, iOS pull-to-refresh, and inset grouped sections **Overdue / Today / Upcoming / No date**, plus a collapsible **Completed** section.
- New `TaskRow` (Reminders style): check circle, title, a metadata line (time range, "Tomorrow, 9:00", date in red when overdue, who it's shared with) and a priority symbol.
- Loading, empty ("All clear" + New task) and error (plain message + Try again) states.
- Errors show plain language: failed actions get a friendly snackbar, and technical details only go to the log.

### Added in V 01.22.00

- `SwipeActions` (shared component): swipe right to complete, swipe left to delete or edit. A full swipe commits the action with a haptic at the threshold, the release velocity carries into the spring, and every action is also exposed to VoiceOver.
- Long-press context menu: complete/reopen, edit, duplicate, change priority, share with…, and delete.
- Undo snackbars: deleting (tied to the bloc's undo window) and completing.
- Pure grouping into sections (`groupTasks`) with tests; widget tests for the row, swipe and page; goldens for the rows.
- The gallery task demo uses the real `TaskRow` and swipe actions, with no data access.

### Removed in V 01.22.00

- `TaskCard` and `TaskFilterChips`.
- Bumped version to `1.22.0+102`.

---

## V 01.21.00 - Kairo 2.0 tasks (3a): clean layers, optimistic updates and undo (2026-10-20)

### Changed in V 01.21.00

- `TasksBloc` no longer talks to Supabase or the notification and logger singletons directly. It uses use cases (`WatchTasks`, `CreateTask`, `UpdateTask`, `SetTaskCompleted`, `DeleteTask`), a `TaskReminders` port and `CurrentUser`.
- `TaskRepository` and `TaskRemoteDataSource` cover the real queries: the `shared_tasks` join with profiles, `start_date`, sharing changes, and a realtime stream that refetches when tasks or shares change.
- Completing or reopening a task updates the list immediately and rolls back if the server refuses.
- Deleting hides the task immediately and only deletes it after a 4-second undo window (`TaskDeleteUndone`). If the delete fails, the task comes back.
- The streak logic moved to the domain (`Streak`) and is shared by the bloc and reminders.
- Use cases are registered in a DI module, so `domain/` stays free of annotations.
- `Failure` implements `Exception` so it can be thrown as a stream error.
- Bumped version to `1.21.0+101`.

### Added in V 01.21.00

- Tests for the bloc (load, create, edit, toggle with rollback, delete with undo), the repository, the model and the streak.

---

## V 01.20.00 - Kairo 2.0: the cat, redesigned (2026-10-20)

### Added in V 01.20.00

- New Kairo cat (`KairoMascot`): a geometric loaf with a superellipse body and head, rounded ears, tapered tail and capsule eyes. It uses one tint plus a tonal shade, with no outlines.
- `MascotMoodResolver` (pure domain code, 100% covered): focused, night, happy, streak at risk (from 20:00), rest day and idle, in priority order.
- `MascotPose` (lerpable values), `MascotController` (one spring per field, so mood changes morph) and `MascotPainter` (draws only).
- Behaviors: breathing and random blinks; tapping twitches the ears and sometimes says "miau" (a "z" while asleep); completing a task makes the cat hop with ^^ eyes. Under reduced motion it holds still and snaps between moods.
- Semantics label describing the cat's mood in words (es/en).
- Mood preview in `/gallery` and goldens for each mood (light, dark, 200% text).

### Changed in V 01.20.00

- Dashboard and the streak celebration use the new cat. The streak chip moved to `StreakChip`.
- Removed the old `MascotWidget` (tears, snot bubble and outlines).
- Bumped version to `1.20.0+100`.

---

## V 01.19.00 - Kairo 2.0 design system: tokens, motion and shared components (2026-10-20)

### Added in V 01.19.00

- `KairoColors` (`ThemeExtension`) with the accessible 2.0 palette. Every text pair passes WCAG AA, and a test enforces it. Dark red and blue use Apple's high-contrast variants (`#FF6961`, `#409CFF`) because the standard ones fail on sheets.
- `KairoTypography`: Apple's Dynamic Type scale, using SF on iOS and bundled Inter (`assets/fonts`, OFL) on other platforms. Exposed as `context.typography`.
- `app_motion.dart`: `smooth`, `snappy` and `bouncy` springs, a spring curve for implicit animations, and `context.motion`, which turns springs into 150 ms cross-fades under reduced motion.
- `HapticsService` (DI): `selection`, `completed` and `celebrated`, with an on/off switch.
- Shared components in `core/widgets/`: `KairoButton` (filled, tinted, plain), `GroupedSection`/`GroupedRow`, `CheckCircle`, `PriorityBadge`, `KairoAvatar`, `EmptyState`, `KairoSegmentedControl`, `KairoLargeTitleScaffold`, `KairoTabBar` and `showKairoSheet` (medium and large detents).
- Debug-only `/gallery` route (Profile → Component gallery) that shows every component.
- Golden tests for each component in light, dark and 200% text (`test/goldens/`), plus behavior tests.

### Changed in V 01.19.00

- `AppColorScheme` is now an alias of `KairoColors`. Legacy names (`accent`, `textMuted`, and so on) point to the new tokens, so every screen already uses the accessible palette. Screens keep the DM fonts until they are redesigned.
- Hardcoded `Colors.white` on accent and red fills replaced with `onTint` / `onDestructive`.
- Bumped version to `1.19.0+99`.

---

## V 01.18.00 - Kairo 2.0 foundation: bug fixes, DI and tests (2026-10-20)

### Fixed in V 01.18.00

- The `GoRouter` is now created once in `main` and registered in DI. Before, it was recreated on every locale change, which reset the navigation stack.
- The theme listener no longer piles up on every rebuild; `KairoApp` now uses `ValueListenableBuilder`.
- `ThemeService` and `LocaleService` initialize once, after Supabase, so the locale fallback to the user's profile language works.
- Removed the mutable static `AppRouter.router`. `NotificationService` now reads the router from DI.
- Localized the "View notification history" label (`viewNotificationHistory`).
- Fixed the "Zone mismatch" error at startup: bindings, initialization and `runApp` now run inside a single `runZonedGuarded` zone.

### Added in V 01.18.00

- DI wiring with injectable: `SupabaseClient` module, task and auth data sources, `TaskRepository`, and `AuthBloc` and `TasksBloc` as factories (the client is injected through the constructor).
- Test setup: mocktail mocks, a font loader for golden tests (`flutter_test_config.dart`), and the first unit and bloc tests for `TaskModel`, `TaskRepositoryImpl`, `TasksBloc` and `AuthBloc`.
- Added `docs/history/redesign-plan-2.0.md` and `CLAUDE.md`.
- Bumped version to `1.18.0+98`.
- Removed the `--delete-conflicting-outputs` flag (dropped by build_runner) from `AGENTS.md` and `docs/engineering/architecture.md`.

---

## V 01.17.11 - Redesign streak celebration dialog (2026-09-02)

### Changed in V 01.17.11

- Redesigned `StreakCelebration` to match the app's design system: rounded surface card, mascot on a soft accent circle, confetti in app colors, and a clear close button.
- Removed automatic dismissal; the dialog now waits for the user to close it.
- Localized the streak badge in `MascotWidget` (`streakDays`) and made the chip optional (`showStreak`).
- Added `close` and `streakDays` localization keys for English and Spanish.
- Bumped version to `1.17.11+97`.

---

## V 01.17.10 - Fix Android push notifications and streak dialog crash (2026-09-02)

### Changed in V 01.17.10

- Register the FCM token after every successful sign-in and on app-start session check (`AuthBloc`).
- Fix iOS notification permission crash when Firebase is not configured by using `flutter_local_notifications` iOS permission request.
- Fix streak celebration crash caused by `showDialog` being called with a `BuildContext` above the `Navigator`.
- Harden `NotificationService._zonedSchedule` and `cancelTaskReminder` (cancel urgent reminders, catch scheduling errors).
- FCM Edge Function now sends `android.priority: high` and `android.notification.channel_id: high_importance_channel` for reliable heads-up delivery on Android.
- Bumped version to `1.17.10+96`.

---

## V 01.17.09 - Fix task edit save on Android (2026-09-02)

### Changed in V 01.17.09

- `NotificationService.scheduleTaskReminder` skips reminders whose computed time is in the past (start reminder, due-soon, overdue, urgent one-hour).
- `EditTaskSheet` catches reminder reschedule errors and continues saving the task.
- `TasksBloc._onEditRequested` refreshes the task list immediately after a successful edit.
- Bumped version to `1.17.9+95`.

---

## V 01.17.08 - Show scheduled notifications in in-app history (2026-09-01)

### Changed in V 01.17.08

- Register `onDidReceiveNotificationResponse` callback in `NotificationService`.
- Add JSON payload to all `zonedSchedule` calls so `NotificationStore` can capture them.
- When a user taps a scheduled local notification, it is added to the in-app history.
- Build release APKs with version number and ABI in filename.
- Bumped version to `1.17.8+94`.

---

## V 01.17.07 - Fix inactivity nudge condition (2026-09-01)

### Changed in V 01.17.07

- `rescheduleInactivityNudge` now checks if the user has created any task today before scheduling the 8pm "No has creado ninguna tarea hoy" notification.
- Do not schedule the inactivity nudge for the next day if the current local time is already past 20:00.
- Pass the task list to `rescheduleInactivityNudge` from `rescheduleAll` and `TasksBloc` on task creation.
- Bumped version to `1.17.7+93`.

---

## V 01.17.06 - Social tab opens on Friends by default (2026-09-01)

### Changed in V 01.17.06

- Set `SocialPage` `TabController` `initialIndex` to 1 so the Friends tab opens by default.
- Bumped version to `1.17.6+92`.

---

## V 01.17.05 - Soft persistent reminders for tasks (2026-09-01)

### Changed in V 01.17.05

- Add soft persistent reminders (ADHD-friendly) from `TaskDetailSheet`.
- Tap 10/15/30/60 min to schedule a gentle "Time to start" notification.
- Cancel previous reminder for the same task when a new one is scheduled.
- Localized title, body, and confirmation snackbar.
- Bumped version to `1.17.5+91`.

---

## V 01.17.04 - Focus mode with Pomodoro timer (2026-09-01)

### Changed in V 01.17.04

- Add Focus Mode (`/focus`) for ADHD-friendly Pomodoro sessions.
- Pick a task, start a 25-minute focus timer or a 5-minute break.
- Schedule a local notification when the session ends.
- Add a focus button to the dashboard `KairoHeader`.
- Bumped version to `1.17.4+90`.

---

## V 01.17.03 - Enable iOS push notification toggles (2026-09-01)

### Changed in V 01.17.03

- Enable `Friend activity` and `Shared task updates` toggles on iOS in Profile > Notifications.
- Allow FCM token registration on iOS so the app attempts to register the token when those toggles are on.
- Default `Friend activity` and `Shared task updates` to on, matching the notification service defaults.
- Make toggle handlers resilient to permission/registration errors so the switch always updates.
- Bumped version to `1.17.3+89`.

---

## V 01.17.02 - Accurate task streak tracking and streak notifications (2026-09-01)

### Changed in V 01.17.02

- Add `completed_at` column to `tasks` with a trigger that sets it on completion and clears it on revert.
- Backfill `completed_at` for existing completed tasks.
- Use `completed_at` for streak calculations so only completion day counts, not creation or edit.
- Localize the streak celebration dialog and add localized strings for close-to-losing and losing streak notifications.
- Schedule two streak notifications when a streak is active and no task has been completed today: a 23:00 reminder and a 00:00:01 "streak lost" notification.
- Bumped version to `1.17.2+87`.

---

## V 01.17.01 - In-app notification bell on dashboard (2026-09-01)

### Changed in V 01.17.01

- Added a `NotificationBell` icon to the dashboard `KairoHeader` that opens the in-app notifications page.
- Bell shows a red badge with the count of unread in-app notifications (`NotificationStore`).
- Bumped version to `1.17.1+86`.

---

## V 01.17.00 - Notification timezone, i18n and in-app inbox (2026-08-27)

### Changed in V 01.17.00

- Use the device timezone for every local notification so daily, morning and streak reminders fire at the correct local time for any region.
- Localize all notification strings from the user's selected language.
- Persist language preference to `profiles.language` so server-side push content can match the app language.
- Add Android notification permissions: `WAKE_LOCK`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`.
- Add in-app notification history page (`/notifications`) with read/unread state.
- Bumped version to `1.17.0+85`.

---

## V 01.16.01 - Rename app to Kairo (2026-08-27)

### Changed in V 01.16.01

- Renamed app from `KairoTasks` to `Kairo` across the codebase, docs, manifest and localizations
- Bumped version to `1.16.1+84`

---

## V 01.16.00 - Mascot states, MIAU and release APK naming (2026-08-27)

### Changed in V 01.16.00

- Added animated `MIAU` speech to the mascot for all four states (`normal`, `happy`, `sad`, `sleeping`)
  - Random `MIAU` variants with 1-5 `A`s (`MIAU`, `MIAAU`, `MIAAAU`, etc.)
  - Triggered at random intervals between 5 and 30 seconds
  - Animated mouth opening and particle text that grows, fades and moves toward the upper-right
- `normal` state: tail wag, blinking, small smile and meowing
- `happy` state: big `:D` smile, faster ear wiggle, tail wag, longer blink and meowing
- `sad` state: slow ear and tail movement, long closed-eyes blink, falling tear that fades out, meowing
- `sleeping` state: very slow ear and tail movement, breathing snot bubble that pops when meowing and respawns
- Removed `MascotPreviewPage` and its `/mascot-preview` route from the dashboard
- Release APKs now named `Kairo-{versionName}+{versionCode}-{buildType}.apk`

---

## V 01.15.06 - MascotPainter from original SVG (2026-08-26)

### Changed in V 01.15.06

- Reverted `MascotWidget` to `CustomPaint` + `MascotPainter`
- `MascotPainter` draws the original SVG paths using `context.appColors.accent` as fill and `Color(0xFF141414)` for strokes and eyes
- Removed `assets/mascot/` SVG files; they are no longer used
- Kept `flutter_svg` in `pubspec.yaml` for other SVG icons

---

## V 01.15.05 - SVG mascot (2026-08-26)

### Changed in V 01.15.05

- Replaced `MascotPainter` with 4 SVG assets rendered via `flutter_svg`
- New `assets/mascot/mascot_normal.svg`, `mascot_happy.svg`, `mascot_sad.svg`, `mascot_sleeping.svg`
- SVG body uses `detailColor` (white/black per theme); tail, ears, eyes, strokes use `currentColor` (app accent)
- Added `flutter_svg` dependency and `assets/mascot/` to `pubspec.yaml`
- `MascotWidget` loads the SVG asset, replaces the body color, and applies simple state animations

---

## V 01.15.04 - English-only docs and hardcoded strings (2026-08-26)

### Changed in V 01.15.04

- Translated all recent `CHANGELOG` entries and strings to English
- Hardcoded Spanish text in `streak_celebration.dart` and `notification_service.dart` is now English
- `app_es.arb` remains the Spanish locale resource file
- Re-enabled `Preview mascot states` button on the dashboard

---

## V 01.15.03 - Mascot redesign (2026-08-26)

### Changed in V 01.15.03

- Redesigned `MascotPainter` to look like the reference chubby cat:
  - Single round head+body, small rounded paws, tiny ears with colored outer and body-colored inner
  - Two big round eyes with highlights, small nose, mouth, whiskers, blush
  - Only 2 colors: `context.appColors.accent` and `Colors.white` (light) / `Colors.black` (dark)
  - `normal`: tail wag and blink
  - `happy`: jumps, smiling eyes, fast tail wag
  - `sleeping`: closed eyes, growing/shrinking snot bubble
  - `sad`: droopy ears, falling tears, frown
- `StreakCelebration` uses white `detailColor` so the mascot is visible on the dark overlay

---

## V 01.15.02 - Streak celebration and 23:00 reminder (2026-08-26)

### Added in V 01.15.02

- `TasksBloc` detects the first owned task completed each day and emits `streakToCelebrate`
- `StreakCelebration` overlay shows the happy mascot, `+1 streak day` and falling confetti for 2.5 seconds
- New `NotificationService.showStreakNotification(int streak)` for instant `+1 streak day` push
- New `NotificationService.rescheduleStreakReminder({required bool hasCompletedToday})` that schedules a local notification at 23:00 if no task completed
- The 23:00 reminder is cancelled/rescheduled automatically on task completion
- Removed temporary `Preview mascot states` button from dashboard

---

## V 01.15.01 - Cuter mascot and state preview (2026-08-26)

### Added in V 01.15.01

- Redesigned `MascotPainter` with a cuter kawaii style:
  - larger round head, flared rounded ears, inner-ear details
  - big eyes with highlights, tiny nose, small mouth, blush circles, whiskers, paws
  - thicker curled tail
- Added `detailColor` from `context.appColors.surface` for eye whites, blush, and highlights
- New `MascotPreviewPage` showing all 4 states (`normal`, `happy`, `sleeping`, `sad`) in one screen
- Temporary `/mascot-preview` route and `Preview mascot states` button on the dashboard

---

## V 01.15.00 - Mascot cat and streak (2026-08-26)

### Added in V 01.15.00

- New `MascotWidget` on the dashboard with a simple, animated, single-color cat
- Cat states: `normal`, `happy`, `sleeping`, `sad`
- Tail wag, blink, bounce, `Zzz` bubbles, droopy ears and tear drops per state
- Streak counter: counts consecutive days with at least one completed owned task
- Mascot state updates based on today's tasks and streak health
- `MascotPainter` uses `CustomPainter` for smooth, lightweight rendering

---

## V 01.14.01 - Instrument every major flow with logging (2026-08-26)

### Added in V 01.14.01

- `NotificationService` logs init, permission, FCM token registration, foreground messages and errors
- `SocialPage` logs social load, search, send/accept/reject/remove friend and color updates
- `TasksBloc` logs load, create, edit, status toggle and delete
- `AuthBloc` logs sign-in/sign-up with email, Google and Apple, plus sign-out
- Every caught error is sent to `LoggerService` with the operation name and relevant context

---

## V 01.14.00 - Supabase logging and monitoring (2026-08-26)

### Added in V 01.14.00

- New `LoggerService` with `trace`, `debug`, `info`, `warning`, `error`, `fatal` levels
- Logs include `trace_id`, `device_os`, `device_model`, `device_version`, `app_version`, `user_id` and JSON `data`
- Global error handlers capture `FlutterError` and platform `onError` and send `error`/`fatal` logs
- New `supabase/migrations/20260826000022_logs_table.sql` creates `public.logs` table with indexes
- New Edge Function `logs` validates `x-logs-key` and batch-inserts logs with `service_role`
- `device_info_plus` and `package_info_plus` are used to collect device context

### Notes

- The `LOGS_API_KEY` is stored in `.env` and in Supabase Secrets. `.env` is gitignored.
- Logs are queued and flushed every 5 seconds; `error` and `fatal` trigger immediate flush.

---

## V 01.13.00 - More notifications (2026-08-26)

### Added in V 01.13.00

- **Shared task completed** push: `fcm_task_completed` trigger notifies shared users when the owner marks a task completed
- **Shared task unshared** push: `fcm_shared_task_deleted` trigger notifies a user when a task is no longer shared with them
- **Urgent task 1-hour reminder**: local notification 1 hour before `due_date` for `urgent` priority tasks
- **Urgent task created**: immediate local notification when an `urgent` task is created
- **Morning summary**: local notification at 08:00 with today's task count and overdue count
- **Inactivity nudge**: local notification at 20:00 if no tasks have been created during the day
- Creating a task reschedules the inactivity nudge to the next day

### New migrations

- New migrations `20260826000020_fcm_task_completed.sql` and `20260826000021_fcm_shared_task_unshared.sql`

---

## V 01.12.00 - Task reminders: start, due, overdue (2026-08-26)

### Added in V 01.12.00

- Task start reminder: local notification 5 minutes before `start_date`
- Task due reminder: local notification 15 minutes before `due_date` (existing)
- Task overdue reminder: local notification at `due_date` when not completed
- Reminders are cancelled when a task is completed or deleted
- `fcm_send` no longer sends `Authorization` header, only `x-fcm-internal-key` and `Content-Type`, fixing `pg_net` push failures

### Schema change

- New migration `20260826000019_fcm_no_auth_jwt.sql` simplifies `fcm_send` and removes the `auth.jwt()` dependency for the Edge Function call

---

## V 01.11.04 - Android notification permission (2026-08-26)

### Added in V 01.11.04

- Added `POST_NOTIFICATIONS` permission to `AndroidManifest.xml`
- `NotificationService.requestPermission()` now uses `AndroidFlutterLocalNotificationsPlugin.requestNotificationsPermission()` on Android 13+
- iOS keeps using `FirebaseMessaging.instance.requestPermission()`

---

## V 01.11.03 - Fix pg_net http_post signature (2026-08-26)

### Fixed in V 01.11.03

- `fcm_send` now calls `net.http_post` with **named parameters** matching the `pg_net` signature `(url, body, params, headers, timeout_milliseconds)`
- This fixes the `42883` error that aborted `friendships` `INSERT` triggers
- `pg_net` push calls now enqueue correctly without rolling back the social request

### Migration

- New migration `20260826000018_fix_pg_net_signature.sql` replaces `fcm_send` with the correct `net.http_post` call

---

## V 01.11.02 - Social realtime and FCM guard (2026-08-26)

### Added in V 01.11.02

- Supabase Realtime listener in `SocialPage` for `public.friendships` so changes (delete, accept, new request) are reflected immediately
- `fcm_send` now guards against `auth.jwt()` being null to avoid `pg_net` failures on service_role/admin calls
- Better error messages in `_sendRequest`, `_removeFriend`, `_respondRequest` to include the actual exception

### Migrations

- New migration `20260826000017_guard_fcm_jwt.sql` updates `fcm_send` to bail out when `auth.jwt()` or the internal key is missing

---

## V 01.11.01 - Fix social pull-to-refresh on empty states (2026-08-26)

### Fixed in V 01.11.01

- `RefreshIndicator` in Social tabs now wraps both empty and populated states
- Pull-to-refresh works on `Search`, `Friends`, and `Requests` even when the list is empty

---

## V 01.11.00 - Pull-to-refresh (2026-08-26)

### Added in V 01.11.00

- Pull-to-refresh on `TasksPage` using `RefreshIndicator` around `CustomScrollView`
- Pull-to-refresh on `SocialPage` tabs (Search, Friends, Requests) using `RefreshIndicator` on each `ListView`
- Refresh triggers the relevant BLoC/`_loadSocialData()` reload and waits for completion

---

## V 01.10.01 - FCM Android config and push test (2026-08-26)

### Added in V 01.10.01

- Added `com.google.gms.google-services` Gradle plugin to Android build
- `google-services.json` and `GoogleService-Info.plist` in place for FCM
- Ready for real push testing on Android

---

## V 01.10.00 - Push notification server (2026-08-26)

### Added in V 01.10.00

- New Supabase Edge Function `fcm` at `supabase/functions/fcm/index.ts`
  - Validates `x-fcm-internal-key` header
  - Reads `FCM_SERVICE_ACCOUNT` and `FCM_INTERNAL_KEY` from Supabase secrets
  - Sends FCM v1 push to a user's `fcm_token`
- New migration `20260826000016_push_triggers.sql`
  - Enables `pg_net` and `supabase_vault`
  - Triggers on `friendships` and `shared_tasks` call the `fcm` Edge Function
- FCM service account uploaded to Supabase secrets and removed from repo

### Setup still required

- Insert `FCM_INTERNAL_KEY` into `supabase_vault`
- Add `google-services.json` and `GoogleService-Info.plist` from Firebase

---

## V 01.09.00 - Push notification client (2026-08-26)

### Added in V 01.09.00

- `AppRouter.router` exposed as static `GoRouter` for navigation from notifications
- `NotificationService` handles `onMessageOpenedApp`, `getInitialMessage`, and `onTokenRefresh`
- Tapping a notification navigates to the right tab based on `message.data['type']`
- FCM token refresh updates `profiles.fcm_token` automatically
- `NotificationsSheet` in Profile toggles task reminders, friend activity, and shared task updates
- iOS shows a friendly message that remote push needs a paid Apple Developer account

---

## V 01.08.00 - Language switcher in Profile (2026-08-26)

### Added in V 01.08.00

- `LocaleService` to persist and apply app language
- Language selector in Profile (Spanish / English)
- App locale updates immediately when selected
- New `language`, `spanish`, `english` l10n keys

---

## V 01.07.02 - Correct app display name (2026-08-26)

### Fixed in V 01.07.02

- iOS `CFBundleDisplayName` and `CFBundleName` now show `Kairo`
- Android `android:label` now shows `Kairo`

---

## V 01.07.01 - Unified Kairo header (2026-08-26)

### Added in V 01.07.01

- New `KairoHeader` widget in `lib/app/widgets/kairo_header.dart`
- Consistent logo + app name header used across Dashboard, Tasks, Calendar, Social, and Profile
- Removed duplicate logo/header code from each page

---

## V 01.07.00 - Onboarding tour (2026-08-26)

### Added in V 01.07.00

- 4-slide onboarding tour (`OnboardingPage`)
- Shows only on first app launch
- Slides: welcome, tasks, friends, calendar
- "Get started" and "Skip" buttons
- `has_seen_onboarding` stored in `SharedPreferences`
- Dynamic `initialLocation` based on onboarding + auth state

---

## V 01.06.03 - Fix friend calendar UUID/name operator error (2026-08-26)

### Fixed in V 01.06.03

- Renamed local variable in `get_public_friend_tasks` from `current_user` to `viewer_id`
- Fixed `operator does not exist: uuid = name` error in the friend calendar RPC
- Friend tasks now load correctly in day/week/month calendar views

---

## V 01.06.02 - Friend calendar shared/private fix (2026-08-26)

### Fixed in V 01.06.02

- `get_public_friend_tasks` now returns `is_shared_with_me` per task
- Calendar shows full details for public friend tasks
- Calendar shows full details for private friend tasks that are explicitly shared with the viewer
- Private friend tasks not shared are still shown as "Busy"
- Added debug logging for friend calendar load failures

---

## V 01.06.01 - Dashboard Today/Upcoming redesign (2026-08-26)

### Changed in V 01.06.01

- Redesigned `DashboardPage` as a professional "Today" home
- Removed `fl_chart` and all charts/cards
- Added micro stats: today, overdue, completed today
- Added sections: Today, This week, Urgent & High, Shared with you
- Added `FloatingActionButton` to go to Tasks
- Removed `fl_chart` dependency

---

## V 01.06.00 - Push notifications foundation (2026-08-26)

### Added in V 01.06.00

- `NotificationService` singleton in `lib/core/services/notification_service.dart`
- FCM token registration on Android stored in `profiles.fcm_token`
- Local task reminders 15 minutes before `due_date` using `flutter_local_notifications`
- Notification permission requests for iOS and Android 13+
- Supabase migration `20260826000013_push_notifications.sql` adding `profiles.fcm_token`
- iOS-only local notifications; FCM remote is disabled on iOS

### Changed in V 01.06.00

- `NotificationsSheet` now loads and persists three toggle preferences
- `EditTaskSheet` cancels and reschedules task reminders on save
- `TasksBloc` schedules a reminder when creating a task with a due date

---

## V 01.05.03 - Logo on Dashboard and Social (2026-08-25)

### Added in V 01.05.03

- App logo SVG in the `DashboardPage` header next to the app name
- App logo SVG in the `SocialPage` `AppBar` title next to the screen title

---

## V 01.05.02 - Dashboard metrics trimmed (2026-08-25)

### Changed in V 01.05.02

- Removed urgent/high and completion rate metric chips from dashboard
- Kept total, completed, pending and overdue quick numbers

---

## V 01.05.01 - Dashboard visual cleanup (2026-08-25)

### Fixed in V 01.05.01

- Removed heavy `Card` containers from the dashboard
- Metric cards replaced by a lightweight wrap of value + label pairs
- Charts sit directly under section titles with no card backgrounds
- More editorial, breathable layout

---

## V 01.05.00 - Dashboard homepage with charts (2026-08-25)

### Added in V 01.05.00

- New `DashboardPage` as the home screen (first tab)
- Metric cards: total, completed, pending, overdue, urgent/high, completion rate
- `fl_chart` powered charts:
  - Donut chart for completion status
  - Bar chart for tasks by priority
  - Bar chart for tasks due in the next 7 days
- "View all tasks" button to go to the Tasks list
- Bottom navigation now has 5 tabs: Dashboard, Tasks, Calendar, Social, Profile
- New i18n keys for dashboard labels

### Changed in V 01.05.00

- `TasksPage` is now its own tab; the dashboard is the new homepage
- App `initialLocation` and login redirect point to `/dashboard`

---

## V 01.04.00 - Internationalization (2026-08-25)

### Added in V 01.04.00

- Full English/Spanish internationalization using ARB files and `flutter_localizations`
- Default locale is Spanish
- Supported locales: `es` and `en`
- App follows the device preferred language and falls back to Spanish
- New `lib/l10n/app_es.arb` and `lib/l10n/app_en.arb`
- New `context.l10n` extension for easy access to translated strings

---

## V 01.03.33 - Priority dot padding in calendar (2026-08-25)

### Fixed in V 01.03.33

- Increased left padding in Day and Week task blocks so the priority dot is not so close to the title text

---

## V 01.03.32 - Shared task avatars in calendar (2026-08-25)

### Added in V 01.03.32

- New `SharedTaskAvatars` widget for calendar task blocks
- Day and Week views now show the avatars of the people a task is shared with
- Falls back to the contact's initial when no avatar is set

---

## V 01.03.31 - Enable Supabase realtime for own color changes (2026-08-25)

### Fixed in V 01.03.31

- Added `supabase_realtime` publication for `profiles` and `friendships`
- Own color changes now propagate to the calendar in real time

---

## V 01.03.30 - Calendar colors realtime and priority dot position (2026-08-25)

### Fixed in V 01.03.30

- Fixed `_coloredTasks` so own/friend colors are actually applied to all tasks
- `CalendarPage` now subscribes to realtime changes on `profiles` and `friendships`
  - Color changes update the calendar immediately without leaving the tab
- Day and Week calendar blocks now use `profile.color` for background/border
- Priority dot is now a small circle in the top-left corner of the task block

---

## V 01.03.29 - Calendar colors and private friend "Busy" mode (2026-08-25)

### Fixed in V 01.03.29

- Calendar colors now update before friend tasks load (no longer blocked by `get_public_friend_tasks`)
- `CalendarPage` deduplicates shared and friend tasks
- New migration makes `get_public_friend_tasks` a `SECURITY DEFINER` function returning all accepted friend tasks
- Calendar now masks private friend tasks as "Busy" while keeping their time block
- Public friend tasks show full title and description
- `tasks` RLS restricted back to own + shared tasks

---

## V 01.03.28 - Calendar color auto-refresh (2026-08-25)

### Fixed in V 01.03.28

- `CalendarPage` now re-fetches `profiles.color` and `friendships.*_color` when the tab becomes visible
- Prevents stale own/friend colors from persisting across tab switches
- 2-second debounce to avoid extra DB calls

---

## V 01.03.27 - My task color moved to Profile section (2026-08-25)

### Fixed in V 01.03.27

- Removed color picker from Edit Profile sheet
- Added "My task color" option in Profile page with a color preview dot
- New `ProfileColorSheet` bottom sheet to choose and save the profile task color
- Color is still saved in `profiles.color` and reflected in the calendar

---

## V 01.03.26 - Calendar owner color and priority dots (2026-08-25)

### Fixed in V 01.03.26

- Default own calendar color (`#4A6741`) is applied while the profile loads
- Friend tasks fallback to `#6B8FA3` when a friend color is not loaded yet
- Calendar day/week/month views now show the owner/friend chosen color as fill
- Added a priority dot (urgent/high/medium/low) inside each calendar task

---

## V 01.03.25 - Friend detail sheet with color and actions (2026-08-25)

### Fixed in V 01.03.25

- Friend rows are now tappable and open a full bottom sheet
- Detail sheet shows friend avatar, name, username
- Color picker moved to the detail sheet
- "Create task together" and "Remove friend" moved to the detail sheet
- Removed crowded action buttons from friend list rows

---

## V 01.03.24 - Muted color palette for friends and profile (2026-08-25)

### Fixed in V 01.03.24

- Replaced bright iOS-style color palette with muted, desaturated tones
- Default friend color changed from yellow to muted slate `#6B8FA3`
- Better readability for text over calendar task backgrounds
- Updated SQL defaults and docs

---

## V 01.03.23 - Default profile color matches app green (2026-08-25)

### Fixed in V 01.03.23

- Default `profiles.color` changed from blue to the app's green (`#4A6741`)
- App fallback for own task color also uses `#4A6741`

---

## V 01.03.22 - Friend public calendar, task colors and friend colors (2026-08-25)

### Added in V 01.03.22

- New `profiles.color` and `friendships.requester_color` / `addressee_color` columns
- New `get_public_friend_tasks` RPC to load public friend tasks for the calendar
- `CalendarPage` now loads accepted friends, their side color, and their public tasks
- Calendar day/week/month views use the owner color for each task (own `profiles.color` or friendship color)
- `SocialPage` shows a color circle for each friend and allows removing a friendship
- Friend color can be changed from a color picker in Social
- `EditProfileSheet` lets you set your own task color and calendar visibility
- RLS for `tasks` updated to allow reading public friend tasks; `friendships` update allows both sides

---

## V 01.03.21 - Edit shared friends in EditTaskSheet (2026-08-25)

### Added in V 01.03.21

- `TaskEditRequested` now accepts `sharedWith` list
- `TasksBloc` inserts/deletes `shared_tasks` rows when editing to add or remove friends
- `EditTaskSheet` loads accepted friends and shows `FilterChip`s
- Owner can select/deselect multiple friends to share/unshare
- Shared friends list is pre-selected from the existing `shared_tasks`
- Non-owners do not see the sharing section

---

## V 01.03.20 - Hide add friend button for pending requests (2026-08-25)

### Fixed in V 01.03.20

- Social search now loads sent pending friend requests
- Pending sent users appear with a "Pending" status chip (hourglass icon)
- The `person_add` button is hidden for friends and pending requests
- After sending a request, the result updates to "Pending" immediately

---

## V 01.03.19 - Share tasks with multiple friends (2026-08-25)

### Added in V 01.03.19

- `TaskEntity.sharedWith` is now a `List<Map<String, dynamic>>` to support n friends
- `TasksBloc` inserts `shared_tasks` for every selected friend
- `CreateTaskSheet` replaced the friend `DropdownButton` with multi-select `FilterChip`s
- `TaskCard` now shows the first friend plus a `+n` count when shared with multiple
- `TaskDetailSheet` lists every shared friend with avatar, display name and username

---

## V 01.03.18 - Task detail sheet with edit button (2026-08-25)

### Added in V 01.03.18

- New `TaskDetailSheet` widget
- Tapping a task opens a bottom sheet with:
  - Title and description
  - Status and priority chips
  - Start and due dates
  - Shared-with profile and avatar
  - "Edit Task" button
- The "Edit Task" button closes the detail sheet and opens `EditTaskSheet`
- `TaskCard` now triggers the detail sheet instead of jumping straight to edit

---

## V 01.03.17 - Give the friend action button a purpose (2026-08-25)

### Added in V 01.03.17

- `CreateTaskSheet` now accepts an `initialSharedWith` friend id
- `SocialPage` Friends tab icon changed from calendar to `add_task`
- Tapping a friend now opens `CreateTaskSheet` with that friend pre-selected
- Added tooltips to `_IconActionButton` for better affordance
- Friend search `person_add` shows "Send friend request" tooltip
- Friend row `add_task` shows "Create task with [name]" tooltip
- `SocialPage` SnackBars now use `SnackBarBehavior.floating` to appear above the keyboard

---

## V 01.03.16 - Show who a shared task is with (2026-08-25)

### Added in V 01.03.16

- `TaskEntity` now carries a `sharedWith` profile map
- `TasksBloc` fetches `shared_tasks` joined with the friend `profiles`
- The task owner sees `Shared with [friend name]`
- The recipient sees `Shared by [friend name]`
- Added small avatar circle next to the shared label in `TaskCard`
- Preserves shared profile info across `tasks` realtime updates
- New `_TasksReloadFromStream` event for silent reload on `shared_tasks` changes

---

## V 01.03.15 - Shared tasks in Tasks list (2026-08-25)

### Fixed in V 01.03.15

- `TasksBloc` now loads all `tasks` rows the user can see via RLS, not only `owner_id = auth.uid()`
- Removed the `owner_id` filter from the initial task query and the `tasks` realtime stream
- Added a `shared_tasks` realtime stream filtered by `shared_with_id = auth.uid()`
- When someone shares a task with the user, the `shared_tasks` stream triggers a task reload
- Shared tasks now appear in Tasks and Calendar tabs for the recipient

---

## V 01.03.14 - Social friends loading fix (2026-08-25)

### Fixed in V 01.03.14

- Refactored `SocialPage` friends/pending queries to load `friendships` and `profiles` separately
- Profiles are now fetched with `.filter('id', 'in', [...])` using the collected `requester_id`/`addressee_id` values
- Friends and requesters are stored as `profile`/`requester_profile` maps in the lists
- `_FriendsTab` and `_RequestsTab` use the mapped profile, avoiding embedded query ambiguity
- `_loadSocialData` now shows a `SnackBar` when loading fails

---

## V 01.03.13 - Social tab overflow fix (2026-08-25)

### Fixed in V 01.03.13

- Fixed `RenderFlex` overflow in `SocialPage` `_Tab`
- Tab labels now use `Flexible` + `TextOverflow.ellipsis`
- Reduced spacing between tab icon, label, and count badge

---

## V 01.03.12 - Fix user profile creation and task FK (2026-08-25)

### Fixed in V 01.03.12

- `handle_new_user` now always produces a non-null `username` and `display_name`
- Handles Google sign-ins where `email` or `raw_user_meta_data` is missing/empty
- Backfilled missing `profiles` rows for all existing `auth.users`
- `tasks.owner_id` FK no longer fails after a successful Google sign-in
- `AuthBloc` rejects Google sign-in if `user` or `session` is null
- `TasksPage` now shows a `SnackBar` when `TasksBloc` emits an `errorMessage`

---

## V 01.03.11 - Avatar upload RLS path fix (2026-08-25)

### Fixed in V 01.03.11

- Removed redundant `avatars/` prefix from `EditProfileSheet` upload path
- Upload path is now `$userId/avatar_<timestamp>.<ext>` relative to the `avatars` bucket
- This satisfies the RLS `storage.foldername(name)[1] = auth.uid()` policy
- Avatar upload no longer raises 403 `Unauthorized` on save

---

## V 01.03.10 - iOS CocoaPods configuration (2026-08-25)

### Changed in V 01.03.10

- Disabled Swift Package Manager for iOS to ensure `image_picker_ios` is installed by CocoaPods
- Regenerated `ios/Podfile.lock` and `ios/Runner.xcodeproj/project.pbxproj`
- Removed `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved`
- `pod install` now installs all 11 iOS dependencies including `image_picker_ios`

---

## V 01.03.09 - Developer credit in Profile (2026-08-25)

### Added in V 01.03.09

- New `Developed by Listerineh` tile in `ProfilePage` under About
- Tapping the tile opens `https://listerineh.dev` in the browser
- Version number is displayed on the existing `Version` tile

---

## V 01.03.08 - iOS build fix for avatar upload (2026-08-25)

### Fixed in V 01.03.08

- Fixed non-final field promotion issue in `edit_profile_sheet.dart`
- `File? _selectedImage` is now assigned to a local variable before use
- `flutter analyze` passes and iOS build succeeds

---

## V 01.03.07 - Profile avatar upload (2026-08-25)

### Added in V 01.03.07

- `image_picker` dependency for gallery and camera access
- iOS `Info.plist` permissions for photo library and camera
- Supabase Storage `avatars` bucket with RLS for user-scoped uploads
- `EditProfileSheet` now shows avatar picker instead of URL field
- Users can pick from gallery or take a photo; image uploads to Supabase Storage
- Uploaded avatar public URL is saved to `profiles.avatar_url` and user metadata
- `SocialPage` friend cards and `ProfilePage` display the new avatars automatically

---

## V 01.03.06 - Email in profiles (2026-08-25)

### Added in V 01.03.06

- `email` column added to `public.profiles`
- Backfilled `email` for existing profiles from `auth.users`
- Updated `handle_new_user` trigger to save `NEW.email` on signup
- Foundation for email-based search or display in future features

---

## V 01.03.05 - Google sign-in Android fixes (2026-08-25)

### Fixed in V 01.03.05

- `AuthBloc` now passes `clientId` only on iOS and `serverClientId` on both platforms
- Added `Google Web Client ID` missing check and better error messages
- `LoginPage` shows `SnackBar` on `AuthStatus.error`
- Added `com.google.android.gms` to `AndroidManifest.xml` `<queries>` for package visibility
- New debug APK built with the latest Google sign-in fixes

---

## V 01.03.04 - Share tasks with friends (2026-08-25)

### Added in V 01.03.04

- `TaskCreateRequested` accepts `sharedWith` friend user ID
- `TasksBloc` creates the task, fetches its ID, and inserts a `shared_tasks` row
- `CreateTaskSheet` loads accepted friends and shows a "Share with" dropdown
- Shared tasks appear in the friend's task list through existing `tasks` RLS policy

---

## V 01.03.03 - Fluid tab navigation (2026-08-25)

### Changed in V 01.03.03

- Migrated from `ShellRoute` to `StatefulShellRoute.indexedStack`
- Tabs are now kept alive, eliminating rebuilds and data reloads
- Switching between Tasks, Calendar, Social, and Profile is instant
- Tab state and scroll positions are preserved

---

## V 01.03.02 - Social keyboard scroll fix (2026-08-25)

### Fixed in V 01.03.02

- Replaced `NestedScrollView` / `SliverAppBar` with standard `AppBar` + `TabBarView`
- Added `resizeToAvoidBottomInset: true` to the `SocialPage` `Scaffold`
- Scrolling now works correctly when the search keyboard is open

---

## V 01.03.01 - Social redesign (2026-08-25)

### Changed in V 01.03.01

- Redesigned `SocialPage` with modern look
- Added `NestedScrollView` with `SliverAppBar` and `TabBar`
- Three tabs: Search, Friends, Requests
- Improved user cards with large avatars, shadows, and rounded corners
- Search bar with modern rounded container and shadow
- Empty states with icons and copy
- Status chips and icon action buttons

---

## V 01.03.00 - Social v1 (2026-08-25)

### Added in V 01.03.00

- New `SocialPage` with user search by username
- Send friend requests from search results
- View and accept/decline pending friend requests
- View accepted friends list
- Wired `/social` route into bottom navigation
- Reused existing `friendships` schema with symmetric relationship rows

---

## V 01.02.12 - Modern login and sign-up (2026-08-25)

### Added in V 01.02.12

- Modern, centered login/sign-up redesign with gradient background
- Animated title and form transitions between sign in and sign up
- Circular elevated logo container with soft shadow
- Modern text fields with rounded cards, floating labels, and password visibility toggle
- Primary action button with shadow and loading state
- Styled Google sign-in button
- Inline "Forgot password?" placeholder
- Better copy and visual hierarchy

---

## V 01.02.11 - Tab transitions (2026-08-25)

### Added in V 01.02.11

- Smooth fade transition when switching between bottom tabs
- `CustomTransitionPage` with `Curves.easeInOut` for Tasks, Calendar, Social, and Profile routes
- Replaced `NoTransitionPage` with animated page transitions

---

## V 01.02.10 - Unique usernames (2026-08-25)

### Added in V 01.02.10

- Unique `username` enforced in `profiles` table with unique index
- `handle_new_user` trigger now appends a numeric suffix if the desired username is already taken (e.g. `usertest1`)
- `EditProfileSheet` checks username availability before saving and shows an alert if it is already occupied
- Foundation for friend search by username

---

## V 01.02.09 - App logo B (2026-08-25)

### Added in V 01.02.09

- Selected `logo_b_kairos_hourglass.svg` as the official app icon
- Added `assets/icons/app_icon.svg` and `assets/icons/app_icon_1024.png`
- Displayed the logo on the login page
- Generated iOS and Android launcher icons with `flutter_launcher_icons`
- Added `flutter_launcher_icons.yaml` config

---

## V 01.02.08 - Open GitHub from profile (2026-08-25)

### Added in V 01.02.08

- `url_launcher` dependency
- Profile "Open Source" tile now opens the GitHub repository in the browser

---

## V 01.02.07 - Theme persistence (2026-08-25)

### Added in V 01.02.07

- `ThemeService` singleton using `ValueNotifier` and `SharedPreferences`
- `KairoApp` reacts to theme changes in real-time
- Appearance settings sheet now lets the user pick light/dark/system
- Theme selection is persisted across app restarts

---

## V 01.02.06 - Instant profile refresh (2026-08-25)

### Fixed in V 01.02.06

- Profile page now refreshes instantly when editing profile (returns updated data from EditProfileSheet and updates local state)
- EditProfileSheet returns the new profile map on save instead of `true`
- No need to switch tabs to see profile changes

---

## V 01.02.05 - Profile source of truth (2026-08-25)

### Changed in V 01.02.05

- `ProfilePage` now reads `display_name`, `username` and `avatar_url` from the `profiles` table (single source of truth)
- `EditProfileSheet` loads from `profiles` and falls back to auth metadata only as a suggestion
- Email sign-up now asks for both display name and username
- `AuthSignUpRequested` passes `username` to Supabase user metadata

---

## V 01.02.04 - Profile settings (2026-08-25)

### Added in V 01.02.04

- Edit Profile bottom sheet (display name, username, avatar URL, calendar visibility)
- Profile updates persist to Supabase `profiles` table and auth user metadata
- Appearance settings sheet with light/dark/system toggle
- Notifications settings sheet with preference toggles (placeholder / future)
- Profile page tiles are now interactive

---

## V 01.02.03 - Version sync (2026-08-25)

### Changed in V 01.02.03

- `pubspec.yaml` version bumped to `1.2.2+22` to match changelog V 01.02.02
- Profile page now reads version dynamically from `package_info_plus`
- Added `package_info_plus` dependency for runtime version display

---

## V 01.02.02 - Calendar UI refresh (2026-08-25)

### Changed in V 01.02.02

- Calendar UI completely refreshed to match Google Calendar more closely
- Day view: 24h timeline, tasks positioned at startDate, height reflects duration, current time red line, all-day chip top row
- Week view: now shows 2 days side-by-side (selected + next day) with hour grid
- Month view: task title previews visible inside day cells, max 3 with +N overflow
- Calendar header: month name + chevrons + circular D/W/M view toggle chips
- Week strip header with selected day highlighted and today accent color
- "Today" quick-jump button in bottom bar

---

## V 01.02.01 - Task start date & duration (2026-08-25)

### Added in V 01.02.01

- `start_date` field on tasks (new DB column via migration)
- Start date/time picker in create and edit sheets ("Start" + "End" fields)
- Tasks now have explicit duration (start → end)
- Calendar blocks sized proportionally to task duration
- `duration` getter on TaskEntity

### Changed in V 01.02.01

- Progress bar uses startDate (falls back to createdAt if not set)
- Calendar day/week views position blocks at startDate with correct height
- Calendar _tasksForDate checks range overlap for multi-hour/day tasks

---

## V 01.02.00 - Calendar views (2026-08-25)

### Added in V 01.02.00

- Calendar page with 3 views: Day, Week, Month (Google Calendar style)
- Day view: vertical timeline (24h), tasks positioned by due time, current time red indicator
- Week view: 7-column grid with hour rows, day headers with today highlight, task blocks by time
- Month view: grid with task dots, tap day to drill into day view
- View selector (Day/Week/Month) with animated toggle
- Navigation arrows + "Today" quick jump
- Tasks displayed from BLoC state with priority-based colors
- Tapping a task in calendar toggles its completion status

---

## V 01.01.11 - Timezone fix (2026-08-25)

### Fixed in V 01.01.11

- Due dates now correctly stored as UTC (`.toUtc().toIso8601String()`)
- Dates read from Supabase converted to local time (`.toLocal()`)
- Fixes issue where times appeared offset by the user timezone (e.g. ECT/UTC-5)

---

## V 01.01.10 - Time progress bar & date+time picker (2026-08-25)

### Added in V 01.01.10

- Visual time progress bar at the bottom of each task card (shows elapsed time from creation to due date)
- Bar turns red when less than 10% time remains or task is overdue
- Date+time picker: selecting a due date now also prompts for time
- Due date chip shows hours/minutes remaining when due within 24h
- Overdue display shows hours/minutes granularity

### Changed in V 01.01.10

- Due date stored with time component (not just date)
- DueDateChip shows "3h left", "45m left" for near-term tasks

---

## V 01.01.09 - Task interactions & animations (2026-08-25)

### Changed in V 01.01.09

- Swipe right to complete/uncomplete a task (replaces tap on circle)
- Swipe left to delete a task
- Status circle moved to right side of card (visual only, non-interactive)
- Dismissible uses confirmDismiss pattern to avoid tree conflicts with realtime stream

### Added in V 01.01.09

- Tap on a task opens edit sheet (title, description, priority, due date)
- Edit task persists changes to Supabase
- TaskEditRequested event in TasksBloc
- Animated task cards: fade + scale entrance animation
- Completed tasks section below active tasks, ordered by most recently completed first

---

## V 01.01.08 - Profile page (2026-08-25)

### Added in V 01.01.08

- Profile page with user info (avatar, name, email, member since)
- Google avatar displayed when signed in with Google
- Settings tiles (Edit Profile, Appearance, Notifications placeholders)
- About section with version and open source link
- Sign out button with route guard back to login

---

## V 01.01.07 - iOS Google Sign-In config (2026-08-25)

### Added in V 01.01.07

- Reversed Google Client ID in Info.plist via xcconfig variable
- Env.xcconfig for iOS-specific environment values (gitignored)
- Nonce generation for Google Sign-In token verification

### Changed in V 01.01.07

- Login page shows only Google button (Apple deferred until paid developer account)

---

## V 01.01.06 - Google & Apple OAuth (2026-08-25)

### Added in V 01.01.06

- Google Sign-In via native flow (google_sign_in 7.x) + Supabase ID token exchange
- Apple Sign-In via native flow (sign_in_with_apple) + nonce verification
- OAuth client IDs injected via environment variables (GOOGLE_WEB_CLIENT_ID, GOOGLE_IOS_CLIENT_ID)

---

## V 01.01.05 - Auth BLoC + Login flow (2026-08-25)

### Added in V 01.01.05

- AuthBloc with full state management (unknown, loading, authenticated, unauthenticated, error)
- Email sign-in and sign-up with Supabase Auth
- Login page with toggle between sign-in and sign-up modes
- Display name field during registration
- Router redirect guard: unauthenticated → /login, authenticated → /tasks

---

## V 01.01.04 - Tasks persistence with Supabase (2026-08-25)

### Changed in V 01.01.04

- TasksBloc now reads/writes directly to Supabase (removed all demo data)
- Create task inserts into Supabase `tasks` table
- Toggle status updates task in DB
- Delete task removes from DB
- Realtime stream subscription: changes from other devices sync instantly

---

## V 01.01.03 - Sort tasks by priority (2026-08-25)

### Changed in V 01.01.03

- All task views now sort by priority order: urgent → high → medium → low
- Priority sorting applies to every filter tab including "All"

---

## V 01.01.02 - Remove flutter_local_notifications (2026-08-25)

### Removed in V 01.01.02

- Removed flutter_local_notifications (incompatible with Swift Package Manager)
- Will re-add when implementing scheduled reminders with a SPM-compatible version

---

## V 01.01.01 - Supabase backend integration (2026-08-25)

### Added in V 01.01.01

- Created Supabase project (gatdyxuqmdbllbmzejwh, US East)
- Database migration: profiles, tasks, shared_tasks, friendships tables
- Row Level Security policies on all tables
- Realtime enabled on tasks, shared_tasks, friendships
- Auto-create profile trigger on user signup
- Updated_at trigger for automatic timestamps
- Auth remote datasource (email, Google, Apple OAuth)
- Task remote datasource (CRUD + realtime stream)
- Task model (JSON ↔ Entity mapping)
- Task repository implementation with Either<Failure, T>
- iOS build verified (Xcode 26.6 + iOS 26.5 SDK)
- CocoaPods integration for iOS plugins

---

## V 01.00.02 - Environment variables for secrets (2026-08-25)

### Changed in V 01.00.02

- Supabase credentials moved from hardcoded constants to environment variables
- Credentials injected at build time via `--dart-define-from-file=.env`
- Added .env.example as reference for contributors

### Security in V 01.00.02

- .env file gitignored (never committed to repository)

---

## V 01.00.01 - Initial Project Setup (2026-08-25)

### Added in V 01.00.01

- Flutter project scaffold with Clean Architecture (feature-first)
- Design system implementation: Zen/Calm Editorial theme with light/dark mode
- Color tokens (sage green accent, warm cream surfaces, priority colors)
- Typography system (DM Serif Display + DM Sans)
- Spacing system (4px grid base)
- App navigation with go_router (4-tab bottom nav: Tasks, Calendar, Social, Profile)
- Dependency injection setup (get_it + injectable)
- Tasks feature: BLoC with demo data, task cards, filter chips, create task sheet
- Auth feature scaffold: Login page with Email/Google/Apple options
- Domain entities: TaskEntity, UserEntity
- Repository contracts: TaskRepository, AuthRepository
- Core utilities: Failure classes, context extensions, app constants
- Project documentation: AGENTS.md, docs/engineering/design-system.md, docs/engineering/architecture.md, README.md
- Android SDK configuration for APK generation

### Technical in V 01.00.01

- Flutter 3.47.1 (stable)
- Dart 3.13.1
- very_good_analysis linting
- Zero analyzer warnings
