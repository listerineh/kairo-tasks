# Spec: `feed` (el Muro)

> Module of [MAP.md](MAP.md). Status: **built 2026-12-31, `V 02.15.00`**; approved the same day with the three recommended answers. Architecture: [ADR 0009](../../adr/0009-social-activity-feed.md), points 3, 4, 10 and 11. Design: "Tarjetas", chosen 2026-12-31 on the canvas board "Muro".

## Objective

Show people what their friends achieve, one card per achievement, newest first. Juntos becomes **Muro**.

**Users:** anyone with at least one friend. **Done means** that a friend's completed task shows up in the Muro with what that friend allows and nothing more, that it can be read without a connection, and that anything in it can be reported.

## What exists today (reviewed 2026-12-31, `V 02.14.00`)

| Area | Today | Consequence |
| --- | --- | --- |
| Reading | `get_feed` returns a page with every privacy rule applied; about 10 ms with 10,000 activities | The app only draws what it gets |
| My own rows | `get_feed` returns all of mine in full, even what no friend sees | My Muro would suggest that my friends see it (section 2) |
| Default setting | Everyone starts at "Solo cuántas" | At first the Muro is mostly counts (section 5) |
| Report and block | One sheet that already accepts an activity | Only the card's three dots are missing |
| Realtime | Private channels exist only for "En foco" | The "new activity" notice needs its own rule |
| Juntos | Requests, friends, "En foco" and "Haciendo juntos" on one page | They need a place next to the feed |

## Proposal

### 1. The page

| Place | What |
| --- | --- |
| Header | "Muro" and a round **Amigos** button, with a dot while a request waits |
| Top, only when there is one | The friend request card, as today |
| Top, only while someone is focusing | One line: "Leo está en foco · 12 min" |
| Feed | The cards of section 3, in pages of 30, more as you scroll |

**Amigos** opens a page with what Juntos has today: requests, friends and "Haciendo juntos". Notifications that open a friend, a request or a shared task go there.

### 2. My own activity

In the Muro I see myself **as my friends see me**: full cards at "Todo", one line per day at "Solo cuántas", nothing at "Nada", and never what is marked "No publicar" or older than the activity log. My complete record belongs to the profile (`social-profile`).

One difference stays: a task someone else shared with me shows its title to me, while friends who cannot see that task get it as part of a count.

### 3. The cards

| Card | Content |
| --- | --- |
| Task | Who and when, the title, its goal, and the photo if there is one |
| Goal | The same, with the goal's name and Kairo celebrating |
| Streak | The dark card: "Marta lleva 30 días seguidos" and the number in lime |
| Day | A large number: "5 tareas completadas", and "Solo se ve cuántas" (on mine, "Tus amigos no ven cuáles"). It does not say that the person chose it: a day also counts shared tasks that the reader cannot see |

- Tapping the photo opens it full screen. Tapping the person opens their sheet, until their profile exists. Tapping a task that I can open opens it.
- The three dots, on other people's cards: "Reportar esta actividad" and "Bloquear". A day card holds nothing to report by itself, so there it reports the profile.
- The paw and the reactions are not drawn until `reactions`: no button that does nothing.
- A reported card leaves at once. After a block, every card of that person does.

### 4. "Hay novedades"

When a friend publishes something, a pill appears at the top: "Hay novedades". Tapping it reloads and scrolls up. The list never moves by itself.

- A trigger on `activities` sends an **empty** message to the private channel `feed:<user id>` of each friend. Only that person can listen to it, and no app can write to it.
- It is sent only to friends who will see that card in full. Someone at "Solo cuántas" sends none: their line is rounded to the hour on purpose, and a message would give away the minute.
- At most one per person every minute, so a phone that syncs 20 tasks sends one.
- If sending fails, the task is saved all the same.
- The app listens only while the Muro is open. Opening it, pulling down and coming back online also reload it.

### 5. The first time

Someone still at "Solo cuántas" sees one card, once: "Tus amigos ven cuántas tareas completas, no cuáles", with **Compartir cuáles** and **Dejarlo así**. The first opens the existing setting; nothing changes without choosing it there.

### 6. Offline and loading

- The first page is kept on the device (`JsonCache`) and shown at once, then refreshed. Without a connection it stays, with the usual "Sin conexión" pill. Photos already seen show too.
- The stored page is replaced after a block, a report or the end of a friendship, and removed with the account.
- The links of a page's photos are requested together, in one call.
- States: loading (Kairo's loader), no friends (with "Añadir amigo"), friends but nothing yet, nothing stored and no connection, and a failed next page with a retry in its place.

## Tech stack

Flutter 3.47, flutter_bloc, drift; Supabase Postgres and Realtime Broadcast (`realtime.send`). No new dependencies.

## Commands

```bash
flutter analyze
flutter test
supabase db reset && supabase test db
```

## Project structure

- `supabase/migrations/`: one, with the change to my own rows, the trigger, its limit and the channel's rule.
- `supabase/tests/database/10_feed.test.sql`.
- `lib/features/feed/`: entity, repository, `FeedBloc`, the page and its cards.
- `lib/features/social/`: today's page becomes Amigos, at `/social/friends`; `/social` is the Muro.
- Docs: data model, privacy, architecture, offline sync, design system, overview, roadmap, MAP, ADR 0009, changelog (`V 02.15.00`).
- Canvas: the "Muro" board gets the real screens.

## Code style

As the rest of the app: a sealed type per card, so a new kind does not compile until it is drawn.

```dart
sealed class FeedItem extends Equatable {
  const FeedItem({required this.id, required this.actor, required this.at});
}

final class TaskItem extends FeedItem { /* title, goal, photo */ }
final class DayItem extends FeedItem { /* tasks, goals */ }
```

An unknown kind from a newer server is skipped, not an error.

## Testing strategy

- **pgTAP:** my own rows for each setting; who gets the message and who does not (counts, "No publicar", a shared task they cannot see, blocked, former friend); the limit per minute; nobody listening to or writing on someone else's channel; a completion saved even if sending fails.
- **Dart:** pages without repeats or gaps, stored page first, refresh after a block, unknown kinds, a failed next page.
- **Widgets and goldens:** each card, the page and its states, and Amigos, in light, dark and at 200% text.
- **Speed:** a page stays under 50 ms with 10,000 activities; completing a task with 50 friends does not get noticeably slower.

## Boundaries

- **Always:** decide on the server what each person sees; show the stored page before asking the network.
- **Ask first:** applying the migration to production.
- **Never:**
  - send a title, a name or an id in the "new activity" message;
  - hide on screen something that the server should not have sent;
  - send a push for a friend's activity.

## Success criteria

1. A friend at "Todo" completes a task, and the pill appears in my open Muro within 5 seconds; the card has its title, goal and photo.
2. A friend at "Solo cuántas" shows only counts, and the app never receives a title from them.
3. What I see of myself matches my own setting, with the one exception of section 2.
4. With no connection, the last page shows, photos already seen included.
5. Every card from someone else can be reported, and its author blocked, in at most three taps before the reason.
6. An installed app from before this module keeps working.

## Rollback

A new migration that drops the trigger, its function and the channel's rule, and restores `private.get_feed`. No data is lost.

## Not in this module

Reactions, profiles, comments, group activity, focus rounds in the feed, and pushes about friends' activity.

## Open questions

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | Where do friends and "Haciendo juntos" go? | To Amigos, one tap away. The Muro stays only for activity; the cost is one more tap to nudge someone |
| 2 | How do I see myself in the Muro? | As my friends see me, so there is no doubt about what is public |
| 3 | Should people at "Solo cuántas" be told that they can share more? | Yes, one card, once. Otherwise almost every Muro would be only numbers |
