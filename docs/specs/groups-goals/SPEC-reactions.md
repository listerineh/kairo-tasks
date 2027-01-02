# Spec: `reactions`

> Module of [MAP.md](MAP.md). Status: **approved and built** (2027-01-01, `V 02.16.00`), with the three recommended answers. Architecture: [ADR 0009](../../adr/0009-social-activity-feed.md), points 6, 8, 11 and 12. Design: "Tarjetas", chosen 2026-12-31 on the canvas board "Muro" (drawing "Reaccionar").

## Objective

Let people cheer a friend's achievement with one tap, and let its author know without being interrupted.

**Users:** anyone who sees a friend's card in the Muro. **Done means** that a reaction shows at once, arrives even if it was made offline, and that the author gets one calm notification per card, not one per person.

## What exists today (reviewed 2027-01-01, `V 02.15.00`)

| Area | Today | Consequence |
| --- | --- | --- |
| Cards | Task, goal and streak cards have a row in `activities`; a day card ("5 tareas") is computed and has none | Reactions need two kinds of target (section 2) |
| Checking again | A task keeps the same activity row when it is checked again, even on another day | Old reactions would pass to a new achievement (section 2) |
| Friends | My friends' friends are not my friends | Showing every name would reveal who knows whom (section 3) |
| Notifications | `private.notify` counts repeats of the **same** person; the queue can wait, and a message whose notification is gone is not sent | Several people on one card need a rule of their own (section 4) |
| Older apps | An unknown notification type reads as `system`; extra columns in the feed are ignored | They keep working, with a generic notification |
| Offline | Three outboxes, one per kind of change | Reactions get a small one (section 5) |

## Proposal

### 1. Reacting

| Key | Spanish | Drawn as |
| --- | --- | --- |
| `paw` | Pata | Kairo's paw, lime on ink |
| `cheer` | Bien hecho | Kairo happy |
| `power` | Vas con todo | Kairo focused |
| `love` | Cariño | A heart |
| `rest` | Descansa | Kairo asleep |

- **Tap** the button: a paw. Tap again: it is removed, whichever reaction it was.
- **Hold** it: a tray with the five. Slide to one and let go, or let go and tap one. Choosing another replaces mine.
- One reaction per person and card. There is no button on my own cards.
- The button then shows my reaction and its name. Feedback is a small spring and a light haptic; with reduced motion, only the change.
- **Without holding:** a screen reader offers the five as actions of the button, so nothing depends on the gesture. Each target is at least 44 px.

### 2. What a reaction belongs to

- A task, goal or streak card: its activity. A day card: that person and that day.
- I can react only to a card that the server would show me now. The check is the one the feed uses, not a copy of it.
- **Unchecking** a task hides its card and its reactions. Checked again the same day, both return. Checked again **another day**, it starts from zero.
- Reactions to a day card stay with the day. They never move to its tasks if the person later shares everything.
- **Blocking** deletes the reactions between both people. When a friendship ends, they stop counting for everyone.
- Deleting the task, the goal or either account deletes them.

### 3. Who sees what

Each card shows up to three reactions and a line:

| Who reacted | Line |
| --- | --- |
| A friend of mine, alone | "Luis" |
| Friends of mine and others | "Luis y 3 más" |
| Nobody I know | "3 personas" |
| Only me | "Tú" |

The author sees every name. Anyone else gets only the names of their own friends; the server sends the others as a number. Someone I blocked, or who blocked me, is not even counted.

Tapping the line opens a sheet with the people I may see, each with their reaction, and "y 3 personas más".

### 4. Telling the author

A new notification type, `reaction`, in the category **Amigos**, so the existing setting and quiet hours apply.

- **One row per card** in the inbox: "Ana y 3 más reaccionaron", with the task, goal or streak below. New people update it while it is unread. Tapping it opens the Muro.
- **The push waits two minutes.** By then it can count several people, and a reaction that was removed sends nothing.
- **At most one push an hour per person**, for all their cards. The inbox still has the rest.
- Changing one reaction for another tells nobody again.
- For a day card it says "tu día", because the friend does not know which tasks they were.
- "Ocultar contenido" hides the title, as in every other push.

### 5. Offline

- A reaction shows at once and waits in a table of its own, **one row per card with the last choice**, so tapping five times sends one change.
- It is sent when the connection returns. If the card no longer exists or is no longer visible, the reaction is dropped without a message.
- Waiting reactions are laid over the stored page and over each new page.
- Other people's reactions refresh with the Muro. They do not make "Hay novedades" appear.

## Tech stack

Flutter 3.47, flutter_bloc, drift (schema v5); Supabase Postgres and the existing `pgmq` queue. No new dependencies.

## Commands

```bash
flutter analyze
flutter test
supabase db reset && supabase test db
deno test --allow-read=supabase/migrations supabase/functions/push
```

## Project structure

- `supabase/migrations/`: one, with the following.
  - `public.activity_reactions`: who, which card (`activity_id`, or `actor_id` and `day`), which reaction, when. Closed to the app: no direct reading or writing.
  - `set_reaction`, `remove_reaction` and `get_reactions` (the sheet).
  - `get_feed` with my reaction, the totals and the names I may see.
  - The `reaction` type and its grouping and limit.
- `supabase/functions/push/templates.ts`: its words in both languages.
- `supabase/tests/database/11_reactions.test.sql`.
- `lib/features/feed/`: the reaction on each card, the button, the tray, the sheet and the outbox.
- Docs: data model, privacy, offline sync, design system, overview, roadmap, MAP, ADR 0009, `AGENTS.md` (notifications table), changelog (`V 02.16.00`).
- Canvas: the sheet with who reacted is new, so it is drawn before building it. At the end, the real screens replace the drawings.
- `supabase/seed/local_people.sql`: some reactions.

## Code style

As the rest of the feed. The target is a type, so a card cannot be confused with a day:

```dart
sealed class ReactionTarget extends Equatable {
  const ReactionTarget();
}

final class ActivityTarget extends ReactionTarget { /* activityId */ }
final class DayTarget extends ReactionTarget { /* actorId, day */ }
```

A reaction from a newer server that this version does not know counts in the total and is drawn as a paw.

## Testing strategy

- **pgTAP:** reacting to a card that I cannot see, to my own, without an account and after a block; one per person; each rule of section 2; the names each viewer gets; one inbox row per card; the two minutes, the hourly limit, a removed reaction and quiet hours.
- **Dart:** several taps send one change, a dropped reaction, waiting ones over a new page, an unknown reaction, and the drift migration from every earlier version.
- **Widgets and goldens:** the button, the tray and the sheet, in light, dark and at 200% text; the actions for screen readers; reduced motion.
- **Speed:** a page of the feed stays under 50 ms with 10,000 activities and 50,000 reactions.

## Boundaries

- **Always:** check on the server that I can see the card; show the change before sending it.
- **Ask first:** applying the migration to production, and deploying the `push` function. The function goes first, so the new type never arrives without words.
- **Never:**
  - send the name or id of someone who is not a friend of the reader, except to the author;
  - send a push per reaction;
  - show a ranking, or a count of reactions per person.

## Success criteria

1. A tap shows the paw in under 100 ms, with or without a connection.
2. A reaction made offline reaches the server after the connection returns, once.
3. Five friends react to a card within two minutes: the author gets one push and one inbox row.
4. Reacting and removing it within two minutes sends nothing and leaves nothing in the inbox.
5. Someone who is not a friend of a person who reacted never receives their name or id.
6. The five reactions can be used with VoiceOver and TalkBack.
7. An installed app from before this module keeps working.

## Rollback

A new migration that restores `get_feed`, removes the three functions and turns off the push of `reaction`. The table stays, so no reaction is lost.

## Not in this module

Comments, reactions with text or custom emoji, reactions to photos on their own, reactions in the profile (they come with `social-profile`), and live updates of other people's reactions.

## Decided while building

- **One banner per card.** With the app open, the second person on an unread card updates the line without another banner.
- **The hour counts from the push.** A reaction taken back before its push does not use it up.
- **Streak cards** of a friend take reactions as any other.

## Questions, answered by the owner (2027-01-01) as recommended

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | Who sees the names of the people who reacted? | The author, all of them. Everyone else, only their own friends, and the rest as a number. The cost is that "3 personas" says less |
| 2 | Can people react to "5 tareas completadas"? | Yes. Almost everyone starts at "Solo cuántas", and otherwise their cards would get no reactions |
| 3 | How often should the phone notify? | At most once an hour, with everything in the inbox. Without a limit, a good day could mean ten pushes |
