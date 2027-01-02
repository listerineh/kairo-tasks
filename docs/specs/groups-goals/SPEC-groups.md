# Spec: `groups`

> Module of [MAP.md](MAP.md). Status: **approved** (2027-01-01), with the four recommended answers; built 2027-01-01 (`V 02.18.00`). Design: canvas board "Grupos", option B "Tinta" for the group's page (the name and the faces on `ink`, as in the profile).

## Objective

Let up to 20 people gather in a group: create it, invite friends or anyone with a link, and manage who is in it. This module builds the group and its people; its tasks come in `group-tasks` and its goals in `group-goals`.

**Users:** anyone with an account. People in a group do not need to be friends. **Done means** that someone receives a link, sees which group it is, joins with one tap, and appears in the list; and that nobody outside the group can read anything of it.

## What exists today (reviewed 2027-01-01, `V 02.17.00`)

| Area | Today | Consequence |
| --- | --- | --- |
| Groups | Nothing: no tables and no screens | Everything here is new, so installed apps are not affected |
| Links into the app | None on iOS or Android | They need a file on `listerineh.dev`, a permission in the Apple account and the Android signing fingerprint (section 3) |
| Sharing from the app | No system share sheet | One new dependency (question 4) |
| Blocks | They hide two people from each other everywhere | They must hold inside a group too (section 5) |
| Notifications | `private.notify` knows tasks and people, not groups | It learns to point to a group (section 6) |
| Activity | Only accepted friends see it | Joining a group must not open it (question 1) |

## Proposal

### 1. The group

- It has a name (1 to 40 characters) and one of the five tones that goals use. Its picture is its initial on that tone: no photos, so there are none to store or review.
- At most 20 people per group, and 20 groups per person.
- The groups live in Amigos, in a **Grupos** section under the friends: one row per group, and "Nuevo grupo".
- The page is `/social/group/<id>`: name, how many people, and the list with each one's role. Tapping a friend opens their profile. Tapping anyone else opens a sheet with "Agregar a amigos", report and block.

### 2. Roles

| Can | Owner | Admin | Member |
| --- | --- | --- | --- |
| See the group and its people, leave | Yes | Yes | Yes |
| Change the name and tone, invite, renew the link | Yes | Yes | — |
| Remove a member | Yes | Yes | — |
| Name or remove admins, hand over the group, delete it | Yes | — | — |

- There is always exactly one owner. If they leave or delete their account, the group goes to the admin who joined first, or else to the member who joined first. Before leaving, the app says who it will be: "Si sales, Ana queda a cargo".
- When the last person leaves, the group is deleted. Deleting a group with people in it asks for confirmation.

### 3. Inviting

**A friend:** pick them from a list. They get a notification and decide; nobody enters a group without accepting. After a "no", that group cannot invite them again for 30 days.

**Anyone, by link:** `https://listerineh.dev/kairo/g/<code>`.

- One link per group, valid for 7 days and for as many people as fit. "Cambiar enlace" makes the old one stop working at once, and **so does removing someone**, so they cannot walk back in.
- Opening it shows the group's name, how many people are in it and which of them are my friends, with "Unirme". Nothing happens before that tap.
- Without a session, Kairo keeps the link and returns to it after signing in.
- Without the app, the link opens a small page on the portfolio that says what Kairo is. After installing, the link has to be opened again.
- **"Tengo un enlace"**, in Grupos, accepts a pasted link. It works even where the phone does not open links in apps, and before the domain is ready.
- An expired, replaced or made-up link gives one answer: "Este enlace ya no sirve. Pide uno nuevo".

What the links need outside this repository:

| What | Who |
| --- | --- |
| Two files and the page on `listerineh.dev`, in the portfolio's own pull request | Agent, with the owner's OK |
| "Associated Domains" for the app in the Apple Developer account, and a new signing profile for the pipeline | Owner |
| The fingerprint of the Android signing key | Owner, once the key exists |

### 4. Offline and loading

- My groups and their people are kept on the device and shown at once, then refreshed.
- Everything that changes a group needs the network; offline, those buttons pause as in the rest of the app.
- A stored group is deleted after leaving it, being removed or its deletion. Opening it then says "Este grupo no está disponible", the same words in every case.
- States: loading, no groups yet, no connection and nothing stored, and a group that is no longer available.

### 5. Privacy and safety

- **Only members read a group.** Others, even friends of a member, cannot learn that it exists; who has a valid link sees only what section 3 shows.
- Being in the same group shares a name, a username, a photo and a role. Activity, streak and photos stay among friends.
- **Two people with a block between them** can be in the same group and do not see each other in it: not in the list, not in the count, not in the notifications. An admin sees someone they blocked as "Persona bloqueada", only to be able to remove them. An admin who was blocked is not told, so another admin has to remove that person.
- A group can be reported for its name. If the review agrees, the name becomes "Grupo".
- The page on the portfolio shows nothing of the group, keeps no analytics of the address and is not indexed.

### 6. Notifications

| Type | To | Channel |
| --- | --- | --- |
| `group_invite`: "Ana te invitó a Casa" | The invited friend | Push and inbox |
| `group_joined`: "Luis se unió a Casa" | The owner and admins | Inbox only |
| `group_owner`: "Ahora estás a cargo de Casa" | The new owner | Inbox only |

All of them are in the "social" category. Nobody is told that someone left or was removed.

### 7. On the server

One migration:

- `groups`, `group_members`, `private.group_links` and `private.group_invites`. The app reads none of them directly: two functions, `get_groups` and `get_group`, decide what each person sees, so the rules about blocks are in one place.
- One function per action (create, edit, invite, answer, preview a link, join, change a role, remove, leave, hand over, delete), and each checks the role itself.
- The code has 128 random bits, so it cannot be guessed. Joining locks the group, so two people cannot take the last place.
- `notifications` gains `group_id`, and reports gain the kind `group`.

## Tech stack

Flutter 3.47, flutter_bloc, go_router (it already handles links), drift; Supabase Postgres. New: `share_plus`, for the system share sheet (question 4).

## Commands

```bash
flutter analyze
flutter test
supabase db reset && supabase test db
```

## Project structure

- `supabase/migrations/`: one. `supabase/tests/database/13_groups.test.sql`. Test groups in `supabase/seed/local_people.sql`.
- `lib/features/groups/`: data, domain and presentation, with the list, the page, and the sheets to create, invite and join.
- `ios/Runner/Runner.entitlements` and `android/app/src/main/AndroidManifest.xml`: the links.
- Portfolio repository: `/.well-known/apple-app-site-association`, `/.well-known/assetlinks.json` and `/kairo/g/<code>`.
- Docs: data model, privacy, architecture, offline sync, supabase, launch checklist, overview, roadmap, MAP, changelog (`V 02.18.00`).
- Canvas: the board "Grupos" has the chosen design; at the end the real screens replace the drawings.

## Code style

As the rest of the app. What a role can do is asked in one place, and the server checks it again:

```dart
enum GroupRole {
  owner, admin, member;

  bool get canManage => this != member;

  bool canRemove(GroupRole other) => switch (this) {
    owner => other != owner,
    admin => other == member,
    member => false,
  };
}
```

## Testing strategy

- **pgTAP:** every action by each role, by a stranger and by someone removed; the 20 limits; links that are valid, expired, replaced and made up; the owner leaving and deleting their account; a block in each direction in the list, the count, the preview and the notifications.
- **Dart:** stored groups first, what deletes them, a link that waits for the sign-in, and pasted links with spaces or extra text.
- **Widgets and goldens:** the section, the page for each role, the sheets and the states, in light, dark and at 200% text.
- **By hand:** two test accounts on the local Supabase, joining with a pasted link. The link that opens the app can only be checked with the domain ready and a signed build on a real phone.

## Boundaries

- **Always:** check the role on the server; ask before joining.
- **Ask first:** applying the migration to production; any change to the portfolio; adding `share_plus`.
- **Never:**
  - add someone to a group without their consent;
  - show a group, or that it exists, to someone outside it without a valid link;
  - say who blocked whom, or that someone was removed.

## Success criteria

1. Creating a group and sharing its link takes under 30 seconds.
2. With a valid link, joining takes one tap after seeing which group it is.
3. A link stops working after 7 days, when it is changed and when someone is removed.
4. A group always has one owner, also after their account is deleted.
5. A stranger gets the same answer for a group that exists and one that does not.
6. An installed app from before this module keeps working.

## Rollback

A new migration that drops the functions and the four tables, and restores `notify` and the reports. The groups created until then are lost; no task, goal or friendship is.

## Not in this module

Tasks and goals of a group, the group's activity feed (it shows what was done on group tasks, so it comes with `group-tasks`), the visibility rules of those tasks, chat, group photos, public groups and a search for groups.

Without tasks, a group does little. The recommendation is not to publish a version with this module alone, and to wait for `group-tasks`.

## Open questions

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | What do two people in a group who are not friends see of each other? | Name, photo and role. Showing activity too would open it to people whom they did not choose, through someone else's link |
| 2 | Who can invite? | The owner and the admins. The cost is that a member has to ask them |
| 3 | How long is a link valid? | 7 days, renewed with one tap. Longer is more comfortable, but a forwarded link stays open longer |
| 4 | Add `share_plus` to open the system share sheet? | Yes: it is maintained by the Flutter community and avoids copying and pasting. Without it, there is only a "Copiar enlace" button |
