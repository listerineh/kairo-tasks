# Privacy and data protection

| | |
| --- | --- |
| **Purpose** | What personal data Kairo keeps, where, who can read it, and how it is deleted |
| **Audience** | Security and privacy reviewers, store submissions, engineers adding data |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

The public policy is at listerineh.dev/kairo/privacy. This page is the engineering view behind it. When a feature adds data, update this page, `ios/Runner/PrivacyInfo.xcprivacy` and the store answers in [store listing](../product/store-listing.md) in the same change.

## Data inventory

| Data | Where | Who can read it | Purpose |
| --- | --- | --- | --- |
| Email, name, username | `auth.users`, `profiles` | Name and username: any signed-in user (to find friends). Email: the user | Account, friend search |
| Avatar | `avatars` bucket (public URL) | Anyone with the URL | Profile |
| Tasks, goals | `tasks`, `goals` | The owner; a task also its shared friends | The product |
| Task photos | `task-photos` bucket (private), `task_photos` | The owner and the task's shared friends, through 1-hour signed URLs | Completing a task with a photo |
| Friendships, nudges | `friendships`, `nudges` | The two people involved | Social features |
| Push token | `profiles.fcm_token` | Server only | Push notifications |
| Client logs | `logs` | Server only (service role) | Diagnostics (operation, error, device and app version) |
| Cached copies | `kairo.sqlite` and `photos/` on the phone | The app on that phone | Offline use |

**Not collected:** location, contacts, browsing history, health, financial data, advertising identifiers, or analytics events. Kairo does no tracking (`NSPrivacyTracking` is false).

## Protections

- **Row Level Security on every table.** The full matrix is in the [data model](../engineering/data-model.md#access-matrix). Helper functions that bypass RLS live in the `private` schema, which the API does not expose.
- **Photos leave no metadata.** Photos are resized on the device and re-encoded as JPEG without EXIF before upload, so no GPS position, device model or capture time leaves the phone. Only the compressed copy is uploaded.
- **Private calendars stay private.** A friend's private calendar shows "Ocupado" (busy) blocks only.
- **Secrets stay out of the app and the repository.** The app holds only the Supabase anon key and a logs key. Service-role keys, the Firebase service account and signing keys live in Supabase secrets and GitHub secrets.
- **Transport:** HTTPS to Supabase and Firebase only. The app uses standard encryption and nothing beyond it (the export compliance answer).

## Deletion

| Event | Server | Device |
| --- | --- | --- |
| Delete a task | The row is deleted; shares and its photo row cascade | Its photo files are removed after the undo window |
| Remove a photo | The row and both files are deleted | The local copies are deleted |
| Delete the account (Yo) | `delete-account` removes avatar and photo files, then `delete_account` removes the auth user, which cascades to every row they own, and deletes their logs | The cached tasks and `JsonCache` are cleared |

**Known gaps (V 02.08.00):**

1. After an account is deleted, the cached goals and photo rows, the photo files under `photos/` and their outboxes stay on that phone until the app is removed. The fix is to call `AppDatabase.clearUser` and delete the user's photo files from `ProfileRepositoryImpl.deleteAccount`.
2. Bucket files left by a failed delete are not yet cleaned up. A scheduled job in `supabase-platform` will remove them.

## Store declarations

| Store | Declared |
| --- | --- |
| App Store (privacy manifest) | Email, name, user ID, photos, other user content, crash data. All linked to the user, used for app functionality, none for tracking |
| Google Play (data safety) | The same categories; data encrypted in transit; users can request deletion in the app |

The texts to paste are in [store listing](../product/store-listing.md).
