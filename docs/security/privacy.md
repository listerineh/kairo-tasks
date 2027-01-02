# Privacy and data protection

| | |
| --- | --- |
| **Purpose** | What personal data Kairo keeps, where, who can read it, and how it is deleted |
| **Audience** | Security and privacy reviewers, store submissions, engineers adding data |
| **Last reviewed** | 2027-01-01, V 02.18.00 |

The public policy is at listerineh.dev/kairo/privacy. This page is the engineering view behind it. When a feature adds data, update this page, `ios/Runner/PrivacyInfo.xcprivacy` and the store answers in [store listing](../product/store-listing.md) in the same change.

## Data inventory

| Data | Where | Who can read it | Purpose |
| --- | --- | --- | --- |
| Email, name, username | Email: `auth.users`. Name and username: `profiles` | Name and username: any signed-in user (to find friends), except between two people when one blocked the other. Email: the user | Account, friend search |
| Avatar | `avatars` bucket (public URL) | Anyone with the URL, a blocked person included | Profile |
| Tasks, goals | `tasks`, `goals` | The owner; a task also its shared friends | The product |
| Task photos | `task-photos` bucket (private), `task_photos` | The owner, the task's shared friends and friends who see its activity in detail, through 1-hour signed URLs | Completing a task with a photo |
| Streak days | `streak_days` | The owner | The streak |
| Activity | `activities` (ids, time and day; no text), `activity_days` (counts) | The person. Friends: what `activity_visibility` allows, in the Muro | The activity log and its totals |
| Reactions | `activity_reactions` | Nobody directly. The author of the card gets every name; anyone else, only the names of their own friends and how many more | Cheering a friend |
| Who was told of news | `private.feed_pings`: two people and a time, no content | Server only | At most one message a minute; deleted within a day |
| Blocks | `blocks` | The person who blocked. The other is never told | Keeping two people apart |
| Reports | `private.reports`: who, about whom, the title or name as seen, the reason and a note | Whoever reviews, in the Supabase dashboard. The reported person never learns who it was | Moderation; closed reports are deleted after 90 days |
| "En foco" presence | Realtime only, never stored | Accepted friends, while a focus round runs and the setting is on | Showing who is focusing |
| Friendships, nudges | `friendships`, `nudges` | The two people involved | Social features |
| Groups | `groups`, `group_members`, `private.group_links`, `private.group_invites` | The people in the group: its name, and the name, username, photo and role of each. Whoever has a working link: the group's name, how many people, and which of their own friends are in it | Doing things together |
| Notifications | `notifications` (task title included), `notification_preferences` | The person they are for | The inbox and its settings; notifications are deleted after 90 days |
| Push devices | `private.push_devices`: token, platform, language, time zone, app version | Server only | Push notifications |
| Client logs | `logs` | Server only (service role) | Diagnostics (operation, error, device and app version); deleted after 90 days |
| Cached copies | `kairo.sqlite` and `photos/` on the phone | The app on that phone | Offline use |

**Not collected:** location, contacts, browsing history, health, financial data, advertising identifiers, or analytics events. Kairo does no tracking (`NSPrivacyTracking` is false).

## Protections

- **Row Level Security on every table.** The full matrix is in the [data model](../engineering/data-model.md#access-matrix). Helper functions that bypass RLS live in the `private` schema, which the API does not expose.
- **`profiles` holds only public data.** Every signed-in person can read it, so the email and the push token are kept out by a trigger, with pgTAP tests.
- **Notifications leave little behind.** The queue holds only an id, payloads carry ids, and nothing logs a title or a body. A push does pass through Firebase and Apple with its words; with "Ocultar contenido" on, they say only that there is news.
- **Photos leave no metadata.** Photos are resized on the device and re-encoded as JPEG without EXIF before upload, so no GPS position, device model or capture time leaves the phone. Only the compressed copy is uploaded.
- **Friendship needs both people.** What friends see (calendar, focus, activity) opens only when the person who was asked accepts; the server enforces it, not only the app.
- **Activity starts closed.** Friends get only how many (`counts`) until the person chooses otherwise, "No publicar" keeps a task out even of that number, and nothing completed before `V 02.13.00` is ever shown to them. The choice itself (`activity_visibility`) is in `profiles`, so any signed-in person could read it. The server decides all of it; the app never receives what it must hide.
- **"Hay novedades" says nothing.** The message is empty, only its person can listen, and someone who shares only how many sends none, because the minute would tell what their daily line rounds away.
- **I see what they see.** In the Muro my own cards are the ones my friends get, so nothing public is a surprise.
- **A profile shows no more than the Muro.** Its rows, its photos and how many there are come from the same server function. At "Solo cuántas" no title, photo or photo count is sent; at "Nada", only the streak and the week's total, never which days.
- **"Este perfil no está disponible" is one answer for everyone:** a stranger, someone removed and someone blocked get the same, so nobody learns which one they are. In my own profile, a crossed eye marks what my friends get nothing of.
- **A reaction does not reveal who knows whom.** My friend's friends reach my phone as a number, without a name or an id. Nobody can react to a card the server would not show them, and no count per person exists.
- **Blocking works on the server, both ways.** Neither person finds the other or gets anything of theirs through any table, function, file or channel, with pgTAP tests for each place. Nobody is told they were blocked.
- **Being in a group is not being friends.** People in a group get name, username and photo of each other, and nothing of their activity, calendar or profile. The app says so before joining.
- **A group link opens little and ends soon.** It is 128 random bits, lasts 7 days, and stops working when it is changed or someone is removed. It never reaches the logs. A wrong, expired or replaced link gets the same answer.
- **Reporting hides at once, for whoever reported.** The rest keep seeing it until it is reviewed, so one person cannot silence another. The notice to the reviewer carries no names or titles.
- **Private calendars stay private.** A friend's private calendar shows "Ocupado" (busy) blocks only.
- **Secrets stay out of the app and the repository.** The app holds only the Supabase anon key and a logs key. Service-role keys, the Firebase service account and signing keys live in Supabase secrets and GitHub secrets.
- **Transport:** HTTPS to Supabase and Firebase only. The app uses standard encryption and nothing beyond it (the export compliance answer).

## Deletion

| Event | Server | Device |
| --- | --- | --- |
| Delete a task | The row is deleted; shares, its photo row and its activity cascade | Its photo files are removed after the undo window |
| Remove a photo | The row and both files are deleted | The local copies are deleted |
| Take back a reaction | The row, and the line in the author's inbox if it was the only one | The waiting change, once sent |
| Block someone | The friendship, the shares and the reactions between the two, and the notifications about each other are deleted | Friends, calendar, tasks, photos and the Muro are fetched again, and the stored profiles deleted, so nothing of theirs stays |
| End a friendship | The row; activity and photos close at once | The stored profiles are deleted |
| Leave a group, or be removed | The membership, and the notifications about that group | The stored group |
| Delete a group | Its people, link, invitations and notifications | The stored group |
| Sign out | This phone is unregistered for pushes | Scheduled notifications and the icon badge go; cached rows stay for that account |
| Delete the account (Yo → Ajustes) | `delete-account` removes avatar and photo files, then `delete_account` removes the auth user, which cascades to every row they own, and deletes their logs. Their groups pass to the next person, or go if nobody is left. Reports about them go too; reports they sent stay without their name | Every cached table of that account, its outboxes and its photo files are removed |

Task photo files left by a failed delete are removed by the weekly `kairo-orphan-photos` job ([scheduled jobs](../operations/supabase.md#scheduled-jobs)).

**Known gaps:** a photo link already issued keeps working for up to 1 hour after a block or a removal. signing out with no connection cannot unregister the phone, so it can keep getting that account's pushes until someone signs in on it again. The lost-streak marker (`streak_lost_seen`: user id and a date) stays on the phone.

## Store declarations

| Store | Declared |
| --- | --- |
| App Store (privacy manifest) | Email, name, user ID, photos, other user content, crash data, other diagnostic data. All linked to the user, used for app functionality, none for tracking |
| Google Play (data safety) | The same categories; data encrypted in transit; users can request deletion in the app |

The texts to paste are in [store listing](../product/store-listing.md).
