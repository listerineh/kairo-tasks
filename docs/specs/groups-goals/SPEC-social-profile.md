# Spec: `social-profile`

> Module of [MAP.md](MAP.md). Status: **approved** (2027-01-01), with the three recommended answers; built 2027-01-01 (`V 02.17.00`). Architecture: [ADR 0009](../../adr/0009-social-activity-feed.md), points 4, 5, 7 and 11. Design: "La foto primero", chosen 2026-12-31 on the canvas board "Muro" (drawing "Perfil de un amigo").

## Objective

Give each person a page that shows what they have achieved: the streak first, then the week, the photos and the activity. A friend sees what its owner allows; I see my whole record.

**Users:** anyone, for their own; accepted friends, for each other's. **Done means** that a tap on a friend opens their profile with nothing they did not share, and that Yo opens mine, with the settings one tap away.

## What exists today (reviewed 2027-01-01, `V 02.16.00`)

| Area | Today | Consequence |
| --- | --- | --- |
| Reading | `get_profile_activity` gives one person's activity, the week and year totals and the streak, with every privacy rule applied. The app does not use it yet | It can change without breaking an installed app |
| The week's bars | It lists only the days of the current **year** | In the first week of January the bars would miss the days of December (section 5) |
| Photos | They come inside the activity, 30 rows at a time | "Ver 18" needs a count and pages of its own (section 5) |
| Reactions | `get_feed` has them, the profile does not | They are added here, as `reactions` left written |
| A friend | Tapping one opens a sheet: their color, "Crear tarea juntos", remove, report and block | It needs a place behind the profile (section 2) |
| Yo | A list of settings, with Kairo and Metas on top | The settings move behind a button (section 3) |

## Proposal

### 1. The page

| Place | What |
| --- | --- |
| Header, on `ink` | Avatar, name and @username; the streak in large lime numbers; the week's tasks and a bar per day, Monday to Sunday, today in lime |
| Fotos | The last three, and "Ver 18", which opens all of them in a grid. Without photos, the section is not there |
| Actividad | One compact row per achievement, newest first, 30 at a time |

- A row shows the title, its goal, when, and the faces of its reactions if it has any. **Tapping it opens the card of the Muro in a sheet**, with the photo, the reactions and the three dots to report. There is one card in the app, not two.
- The bars have their numbers for a screen reader ("Martes, 4 tareas"). With large text the week goes under the streak.
- No year heatmap, no goals in progress, and no comparison between two people.

### 2. A friend's profile

- It opens from their name or avatar in the Muro, from Amigos, from the list of who reacted and from "Ana aceptó tu solicitud". Its address is `/social/person/<id>`.
- The three dots open today's sheet, unchanged: color, "Crear tarea juntos", remove, report and block.
- What it shows depends on what they share:

| They share | Streak and week total | Bars | Photos | Activity |
| --- | --- | --- | --- | --- |
| Todo | Yes | Yes | Yes | Each achievement |
| Solo cuántas | Yes | Yes | — | One row per day, "5 tareas" |
| Nada | Yes | — | — | One line: "Ana no comparte su actividad" |

- **Only accepted friends have a profile for me.** For anyone else, and after a removal or a block, it says "Este perfil no está disponible", the same words in every case, so nobody learns that they were blocked.

### 3. Yo

- Yo is my profile. In place of the three dots there is a gear, **Ajustes**, that opens the settings of today, in the same order, at `/profile/settings`.
- Kairo and Metas stay in Yo, as two rows between the header and the photos.
- Tapping the streak opens the streak page; tapping my name or photo opens "Editar perfil".
- **I see everything I did**, also what my friends do not. Each row they get nothing of (not published, or removed by a review) has a small crossed eye; rows that only count do not. Under "Actividad" one line says what they get: "Tus amigos ven solo cuántas", which opens that setting.
- My own cards show who reacted, as in the Muro.

### 4. Offline and loading

- My profile and the friends' profiles already opened (the last 20) are kept on the device and shown at once, then refreshed.
- My streak comes from the device, as in Hoy, so both always agree. The rest of my profile is the last answer from the server: a task completed offline appears there once it is sent.
- A stored friend's profile is deleted after a block, the end of the friendship or a report, and replaced when they share less.
- States: loading (Kairo's loader), nothing yet, no connection and nothing stored, and a failed next page with a retry in its place.

### 5. On the server

One migration, without new tables:

- `get_profile_activity` adds `week_days` (the seven days, also across two years), the number of photos, my reaction and the reactions of each row, and, only on my own rows, whether my friends can see them. It stops sending the days of the whole year, which nothing uses.
- `get_profile_photos` gives the photos in pages, with the same function that decides the activity, so there is no second set of rules.

## Tech stack

Flutter 3.47, flutter_bloc, drift; Supabase Postgres. No new dependencies.

## Commands

```bash
flutter analyze
flutter test
supabase db reset && supabase test db
```

## Project structure

- `supabase/migrations/`: one. `supabase/tests/database/12_profile.test.sql`.
- `lib/features/feed/`: the profile's entity, repository and `PersonBloc`, next to the cards it reuses; the page, the header, the photo grid and the rows.
- `lib/features/profile/`: today's list becomes `SettingsPage`. The old addresses `/profile/notifications`, `/profile/blocked` and `/profile/kairo` keep working.
- Docs: data model, privacy, architecture, offline sync, design system, overview, roadmap, MAP, ADR 0009, store listing (where the settings are), changelog (`V 02.17.00`).
- Canvas: Yo with the gear, the two reduced profiles and the photo grid are new, so they are drawn before building them. At the end, the real screens replace the drawings.

## Code style

As the rest of the feed. What a friend shares is a type, so the page cannot draw a section that did not come:

```dart
sealed class PersonActivity extends Equatable {
  const PersonActivity();
}

final class SharedActivity extends PersonActivity { /* weekDays, photos, items */ }
final class TotalsOnly extends PersonActivity { /* nothing else came */ }
```

## Testing strategy

- **pgTAP:** each setting seen by a friend, a stranger, someone blocked and a former friend; the week of 1 January; photos and their count with "No publicar", a shared task, a reported and a removed one; reactions as in `get_feed`; the crossed eye equal to what a friend really gets.
- **Dart:** stored profile first, what deletes it, pages without repeats, and the streak of the device over the server's.
- **Widgets and goldens:** my profile, a friend's with each setting, the grid, the settings page and the states, in light, dark and at 200% text.
- **Speed:** the first page under 50 ms with 10,000 activities and 50,000 reactions. Measured locally: 20 ms with 200 photos, 34 ms with 1,667.

## Boundaries

- **Always:** decide on the server what each person sees.
- **Ask first:** applying the migration to production.
- **Never:**
  - say that someone blocked, removed or limited me;
  - send a count of photos or days that the viewer cannot see;
  - show followers, a ranking or a comparison between people.

## Success criteria

1. From the Muro, a friend's profile opens in one tap, and shows at once if it was opened before.
2. A friend at "Solo cuántas" never sends a title, a photo or their number, and one at "Nada" never says which days.
3. A stranger, someone blocked and a former friend get the same answer.
4. On 1 January the week's bars include the days of December.
5. Every setting of today's Yo is at most one tap further away.
6. An installed app from before this module keeps working.

## Rollback

A new migration that restores `get_profile_activity` and drops `get_profile_photos`. No data is lost.

## Not in this module

Public profiles, a biography, comments, the year heatmap, goals in progress on a friend's profile, and sharing a profile outside the app.

## Open questions

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | Where do the settings go? | Behind a gear at the top of Yo, as in most social apps. The cost is one more tap to reach them |
| 2 | What happens to today's sheet of a friend? | It opens from the three dots of their profile, as it is. The cost is one more tap for "Crear tarea juntos" |
| 3 | What does a friend at "Nada" show? | Their streak and the week's total, without days, as `activity-log` already decided. Hiding those too would leave an empty page |
