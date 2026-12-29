# Spec: Complete a task with a photo (`task-photos`)

> Status: approved and built, 2026-12-29 (friends on a shared task see its photo). Not yet applied to production. Feasibility reviewed with the owner the same day: viable on the free plan with on-device compression.
> Target: `V 02.08.00`.

## Objective

Checking a task off is quick but leaves nothing behind. A photo turns "done" into a small memory: the clean kitchen, the finished run, the books on the new shelf.

- When completing a task, the user can **take a photo with the camera** and the task is completed with it.
- The photo shows on the task afterwards: in Hechas and in its detail sheet.
- It works offline, like everything else: the photo is kept on the device and uploads when the connection returns.
- It lays the ground for a future `wrapped` (a monthly or yearly recap with photos and metrics). That module is not part of this spec.

Success: completing with a photo takes no more than three taps and the camera, and no photo is ever lost or visible to anyone else.

## Acceptance criteria

### Data (Supabase)

1. **New table `public.task_photos`:**
   - Columns:
     - `id uuid` primary key.
     - `task_id uuid` references `tasks`, `on delete cascade`, and `unique`: one photo per task for now.
     - `owner_id uuid` references `profiles`, `on delete cascade`.
     - `path text`, `thumb_path text`, `width int`, `height int`.
     - `taken_at timestamptz`, `created_at`, `updated_at` (trigger).
   - Index on `(owner_id, taken_at)`, ready for the future wrapped.
   - **RLS:** whoever can see the task sees its photo: the owner and the friends the task is shared with (`private.can_see_task`). Only the owner can insert, update or delete it.
   - A trigger makes sure `task_id` belongs to `owner_id`, raising `KP001` otherwise (the same pattern as `KG001`).
2. **Private bucket `task-photos`:**
   - Not public: unlike avatars, photos are read through signed URLs that expire after 1 hour.
   - Paths: `{owner_id}/{task_id}/{photo_id}.jpg` and `…_thumb.jpg`.
   - Per-file limit 1 MB, only `image/jpeg`.
   - Storage policies: writes only in the owner's folder, the same as avatars. Reads are allowed to whoever can see the task in the path's second folder.
3. **`delete-account`** also deletes the user's `task-photos/{uid}/` folder.
4. **The migration (`2026122900000x_task_photos.sql`) is written and tested locally.** It is applied to production only with the owner's explicit OK, in its own step.

### Device

5. **Capture:** `image_picker` with the camera (already a dependency).
   - Then on the device: resize to at most 1280 px on the long side, JPEG at quality 75 (about 150 KB), plus a 320 px thumbnail (about 30 KB).
   - **EXIF and GPS metadata are removed** when the photo is re-encoded.
6. **Local first:** both files are saved under the app's documents folder (`photos/`) right away, and the task is completed at once through the existing outbox.
7. **drift schema v3:**
   - `cached_task_photos` table.
   - `photo_outbox_ops` table (upload, delete), like the goal outbox.
   - Migration v2 → v3 tested with `SchemaVerifier`.
8. **Upload order:** a photo uploads only after its task exists on the server. On a foreign-key error (`23503`) it retries, as tasks do with goals. A `KP001` error drops the photo from the outbox and logs `photos.sync.dropped`. The local file is kept until the upload succeeds, then it stays as the cache.
9. **Reading:**
   - On this device the local file is used.
   - On another device, the thumbnail comes through a signed URL and is cached with `cached_network_image`. The full photo is only fetched when opened.

### UI

10. **Ways to complete with a photo:**
    - In the task detail sheet, a **"Completar con foto"** button next to the usual check.
    - In the long-press menu of a task row, "Completar con foto".
    - The normal check stays as it is: one tap, no photo.
11. **Flow:**
    - The system camera opens.
    - Once the photo is taken, the task completes with the usual animation, and Kairo hops.
    - If the camera is cancelled, nothing changes.
12. **Showing it:**
    - Completed rows with a photo show a 28 pt rounded thumbnail at the end, in Hechas, Lista and the goal page.
    - The detail sheet shows the photo large, and tapping it opens it full screen with pinch zoom.
13. **Change or remove:** from the detail sheet, "Cambiar foto" (camera again, replaces it) and "Quitar foto" (asks first). Reopening a task keeps its photo.
14. **Deleting a task** deletes its photo: the cascade on the server and the files on the device. The device also deletes the Storage files. Orphan files left by a failed delete are cleaned later by a `supabase-platform` cron job.
15. **Permissions:**
    - The camera prompt text in iOS `Info.plist` changes from "take a profile picture" to also cover completing tasks, in es and en.
    - If access is denied, a short message explains it and links to Settings.
16. **Accessibility:** the thumbnail is labeled "Foto de {título}", the full-screen view has a close button, targets are 44 pt and text scales to 200%.

### Privacy and stores

17. The App Store privacy label adds **Photos** (linked to the user, used for app functionality, not tracking). Google Play's data safety form adds the same. The owner does this in each store console.
18. Photos never appear in logs or push payloads. A friend sees a photo only on a task shared with them; unsharing hides it again.

## Tech stack

Flutter 3.47, `image_picker` (already installed), **`flutter_image_compress`** (new: native resize and re-encode without EXIF), drift 2.31, Supabase Storage.

## Commands

```bash
flutter pub add flutter_image_compress
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter test --update-goldens test/goldens
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Project structure

- `lib/features/photos/`, a feature of its own:
  - `domain/`: `TaskPhoto` entity, `PhotoRepository` interface, `PhotoProcessor` interface (resize and strip).
  - `data/`: `PhotoModel`, a remote datasource (table and Storage), a local store (drift and files), the repository with its outbox.
  - `presentation/`: `PhotoCubit` (capture → process → complete), thumbnail widget, full-screen viewer.
- `lib/core/database/app_database.dart`: schema v3.
- `supabase/migrations/2026122900000x_task_photos.sql`; `supabase/functions/delete-account` updated.
- Tasks: the detail sheet and the row menu get "Completar con foto"; `TaskListItem` shows the thumbnail.

## Code style

The same as goals: repository against an interface, `Either<Failure, T>`, outbox ops with `guardRemote`, and shared components (`KairoSheet`, `KairoButton`, `Pressable`).

## Testing strategy

- **Unit:**
  - `PhotoProcessor` with a fake image: size limit, quality, and no EXIF in the output.
  - Outbox rules: upload waits for the task; on `KP001` the photo is dropped.
- **Repository:**
  - Offline completion saves the file and queues the upload.
  - Deleting a task removes its files.
- **Drift:** migration v2 → v3 with `SchemaVerifier`.
- **Cubit:**
  - Cancelled camera changes nothing.
  - Denied permission shows the message.
  - A taken photo completes the task.
- **Widget and golden:**
  - Hechas row with a thumbnail.
  - Detail sheet with the photo.
  - Full-screen viewer.
  - Light, dark and 200% text for each.

## Boundaries

- **Always:** strip metadata, store locally first, keep the bucket private.
- **Ask first:** applying the migration to production, any other change to who can see a photo.
- **Never:** make the bucket public, put photos or their URLs in logs or push payloads, upload the original uncompressed file.

## Success criteria

- A task can be completed with a photo online and offline, and the photo shows on this device right away and on another device after sync.
- An uploaded photo has no EXIF/GPS metadata and is under 1 MB.
- A friend can read the photo of a task shared with them, and cannot read any other photo (RLS checked on production after the owner's OK).
- Analyze clean, tests green, goldens reviewed; `V 02.08.00` in the changelog.

## Open questions

1. **Gallery as well as camera?** Default: camera only, which keeps the photo honest ("I did it now").
2. **Can a task require a photo?** Default: no, the photo is always optional. A "photo required" option fits better in `group-tasks`.
3. ~~Should friends on a shared task see the photo?~~ Decided 2026-12-29: yes, friends who can see a shared task see its photo.
4. **Retention:** with about 180 KB per photo, the free plan's 1 GB of Storage holds about 5,500 photos across all users. Default: no automatic deletion now. The owner reviews usage monthly and moves to Pro (or adds a retention rule) when it nears the limit.

## Deviations (as built)

- **Resize:** the camera (`image_picker`) bounds the long side to 1280 px; `flutter_image_compress` re-encodes at quality 75 without EXIF and makes the thumbnail (long side 320 px, quality 70).
- **Storage read policy:** files are readable by whoever can see the task in the path's second folder (`private.can_see_task_photo_file`), not only the owner folder.
- **KP001:** raised only when the task exists and belongs to someone else. A task not on the server yet gets the foreign key's `23503`, and the upload retries after 20 s.
- **Deleting a task:** the app removes the photo once the undo window has passed. A task deleted on another device leaves this device's local copy until the app is reinstalled; orphaned bucket files wait for the `supabase-platform` cron job.
- **Camera text:** `Info.plist` has the English text only; there is no `InfoPlist.strings` for Spanish yet.
- **Goldens** show the placeholder instead of a real image, so they stay deterministic.
