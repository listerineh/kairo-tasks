# Design system

| | |
| --- | --- |
| **Purpose** | Tokens, typography, motion, components and the character Kairo |
| **Audience** | Anyone building UI |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

> Kairo 2.0 direction: **"Calma viva, con carácter"**. Mature and elegant, but alive.
> This page describes the code as it is. The record of how the 2.0 direction was chosen is [the 2.0 redesign plan](../history/redesign-plan-2.0.md).

---

## Design Philosophy

Kairo is a calm, ADHD- and autism-friendly productivity app that people use together. It should feel like a quiet, well-made object with a little life in it.

### Core Principles

1. **One thing at a time.** Every screen has one obvious next action ("Ahora", "Enfocar", "Crear tarea").
2. **Quiet surfaces, one accent.** Light neutral ground and white cards; a single dark `ink` surface per screen carries the accent.
3. **Motion answers an action.** Things move because you did something or because state changed. The cat is the only ambient life, and reduced motion stops it.
4. **Kind language.** No guilt and no red badges for being behind. Kairo suggests; he never scolds.
5. **Accessible by construction.** WCAG AA text, 44 px targets, Dynamic Type up to 200%, never color alone.

### Anti-Patterns (What We Avoid)

- Childish styling: chunky hard shadows, saturated candy colors, emoji as icons.
- SaaS templates: identical shadowed cards, gradients, glassmorphism everywhere, left-border accent cards.
- All-caps eyebrow labels. Section headers are sentence case.
- Decorative motion that plays on its own (except Kairo's idle life).
- Information carried by color alone.

---

## Color

Tokens live in `lib/app/theme/kairo_colors.dart` (`ThemeExtension<KairoColors>`). Read them with `context.appColors`. `test/app/theme/kairo_colors_test.dart` enforces AA for every text token on `background`, `surface` and `surfaceRaised`.

### Core tokens

| Token | Name | Light | Dark | Use |
| --- | --- | --- | --- | --- |
| `background` | Niebla | `#F1F2EF` | `#0E1012` | Screen background |
| `surface` | | `#FFFFFF` | `#181B1E` | Cards, grouped rows |
| `surfaceRaised` | | `#FFFFFF` | `#22262A` | Sheets, menus |
| `fill` | | `#E6E9E5` | `#2A2E33` | Segmented control tracks, inputs |
| `label` | Tinta | `#121417` | `#F3F5F2` | Primary text |
| `labelSecondary` | Pizarra | `#59616B` | `#A7AFB7` | Secondary text |
| `labelTertiary` | | label @ 30% | label @ 30% | Placeholders and decoration only |
| `separator` | | `#E1E4E0` | `#2E3237` | Hairlines and outlines |
| `tint` | Pino | `#1E5B45` | `#86CFA0` | Brand, progress, selection |
| `tintSoft` | | `#E3EEE8` | tint @ 18% | Soft chips ("Kairo sugiere") |
| `onTint` | | `#FFFFFF` | `#0E1012` | Text on `tint` |
| `ink` | | `#121417` | `#262A30` | The accent surface: tab bar, "Ahora" card, primary buttons |
| `onInk` | | `#F3F5F2` | `#F3F5F2` | Text on `ink` |
| `onInkSecondary` | | `#A7AFB7` | `#A7AFB7` | Secondary text and idle icons on `ink` |
| `lime` | Lima | `#C6E96F` | `#C6E96F` | Accent on `ink` only: active tab, Enfocar, focus ring |
| `onLime` | | `#121417` | `#121417` | Text and icons on `lime` buttons |
| `apricot` | Albaricoque | `#E58A52` | `#F0A070` | Streak flame, celebrations. **Never text** (2.6:1 on white) |
| `destructive` | | `#C8323F` | `#FF7A7A` | Delete, errors |
| `onDestructive` | | `#FFFFFF` | `#0E1012` | Text on `destructive` |

Legacy 1.x names (`accent`, `textPrimary`, `textMuted`, ...) remain as getters that map onto these tokens until every screen is migrated (V11 deletes them).

### Priority

Always a dot **and** a label; never color alone.

| Priority | Light | Dark |
| --- | --- | --- |
| Urgente | `#C8323F` | `#FF7A7A` |
| Alta | `#A9550E` | `#F2A65A` |
| Media | `#3F6FA8` | `#86AEE3` |
| Baja | `#646C75` | `#A7AFB7` |

### Calendar and people

Five muted tones (`CalendarTone` in `calendar_colors.dart`). A darker dot of the same hue marks the owner. Text on a block is `label` in dark mode and dark ink in light mode. In dark mode the fill is the dot at 32% over `surface`.

| Name | Fill | Dot | Text |
| --- | --- | --- | --- |
| Salvia | `#DCEBE1` | `#3E8A62` | `#2C5B42` |
| Azul | `#DDE7F2` | `#3F6FA8` | `#2D4F78` |
| Arcilla | `#F4E2D7` | `#C26A3D` | `#7A3B1A` |
| Iris | `#E6E3F5` | `#6A62B8` | `#3B3570` |
| Arena | `#F1EAD2` | `#A1842A` | `#5E4C12` |

Owner colors still come from `profiles.color` and the per-side `friendships.*_color` (see Visibility below). `CalendarTone.of` maps a stored color onto the tone nearest in hue; grays and invalid colors fall back to Azul.

**Planear** (`calendar_page.dart`) is built like this:
- **Header:** month and year with chevrons, the large title "Planear", and two outline pills: Algún día (with the count of undated tasks) and Hoy.
- **Below the header:** the Día / Semana / Mes segmented control.
- **Week strip** (Day and Week): rounded day pills with up to three tone dots. The selected day is inverted; today is in `tint`.
- **Hour grid:** tone blocks with a 14 px radius and an owner dot; there is no side border, and done tasks fade to 55%.
- **Month:** the grid sits in a card with tone dots, and the agenda below it is a grouped list with a dot per row.
- **Algún día:** the pill opens Lista on the undated segment. "Darle un día" is in the task detail and the long-press menu.
- **Bottom padding:** both views pad their bottom by `KairoTabBar.contentPadding`.

### Visibility & Privacy

- `profiles.calendar_visibility` controls whether accepted friends see your tasks in their calendar.
- Private (default): only you and the people you share a task with see it; friends see "Busy" blocks.
- Public: accepted friends see your dated tasks through the `get_public_friend_tasks` RPC (`SECURITY DEFINER`). A task with unknown visibility is treated as private.
- Task details and sharing are protected by RLS; public calendar data is exposed only through the RPC.
- Friend colors are stored per side (`requester_color` / `addressee_color`), so each user customizes their own view.

---

## Typography

**Manrope** on every platform, bundled as static weights 400-800 (`assets/fonts/Manrope-*.ttf`, OFL, cut from the official variable font). Styles live in `lib/app/theme/kairo_typography.dart`; read them with `context.typography`. Styles carry no color.

| Role | Size / line | Weight | Tracking | Usage |
| --- | --- | --- | --- | --- |
| `largeTitle` | 30 / 36 | 800 | -0.8 | Tab titles ("Buenos días", "Planear") |
| `title1` | 26 / 32 | 800 | -0.6 | Sheet titles, Kairo page |
| `title2` | 20 / 26 | 800 | -0.4 | Section headers ("Pendientes") |
| `title3` | 18 / 24 | 700 | -0.3 | Card titles |
| `headline` | 16 / 22 | 700 | -0.1 | Row titles, buttons |
| `body` | 16 / 22 | 600 | 0 | Single-line text |
| `bodyMultiline` | 16 / 22 (1.38) | 600 | 0 | Suggestions, descriptions |
| `callout` | 15 / 20 | 600 | 0 | Chips, secondary rows |
| `subheadline` | 14 / 19 | 600 | 0 | Metadata |
| `footnote` | 13 / 18 | 600 | 0 | Hints, section footers |
| `caption1` | 12 / 16 | 600 | 0 | Calendar labels; the smallest text |
| `timer` | 58 / 1.0 | 600, tabular | -2 | Focus countdown |

Rules:
- Numbers that change (counts, times, percentages) use tabular figures.
- Sizes go through `MediaQuery.textScaler`; test at 200%. Never hardcode `fontSize` in widgets.
- Sentence case everywhere. No manual letter spacing outside these tokens.

---

## Layout

### Spacing

4 px grid (`AppSpacing`). Screen margin 18. Gaps between cards 10-14.

### Radii

| Element | Radius |
| --- | --- |
| Rows inside a card | 0 (the card clips them) |
| Metric tiles, list cards | 22 |
| Hero cards ("Kairo sugiere", "Ahora") | 28 |
| Sheets | 30 top |
| Segmented control | 14 track, 11 thumb |
| Buttons, chips, tab bar | capsule |
| Avatars | circle |

### Elevation

Cards: `0 1 2 rgba(18,20,23,.04)` plus `0 12 32 rgba(18,20,23,.06)` for the hero only; other cards are flat white on Niebla. The tab bar and sheets get `0 12 32 rgba(18,20,23,.24)`. No other shadows.

### Touch targets

Minimum 44 × 44 for everything tappable, including icon buttons and check circles (draw 28, hit 44).

---

## Navigation

`ShellScaffold` uses `KairoTabBar`: Hoy (`/dashboard`), Planear (`/calendar`), Muro (`/social`) and Yo (`/profile`), with ＋ opening the task form. The full task list is Planear → Lista (old `/tasks` and `/dashboard/tasks` links redirect there). A floating `ink` capsule (64 px high, 18 px from the sides, 26 px from the bottom). Five slots:

1. **Hoy** · 2. **Planear** · 3. **＋** (lime circle, opens the create sheet) · 4. **Muro** · 5. **Yo** (avatar)

The active tab is a `#262A30` pill with a lime icon and label; inactive tabs are icon-only in `onInkSecondary` with an accessibility label. The pill morphs between tabs with the `smooth` spring.

---

## Components

Shared components live in `lib/core/widgets/` and are listed in the debug `/gallery` route: `KairoButton`, `KairoChip`, `KairoSegmentedControl`, `KairoCard`, `KairoEntrance`, `KairoTabBar`, `GroupedSection`, `showKairoSheet`. Screens adopt them from V4 on.

### Cards and lists
- `KairoCard` styles: `tile` (white, 22), `hero` (white, 28, soft elevation), `ink` (dark accent, 28).
- White card, radius 22, rows separated by 1 px `separator` hairlines (`#E1E4E0` light); no card per row.
- Row: 28 px check circle (2 px ring in the priority color), title (`body`), meta line with priority dot + label + time (`subheadline`, secondary).

### Hoy
- `TodayPage` (`features/dashboard/presentation/pages/`) reads `TodaySummary` (domain, pure): overdue + today pending, done today, streak, next timed task, Kairo's suggestions.
- Metrics are streak, overdue and % of the day; focus time joins them once Focus records sessions (V6).

### Kairo hero (Hoy)
- White card, radius 28: Kairo (132 px) on the left; "Kairo sugiere" chip (`tintSoft` / `tint`), one-sentence suggestion (`bodyMultiline`), and a segmented progress bar (one segment per task, `tint` when done).

### "Ahora" card
- `ink` card, radius 28: lime chip "Ahora · en 18 min", title in `onInk`, meta in `onInkSecondary`, lime "Enfocar" capsule.

### Metric tiles
- Three white tiles: icon (streak flame in `apricot`, clock in `tint`, check in priority-medium blue), value (22/800, tabular), label (`caption1`, secondary).

### Buttons
- **Primary:** `ink` capsule, `onInk` text, 52-56 px.
- **Accent:** `lime` capsule with `onLime` text, only on `ink` surfaces.
- **Outline:** white capsule, 1 px `separator`, `label` text.
- **Disabled:** `fill` background, secondary text, plus a reason ("Escribe qué quieres hacer").

### Chips and segmented control
- Chips: capsule with a 1 px outline; selected is inverted (`label` fill, `background` text) so it stands out in both themes. Use `KairoChip.foreground` for leading icons and dots.
- Segmented control: `fill` track, white thumb with a soft shadow that slides between options.

### Sheets
- Radius 30 top, grabber, background dimmed to 50%.

### Task form

- **"No publicar":** a switch under the optional sections, off by default, only on your own tasks.
- `TaskFormSheet`: Cancel and title on top; a large title field with Kairo's head peeking over its line (watching while you type, happy once there is a title); optional sections as chips (Cuándo, Prioridad, Con alguien); a full-width `ink` button at the bottom that names what it creates ("Crear tarea · Mañana 9:00"), or says what is missing. Kairo peeks over the top edge and reacts to typing.

### Task rows and detail
- **Swipe right:** Completar at the edge, then Con foto; a full swipe completes. **Swipe left:** Eliminar at the edge, then Editar. `SwipeActions` takes both sides as lists, the full-swipe action first. Every action is also a semantics action.
- **Hoy's Algún día card** uses the same rows, so it has the same gestures.
- **Detail:** three round buttons under the title (`TaskQuickActions`): Completar or Reabrir, Con foto, and Darle un día when it has no date. The sheet scrolls.

### Racha
- **View (`/dashboard/streak`):** current and best streak on `ink` with Kairo, the week strip, and a month calendar.
- **Celebration:** full screen when the day is earned: Kairo hops, the number rolls up, apricot confetti; a lime ring at 7, 30, 100 and 365.
- **Lost streak:** full screen on `ink`, once per lost run: a grey flame with smoke, the number rolls down to 0, Kairo sad. "Empezar una nueva" opens a new task. The copy never blames.

### Focus screen
- Dark whatever the theme (`AppTheme.dark`). A lime ring (up to 310 px) drains clockwise with a dot at its head and a halo that breathes while running; Kairo inside the ring (focused while running, happy when done) above the `timer`; four round pills; reset, play/pause (lime, 84 px), +5.
- No task yet: "¿En qué te enfocas?" lists today's pending tasks first, plus "Solo enfocarme". Hoy's "Enfocar" opens it on its task.
- `FocusSession` (domain, pure) stores the end time, so backgrounding never desyncs the countdown. 4 rounds of 25 min, 5 min rests and a 15 min rest after the fourth. `FocusCubit` is a lazy singleton, so leaving the screen keeps the session; the phase-end notification goes through the `FocusAlarm` port.
- When a phase ends: "Tomar descanso" or "Completar tarea" after focus; "Siguiente ronda" after a rest.

### Muro
- **Header:** the large title "Muro" and a round Amigos button (`KairoRoundButton`), with an apricot dot while a request waits.
- **Above the cards, only when there is one:** friend requests, one line for who is focusing ("Leo está en foco · 12 min"), and once, for whoever shares only how many, a card that offers to share which ones.
- **Cards** (`FeedCard`), one per achievement, with the avatar, the name, when, and three dots on other people's:
  - task: a `tint` check, the title, its goal and the photo at 16:9;
  - goal: the same with Kairo happy;
  - streak: an `ink` card with the number in lime;
  - day: a large `tint` number and "Solo se ve cuántas". It says the day, never the hour.
- **Reactions** (`ReactionBar`), at the foot of each card: up to three faces (`ReactionPile`) with a line ("Luis y 3 más") that opens who they were, and the button. My own cards have only the line.
  - Five: Pata (Kairo's paw, lime on `ink`), Bien hecho (happy), Vas con todo (focused), Cariño (a heart) and Descansa (asleep), all drawn by `ReactionFace`.
  - Tap leaves a paw or takes mine back. Holding opens the tray (`ReactionTray`) under the card, or over the button at the foot of the screen, and dims the rest; slide and let go, or tap one. A screen reader gets the five as actions.
  - The labels of the tray stay at 12 px with large text, because five must fit in one row; the button then shows the choice at full size.
  - The sheet (`ReactorsSheet`) lists the people I know, each with their face, and "y 3 personas más". Tapping one opens their profile.
- **"Hay novedades":** an `ink` capsule over the list, next to the title, or under it on narrow screens and with large text. The list never moves by itself.
- **States:** loader, no friends, nothing yet, offline with nothing stored, and a retry in place of a next page that failed.

### Amigos
- **Header:** the number of people above the large title "Amigos", a round back button and one to add a friend (`KairoRoundButton`).
- **Requests:** each pending request is an `ink` card ("Mateo quiere unirse", @username) with three dots (report or block), decline (raised ink) and accept (lime) buttons. With large text the buttons go under the name.
- **Friends:** a white card with a horizontal row of avatars. Initials sit on the friend's calendar tone (`PersonAvatar`; a friend without a color gets a tone from their id). Tapping one opens their [profile](#profile), and its three dots the sheet: pick one of the five tones, "Crear tarea juntos", "Eliminar amigo" (with a confirmation), or "Reportar" and "Bloquear".
- **"Haciendo juntos":** one card per unfinished shared task, soonest first, undated last. Each card has a progress ring (no steps yet, so it follows the status: 0, ½, done), when it is and with whom, and stacked faces. Its buttons are **Empujoncito** (outline; "Enviado" once sent) and **Enfocarnos** (`ink`, opens Focus on the task). Below 1.3× text the buttons sit side by side, above it they stack.
- **Add friend:** a sheet that searches by username (debounced 300 ms). Each result shows its relation: add, pending, accept, or already friends, and the same three dots.
- **Grupos:** a section under the friends, with one row per group: a rounded square with its initial on its tone (`GroupAvatar`; people are circles), its name and how many people. "Nuevo grupo" sits by the title, and "Tengo un enlace" is the last row. An invitation is an `ink` card, like a friend request.
- **A group's page** (`GroupHeader`), on `ink` up to the top edge: back, three dots, the name large, how many people, their faces one over the other (at most five places; the last says how many more) and "Invitar" in lime for whoever can. Below, the people: "A cargo" and "Admin" as chips, three dots on friends. Anyone else opens a sheet with what I can do about them.
- **Joining:** the sheet shows the group, who of my friends is in it and what they will see of me, and only then "Unirme".
- **Report sheet:** one sheet for a profile, a photo, an activity or a group (which has no switch to block): a question as the title, four reasons as radio rows (a note only for "Otra cosa"), a switch to block the person too, and "Enviar reporte". The answer is a snackbar; if the sheet underneath stays open, an alert on top of it.
- **Nudges:** a nudge inserts one `nudges` row per other person on the task. A trigger notifies them, in the language of each device. The database allows one per sender, recipient and task every 30 minutes; a repeat comes back as "Ya le diste un empujoncito hace poco".
- **Data:** `SocialBloc` (friends, requests, search, nudges) talks to `FriendsRepository`. Writes are optimistic and roll back with a snackbar; realtime changes to `friendships` reload the page (debounced).

### Novedades and the banner
- **Inbox:** white grouped cards by day (Hoy, Ayer, Esta semana, Antes). Each row has the person's avatar with a small `ink` badge of what happened, a title (bold while unread), what it is about, the time and a `tint` dot. Swipe left marks it read; "Marcar todo" is in the header. Empty, Kairo sleeps.
- **Banner:** a white card that springs in from the top while the app is open, with the same avatar and words. Tap opens, swipe up dismisses, it leaves after 5 s. With reduced motion it fades; with a screen reader it is announced and stays.

### Profile
- **Header** (`PersonHeader`), on `ink` up to the top edge: back, avatar, name and @username, and three dots that open the friend's sheet. Under it the streak in large lime numbers, the week's total, and a bar per day from Monday to Sunday, today in lime. With large text the total goes under the streak. While nothing has arrived, its room stays empty.
- **Fotos:** the last three, and "Ver 18" for a grid of all of them (`PersonPhotosPage`). Without photos there is no section.
- **Actividad** (`PersonRow`): one row per achievement, with its mark or photo, the title, its goal and when, and the faces of its reactions. Tapping it opens the `FeedCard` of the Muro in a sheet.
- **Less, when they share less:** at "Solo cuántas", a row per day and no photos; at "Nada", the streak, the total and Kairo asleep next to "Noa no comparte su actividad".
- **States:** loader, nothing yet, offline with nothing stored, "Este perfil no está disponible", an error with a retry, and a retry in place of a next page that failed.

### Yo
- **My profile:** the page of [Profile](#profile) with a gear for Ajustes, which opens the settings. Between the header and the photos, a Kairo row (a small Kairo in today's mood and his line) and one for Metas. My name opens the edit sheet, and the streak its own view.
- **What friends see:** under "Actividad", a line says it ("Tus amigos ven solo cuántas") and opens that setting. A crossed eye marks each row they get nothing of: not published, or removed by a review. Rows that only count are not marked.

### Ajustes
- **Grouped sections (iOS Settings style):**
  - **Cuenta:** edit profile, my color (the five calendar tones), the calendar visibility switch, and who sees your activity: a sheet with three options (Todo, Solo cuántas, Nada), where the first two show an example of what friends get. "Personas bloqueadas" opens a page with each person and "Desbloquear".
  - **Preferencias:** appearance and language as segmented controls, and notifications in a page of their own: a row per topic with its level (Todo, Solo en la app, Nada), quiet hours, and hidden content.
  - **Accesibilidad:** reduce motion, haptics, and text size.
  - **Acerca de:** version, source code, author.
  - **Cerrar sesión:** in red.
- **Accessibility preferences:** `PreferencesService` stores them on the device and `KairoApp` applies them over the system ones. In-app reduce motion adds to the OS setting (it never turns it off). A chosen text size, from 85% to 200%, replaces the system scale. Haptics reuse `HapticsService.enabled`.
- **Data:** `ProfileCubit` talks to `ProfileRepository` (profile, edits with photo upload, color, visibility of the calendar and the activity). Color and visibility apply at once and roll back if the server fails. Saving the edit sheet checks the name and, only when it changed, the username (3–30 characters: `a-z 0-9 . _ -`), and reports a taken username inline.
- **Kairo (`/profile/kairo`):** a large Kairo in today's mood; tapping him changes his line and long-pressing starts Focus. Below are buttons for twelve of his cat things (from standing up to showing his belly) and a "Qué hace y cuándo" list.

### Login and onboarding
- **Login:**
  - **Ways in:** on Niebla, Kairo sits above a greeting for the time of day and one line ("Entra para seguir donde lo dejaste."). At the bottom: Continuar con Apple (iOS only, black or white per Apple's guidelines), Continuar con Google (outline), Continuar con correo (plain), and the consent line that opens the privacy policy.
  - **Email sheet:** a white sheet slides up with a segmented Iniciar sesión / Crear cuenta switch, filled fields with autofill, an `ink` primary button and the consent line. Kairo shrinks above it; a round back button (and the system back) returns to the ways in.
  - **Kairo reacts:** he glances over when the form opens or you tap him and closes his eyes while you type a hidden password ("No miro, lo prometo." in `tint`). He concentrates while signing in, looks sad and the sheet shakes on an error, and hops before going to Hoy.
- **Tour:** four steps (hola, un momento a la vez, foco, juntos). Story bars on top fill up to the current step; Omitir jumps to the last step and hides there. Each step is a live vignette that plays once as it comes into view (Kairo glances over; a task under "Ahora" gets checked and slides away; the lime ring draws itself; a shared task fills up and a friend's nudge pops in), with a large left-aligned title and one line below. A round back button joins the `ink` Continuar / Empezar button from the second step. Reduced motion shows each vignette's final frame.

### App icon and launch screen
- **Icon:** Kairo peeking up from the bottom edge on `ink`: ears with the orange and black patches, green eyes, pink nose, and a soft rim so the black ear reads on ink. Sources in `assets/icons/app_icon.svg` and `tool/brand/app_icon_foreground.svg` (Android's adaptive foreground on `#121417`); `flutter test tool/brand/render_icons_test.dart` renders the PNGs, then `dart run flutter_launcher_icons`.
- **Launch screen:** the icon as a 96 pt rounded tile on Niebla (`#0E1012` in dark mode) on iOS; on Android the same background, with the adaptive icon from Android 12.

---

## Kairo, the cat

Redesigned in V 02.11.00 ("Bolita", [spec](../specs/groups-goals/SPEC-kairo-redesign.md)): rounder and heavier, a small face low on a very fluffy body, short legs.

- **Look:** a chubby, very fluffy calico drawn in code. White fur with orange and black patches, green-yellow eyes, pink nose, a thick orange tail with a black tip. The outline is made of tufts of uneven length. At 80 pt and below there are fewer tufts and thicker features. Colors live in `MascotPalette`.
- **Progress:** a thin white line runs along the tail with the day's progress.

### Moods

Each one has its own silhouette. `MascotMoodResolver` (domain, pure) decides which.

| Mood | When | Pose |
| --- | --- | --- |
| `idle` | Tasks to do | Sitting, relaxed |
| `focused` | A focus round runs | Paws tucked in, eyes half closed, almost still |
| `happy` | Today is done | Sitting tall, eyes closed in arcs, tail up |
| `worried` | From 20:00 with the streak at risk: there is still time | Low, ears to the sides, tail around his paws, looking at you |
| `sad` | The streak was lost, or sign-in failed | Lying down, chin on his paws, wet eyes, no anger |
| `sleeping` | Night or a rest day | Curled up, tail over his nose |

### Life and reactions

- **On his own:** belly and chest breathe, he blinks (sometimes twice), and every 2.5 to 5.5 s he does a cat thing: look, one ear, tail, slow blink, knead, groom, yawn, stand, stretch, scratch, loaf, chase his tail, show his belly. Each mood has its own list, the big ones are rare, and none of the last four repeats.
- **Tap:** his eyes follow the finger, an ear twitches and he answers with a small cat thing; three taps in a row make him purr. Asked for something on his page while lying down, he gets up, does it and lies down again.
- **Petting:** a sideways drag. He leans in, closes his eyes and purrs with a soft haptic (off with the haptics switch). Only where he answers taps, and never on a vertical drag, so lists and pages keep scrolling.
- **A task completed:** a crouch, a hop and a heavy landing. The last task of the day, a streak milestone and a finished goal get a somersault (`bigHops`).
- **Back after three hours:** a slow blink.
- **Changing mood:** he gathers himself low, then lies down or gets up.
- **Accessibility:** a semantics label per mood. Reduced motion shows one still pose per mood: no breathing, behaviors, hops or petting.

### Implementation

`lib/features/dashboard/presentation/widgets/mascot/`:

- `MascotPose`: a flat list of numbers indexed by `MascotPart`, body and tail outlines included, so any posture blends into any other. `edit` changes it through a `MascotDraft`.
- `MascotController`: one spring per number (heavy body, quick face, loose squash), the jump, petting, blinks, breathing and `lag`, how far fur and belly trail a move.
- `MascotBehavior`: pure timelines that start and end on the pose they were called from. `MascotBehaviorScheduler` picks them; it takes time in seconds and an injected `Random`.
- `MascotTransition`: the step between sitting and lying.
- `MascotPainter` and `painter/`: palette, brush, fur, body, head and tail.
- `KairoMascot`: the widget (gestures, haptics, semantics). `KairoPeek`: his head over the line of a form.
- `MascotScenePainter` and the `highFive`, `purring` and `wow` postures: drawn for the social modules, not used by any screen yet.

The debug `/gallery` route shows every mood and triggers each behavior.

---

## Motion

Springs live in `lib/app/theme/app_motion.dart` (`KairoSpring.smooth`, `snappy`, `bouncy`); widgets read `context.motion`, which turns into 150 ms cross-fades under reduced motion.

| Pattern | Spec |
| --- | --- |
| Entrance | Cards rise 12-16 px and fade in, 60 ms apart (`smooth`) |
| Press | Scale to 0.95, release with `snappy` |
| Selection | Pills and segmented thumbs slide (`smooth`) |
| Complete task | Check draws (400 ms), row slides right and fades, Kairo hops (`bouncy`), `lightImpact` |
| Sheet | Rises with `smooth`; background dims and scales to 0.94 |
| Focus ring | Drains linearly, one step per second |

Haptics: `selectionClick` for pickers and segments, `lightImpact` for completing a task, `mediumImpact` for the streak celebration.

---

## Accessibility Checklist

- [ ] Text meets 4.5:1 (enforced by the color test); `apricot` and `lime` never carry text on light surfaces.
- [ ] Every icon-only control has a semantics label or tooltip.
- [ ] Targets are at least 44 × 44.
- [ ] Layouts hold at 200% text (goldens include a large-text variant).
- [ ] Priority, sharing and state never rely on color alone.
- [ ] Reduced motion (system or in-app) stops ambient motion and replaces springs with cross-fades.

---

## Internationalization

All copy goes through `context.l10n` (`lib/l10n/app_en.arb`, `app_es.arb`). Dates, weekdays and times use `MaterialLocalizations` and respect the 24-hour setting.

---

## Implementation Guide

### Colors

```dart
final colors = context.appColors;
Container(color: colors.surface);
Text('Ahora', style: TextStyle(color: colors.onInk));
```

### Typography

```dart
Text('Pendientes', style: context.typography.title2);
Text(meta, style: context.typography.subheadline.copyWith(
  color: context.appColors.labelSecondary,
));
```

### Adding a component

1. Build it in `lib/core/widgets/` from tokens only (no raw hex, no raw font sizes).
2. Add it to the debug `/gallery` route.
3. Add golden tests (light, dark, 200% text) under `test/goldens/`.
