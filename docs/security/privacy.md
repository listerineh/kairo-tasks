# Privacy and data protection

| | |
| --- | --- |
| **Purpose** | What personal data Kairo keeps, where, who can read it, and how it is deleted |
| **Audience** | Security and privacy reviewers, store submissions, engineers adding data |
| **Last reviewed** | 2026-12-31, V 02.13.00 |

The public policy is at listerineh.dev/kairo/privacy. This page is the engineering view behind it. When a feature adds data, update this page, `ios/Runner/PrivacyInfo.xcprivacy` and the store answers in [store listing](../product/store-listing.md) in the same change.

## Data inventory

| Data | Where | Who can read it | Purpose |
| --- | --- | --- | --- |
| Email, name, username | Email: `auth.users`. Name and username: `profiles` | Name and username: any signed-in user (to find friends). Email: the user | Account, friend search |
| Avatar | `avatars` bucket (public URL) | Anyone with the URL | Profile |
| Tasks, goals | `tasks`, `goals` | The owner; a task also its shared friends | The product |
| Task photos | `task-photos` bucket (private), `task_photos` | The owner and the task's shared friends, through 1-hour signed URLs | Completing a task with a photo |
| Streak days | `streak_days` | The owner | The streak |
| Activity | `activities` (ids, time and day; no text), `activity_days` (counts) | The person. Friends: nobody yet; from the Muro on, what `activity_visibility` allows | The activity log and its totals |
| "En foco" presence | Realtime only, never stored | Accepted friends, while a focus round runs and the setting is on | Showing who is focusing |
| Friendships, nudges | `friendships`, `nudges` | The two people involved | Social features |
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
- **Private calendars stay private.** A friend's private calendar shows "Ocupado" (busy) blocks only.
- **Secrets stay out of the app and the repository.** The app holds only the Supabase anon key and a logs key. Service-role keys, the Firebase service account and signing keys live in Supabase secrets and GitHub secrets.
- **Transport:** HTTPS to Supabase and Firebase only. The app uses standard encryption and nothing beyond it (the export compliance answer).

## Deletion

| Event | Server | Device |
| --- | --- | --- |
| Delete a task | The row is deleted; shares, its photo row and its activity cascade | Its photo files are removed after the undo window |
| Remove a photo | The row and both files are deleted | The local copies are deleted |
| Sign out | This phone is unregistered for pushes | Scheduled notifications and the icon badge go; cached rows stay for that account |
| Delete the account (Yo) | `delete-account` removes avatar and photo files, then `delete_account` removes the auth user, which cascades to every row they own, and deletes their logs | Every cached table of that account, its outboxes and its photo files are removed |

Task photo files left by a failed delete are removed by the weekly `kairo-orphan-photos` job ([scheduled jobs](../operations/supabase.md#scheduled-jobs)).

**Known gaps:** signing out with no connection cannot unregister the phone, so it can keep getting that account's pushes until someone signs in on it again. The lost-streak marker (`streak_lost_seen`: user id and a date) stays on the phone.

## Store declarations

| Store | Declared |
| --- | --- |
| App Store (privacy manifest) | Email, name, user ID, photos, other user content, crash data, other diagnostic data. All linked to the user, used for app functionality, none for tracking |
| Google Play (data safety) | The same categories; data encrypted in transit; users can request deletion in the app |

The texts to paste are in [store listing](../product/store-listing.md).
