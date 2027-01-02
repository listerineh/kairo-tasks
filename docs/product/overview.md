# Product overview

| | |
| --- | --- |
| **Purpose** | What Kairo is, who it serves, and what it does today |
| **Audience** | Anyone new to the product: engineers, reviewers, partners |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

## What Kairo is

Kairo is a task app for iOS and Android built around **today**. You plan your day, focus on one thing at a time, and do things together with friends. A calico cat, also called Kairo, reacts to how your day is going and suggests what to do next.

The name comes from the Greek *kairos*, the opportune moment.

## Who it is for

- **People who get overwhelmed by long lists**, including people with ADHD or autism: Hoy shows only today, focus is one task at a time, and nothing nags.
- **Friends and couples who share chores and plans**: shared tasks, gentle nudges, and each other's calendars.

## Principles

| Principle | In practice |
| --- | --- |
| Calm, not noisy | A quiet palette, one dark accent surface per screen, motion that answers an action |
| One thing at a time | Hoy instead of a backlog; Foco for a single task |
| Accessible by default | 44 pt targets, 200% text, reduced motion, haptics that can be turned off, labels on every control |
| Works anywhere | Offline first: everything you see is on the phone, and changes sync later |
| Private by default | Calendars are private unless you open them; friends get how many tasks you finish, not which, unless you choose otherwise; photos are stripped of location |

## Navigation

Four tabs and a create button in a floating bar: **Hoy · Planear · ＋ · Muro · Yo**.

## Capabilities

| Area | Capability | Since |
| --- | --- | --- |
| **Hoy** | Kairo with a suggestion, streak, overdue count and day progress | 2.0 |
| | "Ahora" card with the next timed task and one-tap focus | 2.0 |
| | Pending and done today; goals for today; Algún día strip | 2.0 – 2.6 |
| | Search across every task | 2.7 |
| **Racha** | Its own view with the week and a month calendar; full-screen celebration and milestones (7, 30, 100, 365) | 2.10 |
| | "Se apagó la racha": shown once when a run of two days or more is lost, without blame | 2.10.2 |
| **Tasks** | Title first; date, time, priority, goal and sharing as optional chips | 2.0 – 2.6 |
| | Swipe right to complete (with undo) or complete with a photo; swipe left to edit or delete; long-press menu | 2.0 – 2.10.2 |
| | Quick actions in the detail: Completar, Con foto, Darle un día | 2.10.2 |
| | Complete with a photo | 2.8 |
| **Planear** | Day and week hour grid (pinch, tap to create, drag to reschedule), month with agenda | 2.0 |
| | Lista: every task by segment, with search and priority filter | 2.7 |
| | Friends' tasks in their tone; private calendars show "Ocupado" (busy) | 2.0 |
| **Goals** | Goals that group tasks, with bead progress, due dates and tones | 2.6 |
| **Foco** | Four 25-minute rounds with rests, +5 minutes, survives backgrounding | 2.0 |
| **Muro** | What friends achieve, one card each (tasks, goals, streaks, or only how many), within what each person shares; "Hay novedades" when there is more | 2.15 |
| | Reactions: a paw with one tap, four more by holding, and one calm notice per card for its author | 2.16 |
| | Amigos, one tap away: friends and requests, shared tasks with progress, nudges, a tone per friend | 2.0 |
| | "En foco": which friends are focusing right now | 2.9 |
| **Profiles** | A friend's streak, week, photos and activity, within what they share | 2.17 |
| **Groups** | Up to 20 people, friends or not, with a page and someone in charge; invite a friend or share a 7-day link | 2.18 |
| **Yo** | My profile, with everything I did and what my friends see of it | 2.17 |
| | Kairo's page | 2.0 |
| | Ajustes, behind the gear: edit profile, appearance, language, accessibility, notifications | 2.0 |
| | Who sees your activity (Todo, Solo cuántas, Nada), and "No publicar" on a task | 2.13 |
| **Safety** | Report a person or a photo; block someone, both ways and without telling them; Personas bloqueadas in Ajustes | 2.14 |
| **Notifications** | Novedades, an inbox shared by every device; pushes for shares, requests, nudges and completions; a banner while the app is open; topics, quiet hours and hidden content; a streak warning at 23:00 while the day is not earned; soft reminders | 2.0, 2.12 |
| **Offline** | Tasks, goals and photos fully; everything else read-only from cache | 2.3 – 2.8 |
| **Sign in** | Email, Google and Apple | 2.1 |
| **Languages** | Spanish (default) and English, switchable without a restart | 1.4 |

The full history is in the [changelog](../../CHANGELOG.md); what comes next is in the [roadmap](roadmap.md).

## Platform

Flutter 3.47 on iOS and Android, with Supabase for Postgres, Auth, Realtime, Storage and Edge Functions, and Firebase Cloud Messaging for push. See [architecture](../engineering/architecture.md).
