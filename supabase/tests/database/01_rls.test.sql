-- Access rules, as owner, shared friend, plain friend and stranger
-- (docs/engineering/data-model.md#access-matrix).
begin;
create extension if not exists pgtap with schema extensions;
select plan(25);

-- Helpers -------------------------------------------------------------------

create function pg_temp.new_user(name text) returns uuid
language plpgsql as $$
declare uid uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data)
  values (uid, name || '@test.local', 'authenticated', 'authenticated',
          jsonb_build_object('username', name, 'display_name', name));
  return uid;
end $$;

create function pg_temp.act_as(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

create function pg_temp.act_as_admin() returns void
language plpgsql as $$
begin
  execute 'reset role';
end $$;

-- Data (as admin, RLS bypassed) --------------------------------------------

create temp table ids as
select pg_temp.new_user('owner') as owner,
       pg_temp.new_user('friend') as friend,
       pg_temp.new_user('pal') as pal,
       pg_temp.new_user('stranger') as stranger;
grant select on ids to authenticated;

insert into public.friendships (requester_id, addressee_id, status)
select owner, friend, 'accepted' from ids
union all select owner, pal, 'accepted' from ids;

insert into public.tasks (id, owner_id, title, description)
select '00000000-0000-0000-0000-0000000000a1'::uuid, owner, 'Shared task', 'shared notes' from ids
union all
select '00000000-0000-0000-0000-0000000000a2'::uuid, owner, 'Private task', 'private notes' from ids;

insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
select '00000000-0000-0000-0000-0000000000a1'::uuid, friend, owner from ids;

insert into public.goals (id, owner_id, title)
select '00000000-0000-0000-0000-0000000000b1'::uuid, owner, 'Run a 10k' from ids;

insert into public.task_photos (task_id, owner_id, path, thumb_path, width, height, taken_at)
select '00000000-0000-0000-0000-0000000000a1'::uuid, owner,
       owner || '/00000000-0000-0000-0000-0000000000a1/p.jpg',
       owner || '/00000000-0000-0000-0000-0000000000a1/p_thumb.jpg', 10, 10, now()
from ids;

insert into storage.objects (bucket_id, name, owner)
select 'task-photos', owner || '/00000000-0000-0000-0000-0000000000a1/p.jpg', owner from ids
union all
select 'task-photos', owner || '/00000000-0000-0000-0000-0000000000a2/q.jpg', owner from ids;

-- Owner ---------------------------------------------------------------------

select pg_temp.act_as(owner) from ids;
select is((select count(*) from public.tasks)::int, 2, 'owner sees both tasks');
select is((select count(*) from public.goals)::int, 1, 'owner sees the goal');
select is((select count(*) from public.task_photos)::int, 1, 'owner sees the photo');
select is((select count(*) from storage.objects where bucket_id = 'task-photos')::int, 2,
  'owner reads both photo files');

-- Shared friend ---------------------------------------------------------------

select pg_temp.act_as_admin();
select pg_temp.act_as(friend) from ids;
select is((select count(*) from public.tasks)::int, 1, 'shared friend sees only the shared task');
select is((select count(*) from public.goals)::int, 0, 'shared friend does not see goals');
select is((select count(*) from public.task_photos)::int, 1, 'shared friend sees the shared task photo');
select is((select count(*) from storage.objects where bucket_id = 'task-photos')::int, 1,
  'shared friend reads only the shared task file');
select is(
  (select title from public.get_public_friend_tasks()
   where id = '00000000-0000-0000-0000-0000000000a1'),
  'Shared task', 'friend calendar shows the title of a task shared with me');
select is(
  (select title from public.get_public_friend_tasks()
   where id = '00000000-0000-0000-0000-0000000000a2'),
  null, 'friend calendar hides the title on a private calendar');
select is(
  (select description from public.get_public_friend_tasks()
   where id = '00000000-0000-0000-0000-0000000000a2'),
  null, 'friend calendar hides the description on a private calendar');

-- Plain friend (nothing shared) -----------------------------------------------

select pg_temp.act_as_admin();
select pg_temp.act_as(pal) from ids;
select is((select count(*) from public.tasks)::int, 0, 'a friend without shares sees no task rows');
select is((select count(*) from public.get_public_friend_tasks())::int, 2,
  'friend calendar lists both busy blocks');
select is((select count(*) from public.get_public_friend_tasks() where title is not null)::int, 0,
  'no titles leave a private calendar');

select pg_temp.act_as_admin();
update public.profiles set calendar_visibility = 'public' where id = (select owner from ids);
select pg_temp.act_as(pal) from ids;
select is((select count(*) from public.get_public_friend_tasks() where title is not null)::int, 2,
  'a public calendar shows its titles to friends');

-- Stranger --------------------------------------------------------------------

select pg_temp.act_as_admin();
select pg_temp.act_as(stranger) from ids;
select is((select count(*) from public.tasks)::int, 0, 'stranger sees no tasks');
select is((select count(*) from public.task_photos)::int, 0, 'stranger sees no photos');
select is((select count(*) from storage.objects where bucket_id = 'task-photos')::int, 0,
  'stranger reads no photo files');
select is((select count(*) from public.get_public_friend_tasks())::int, 0,
  'stranger gets nothing from the friend calendar');

-- Writes and custom errors ---------------------------------------------------

select throws_ok(
  $$insert into public.tasks (owner_id, title) select owner, 'x' from ids$$,
  '42501', null, 'stranger cannot create a task for someone else');

select pg_temp.act_as_admin();
select pg_temp.act_as(friend) from ids;
select throws_ok(
  $$insert into public.tasks (owner_id, title, goal_id)
    select friend, 'mine', '00000000-0000-0000-0000-0000000000b1'::uuid from ids$$,
  'KG001', null, 'a task cannot join someone else''s goal (KG001)');
select throws_ok(
  $$insert into public.task_photos (task_id, owner_id, path, thumb_path, width, height, taken_at)
    select '00000000-0000-0000-0000-0000000000a2'::uuid, friend, 'a', 'b', 1, 1, now() from ids$$,
  'KP001', null, 'a photo cannot be attached to someone else''s task (KP001)');

-- Sharing --------------------------------------------------------------------

select throws_ok(
  $$insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
    select '00000000-0000-0000-0000-0000000000a1'::uuid, owner, friend from ids$$,
  '42501', null, 'a friend cannot share a task that is not theirs');
select pg_temp.act_as_admin();
select pg_temp.act_as(owner) from ids;
select lives_ok(
  $$insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
    select '00000000-0000-0000-0000-0000000000a2'::uuid, pal, owner from ids$$,
  'the owner shares a task with a friend');
select throws_ok(
  $$insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
    select '00000000-0000-0000-0000-0000000000a2'::uuid, stranger, owner from ids$$,
  '42501', null, 'but not with a stranger');

select * from finish();
rollback;
