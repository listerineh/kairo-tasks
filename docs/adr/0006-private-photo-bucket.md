# ADR 0006: Private bucket and signed URLs for task photos

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12 (V 02.08) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

Completing a task with a photo stores pictures of people's homes and lives. Friends a task is shared with should see the photo; nobody else should. Photos from phones carry GPS and device metadata, and storage on the free tier is 1 GB.

## Decision

- Photos go to a **private** `task-photos` bucket under `<owner>/<task>/`, read through signed URLs that last one hour.
- Reads are allowed to whoever can see the task (owner or shared friend); writes only to the owner.
- The device resizes to 1280 px, re-encodes as JPEG (quality 75) without EXIF and makes a 320 px thumbnail before upload.
- One photo per task.

## Consequences

- No location or device data leaves the phone; about 180 KB per photo, so roughly 5,500 photos fit in the free tier.
- Signed URLs cost a request per image per hour; the app caches them and the images by path.
- Unsharing a task hides its photo immediately, because the read rule follows `shared_tasks`.
