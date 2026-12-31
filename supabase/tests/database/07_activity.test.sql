-- The activity log: what is recorded, when, and what each viewer receives
-- (docs/specs/groups-goals/SPEC-activity-log.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(72);

create function pg_temp.new_user(name text) returns uuid
language plpgsql as $$
declare uid uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data)
  values (uid, name || '@test.local', 'authenticated', 'authenticated',
          jsonb_build_object('username', name, 'display_name', name));
  return uid;
end $$;

-- As the app: this person's session, with their role and its grants.
create function pg_temp.act_as(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

-- This person's session for the reading functions, without the role, so the
-- helpers below can keep using the test's own tables.
create function pg_temp.view_as(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;

-- ana: the author. leo: her friend. sam: a friend she shares a task with.
-- pia: a pending request. eve: a stranger.
create temp table ids as
select pg_temp.new_user('ana') as ana, pg_temp.new_user('leo') as leo,
       pg_temp.new_user('sam') as sam, pg_temp.new_user('pia') as pia,
       pg_temp.new_user('eve') as eve,
       gen_random_uuid() as plants, gen_random_uuid() as secret,
       gen_random_uuid() as moving, gen_random_uuid() as late,
       gen_random_uuid() as home;
grant select on ids to authenticated;

insert into public.friendships (requester_id, addressee_id, status)
select ana, leo, 'accepted' from ids
union all select sam, ana, 'accepted' from ids
union all select pia, ana, 'pending' from ids;

create function pg_temp.utc_day() returns date
language sql as $$ select (now() at time zone 'utc')::date $$;
create function pg_temp.feed(uid uuid) returns setof jsonb
language plpgsql as $$
begin
  perform pg_temp.view_as(uid);
  return query select to_jsonb(f) from public.get_feed() f;
end $$;
-- What `uid` receives of `who`: from the feed, or from my own profile, which
-- keeps my complete record.
create function pg_temp.sees(uid uuid, who uuid) returns setof jsonb
language plpgsql as $$
begin
  if uid = who then
    perform pg_temp.view_as(uid);
    return query select jsonb_array_elements(
      public.get_profile_activity(uid) -> 'items');
  else
    return query select f from pg_temp.feed(uid) f where f ->> 'actor_id' = who::text;
  end if;
end $$;
create function pg_temp.day_row(uid uuid, d date) returns text
language sql as $$
  select concat_ws(',', tasks, goals, photos, published_tasks, published_goals,
                   published_photos)
  from public.activity_days where user_id = uid and day = d;
$$;

-- Defaults ---------------------------------------------------------------------

select is((select activity_visibility from public.profiles
           where id = (select ana from ids)), 'counts',
  'a new account shares only how many');
select throws_ok(
  $$update public.profiles set activity_visibility = 'everyone'$$,
  '23514', null, 'only the three settings exist');

-- When and which day -------------------------------------------------------------

select pg_temp.act_as((select ana from ids));
insert into public.goals (id, owner_id, title) select home, ana, 'Casa bonita' from ids;
insert into public.tasks (id, owner_id, title, goal_id)
select plants, ana, 'Regar las plantas', home from ids;
insert into public.tasks (id, owner_id, title, published)
select secret, ana, 'Cita privada', false from ids;
insert into public.tasks (id, owner_id, title) select moving, ana, 'Mudanza' from ids;
insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
select moving, sam, ana from ids;

insert into public.tasks (id, owner_id, title) select late, ana, 'Offline' from ids;
update public.tasks set status = 'completed',
  completed_at = now() - interval '2 days', completed_day = pg_temp.utc_day() - 2
where id = (select late from ids);
reset role;
select is((select completed_at from public.tasks where id = (select late from ids)),
  now() - interval '2 days', 'a task completed offline keeps its time');
select is((select day from public.activities where task_id = (select late from ids)),
  pg_temp.utc_day() - 2, 'and its activity the day it was completed');
update public.tasks set completed_at = now(), completed_day = pg_temp.utc_day()
where id = (select late from ids);
select is((select completed_day from public.tasks where id = (select late from ids)),
  pg_temp.utc_day() - 2, 'the time of a completed task cannot be moved');

-- Every claim outside the limits falls back to the server's clock.
create function pg_temp.claimed(at timestamptz, d date) returns text
language plpgsql as $$
declare
  new_id uuid := gen_random_uuid();
  result text;
begin
  insert into public.tasks (id, owner_id, title, status, completed_at, completed_day)
  select new_id, eve, 'x', 'completed', at, d from ids;
  select case when t.completed_at = now() then 'now' else 'claimed' end || ' ' ||
         (t.completed_day - pg_temp.utc_day())
    into result from public.tasks t where t.id = new_id;
  return result;
end $$;
select is(pg_temp.claimed(now() + interval '1 day', pg_temp.utc_day()), 'now 0',
  'a completion in the future is now');
select is(pg_temp.claimed(now() - interval '31 days', pg_temp.utc_day() - 31), 'now 0',
  'a completion older than 30 days is now');
select is(pg_temp.claimed(now(), pg_temp.utc_day() + 1), 'now 1',
  'a time zone ahead of UTC keeps its day');
select is(pg_temp.claimed(now(), pg_temp.utc_day() - 5), 'now 0',
  'a day far from its time is not believed');
select is(pg_temp.claimed(null, null), 'now 0',
  'an installed version that sends nothing gets the server time');
insert into private.push_devices (user_id, token, time_zone)
select eve, 'eve-phone', 'Pacific/Kiritimati' from ids;
select is((select completed_day from public.tasks
           where id = (select id from public.tasks where title = 'x' limit 1))
          is not null, true, 'every completed task has a day');
insert into public.tasks (owner_id, title, status) select eve, 'zone', 'completed' from ids;
select is((select completed_day from public.tasks where title = 'zone'),
  (now() at time zone 'Pacific/Kiritimati')::date,
  'without a day, the time zone of the last device decides');
update private.push_devices set time_zone = 'Not/AZone' where token = 'eve-phone';
select lives_ok(
  $$insert into public.tasks (owner_id, title, status) select eve, 'bad zone', 'completed' from ids$$,
  'an unknown time zone never stops a completion');

-- Recording --------------------------------------------------------------------

select pg_temp.act_as((select ana from ids));
update public.tasks set status = 'completed', completed_at = now() - interval '1 minute',
  completed_day = pg_temp.utc_day() where id in (select plants from ids);
update public.tasks set status = 'completed' where id in (select secret from ids);
select throws_ok(
  $$insert into public.activities (actor_id, kind, occurred_at, day, streak_days)
    select ana, 'streak', now(), current_date, 365 from ids$$,
  '42501', null, 'nobody can create an activity');
select throws_ok($$update public.activities set published = true$$, '42501', null,
  'nobody can change an activity, their own included');
select throws_ok($$delete from public.activities$$, '42501', null,
  'nobody can delete an activity');
select throws_ok($$update public.activity_days set tasks = 99$$, '42501', null,
  'nobody can change their counts');
select lives_ok($$select * from public.get_feed()$$, 'the app can read the feed');
select isnt(public.get_profile_activity((select ana from ids)), null,
  'and the activity of a profile');
select throws_ok(
  $$select * from private.activity_items((select leo from ids), array[(select ana from ids)], null, null, 9, false)$$,
  '42501', null, 'but not choose who is looking');
select is((select count(*) from public.activities)::int, 3, 'I see my activities');
reset role;

select is(pg_temp.day_row((select ana from ids), pg_temp.utc_day()), '2,0,0,1,0,0',
  'a task not published counts for me and not for others');

select pg_temp.act_as((select leo from ids));
select is((select count(*) from public.activities)::int, 0,
  'a friend cannot read my activities table');
select is((select count(*) from public.activity_days)::int, 0,
  'nor my counts table');
reset role;

-- Unchecking and checking again.
create temp table first_time as
select id, occurred_at from public.activities where task_id = (select plants from ids);
select pg_temp.act_as((select ana from ids));
update public.tasks set status = 'pending' where id = (select plants from ids);
reset role;
select is((select completed_day from public.tasks where id = (select plants from ids)),
  null, 'unchecking clears the day');
select is(pg_temp.day_row((select ana from ids), pg_temp.utc_day()), '1,0,0,0,0,0',
  'unchecking corrects the count of the day');
select is((select count(*) from pg_temp.sees((select ana from ids), (select ana from ids)) f
           where f ->> 'title' = 'Regar las plantas')::int, 0,
  'and hides the activity from everyone, me included');
select pg_temp.act_as((select ana from ids));
update public.tasks set status = 'completed' where id = (select plants from ids);
reset role;
select results_eq(
  $$select id, occurred_at from public.activities where task_id = (select plants from ids)$$,
  $$select id, occurred_at from first_time$$,
  'checking again the same day brings the same activity back at its first time');

-- What each viewer receives --------------------------------------------------------

-- counts (the default)
select is((select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)))::int,
  2, 'counts: a friend receives one line per day');
select is(
  (select f ->> 'kind' || ' ' || (f ->> 'tasks') || ' ' || (f ->> 'goals')
   from pg_temp.sees((select leo from ids), (select ana from ids)) f limit 1),
  'day 1 0', 'counts: with how many, without the task not published');
select is(
  (select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where coalesce(f ->> 'title', f ->> 'goal_title', f ->> 'task_id',
                  f ->> 'goal_id', f ->> 'photo_path', f ->> 'thumb_path') is not null)::int,
  0, 'counts: no title, id or photo');
select is(
  (select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where (f ->> 'occurred_at')::timestamptz
      <> date_trunc('hour', (f ->> 'occurred_at')::timestamptz))::int,
  0, 'counts: the time is rounded to the hour');
select is((select count(*) from pg_temp.feed((select pia from ids)))::int, 0,
  'a pending request receives nothing');
select is((select count(*) from pg_temp.sees((select eve from ids), (select ana from ids)))::int,
  0, 'a stranger receives nothing');
select is(
  (select count(*) from pg_temp.sees((select ana from ids), (select ana from ids)) f
   where f ->> 'kind' = 'task')::int, 3, 'I receive all of mine, the not published one too');

-- none
update public.profiles set activity_visibility = 'none' where id = (select ana from ids);
select is((select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)))::int,
  0, 'none: a friend receives nothing');
select is(
  (select count(*) from pg_temp.sees((select ana from ids), (select ana from ids)))::int, 3,
  'none: I still see mine');

-- details
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);
select is(
  (select f ->> 'title' || ' / ' || (f ->> 'goal_title')
   from pg_temp.sees((select leo from ids), (select ana from ids)) f limit 1),
  'Regar las plantas / Casa bonita', 'details: a friend receives title and goal');
select is(
  (select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where f ->> 'title' = 'Cita privada')::int, 0,
  'details: a task not published stays with me');
select is((select count(*) from pg_temp.sees((select eve from ids), (select ana from ids)))::int,
  0, 'details: a stranger still receives nothing');
select is((select count(*) from pg_temp.sees((select pia from ids), (select ana from ids)))::int,
  0, 'details: nor does a pending request');

update public.tasks set title = 'Regar el jardín' where id = (select plants from ids);
select is(
  (select f ->> 'title' from pg_temp.sees((select leo from ids), (select ana from ids)) f limit 1),
  'Regar el jardín', 'renaming the task renames the activity');

-- Photos: listed with the activity, and the file rule agrees.
insert into public.task_photos
  (task_id, owner_id, path, thumb_path, width, height, taken_at)
select plants, ana, ana || '/' || plants || '/p.jpg', ana || '/' || plants || '/t.jpg',
       10, 10, now() from ids;
select is(pg_temp.day_row((select ana from ids), pg_temp.utc_day()), '2,0,1,1,0,1',
  'a photo counts on the day of its task');
select is(
  (select f ->> 'photo_path' from pg_temp.sees((select leo from ids), (select ana from ids)) f limit 1),
  (select ana || '/' || plants || '/p.jpg' from ids), 'details: the photo comes along');
create function pg_temp.photo(uid uuid) returns boolean
language plpgsql as $$
begin
  perform pg_temp.view_as(uid);
  return private.can_see_activity_photo((select ana || '/' || plants || '/p.jpg' from ids));
end $$;
select ok(pg_temp.photo((select leo from ids)), 'details: a friend may load the photo');
select ok(not pg_temp.photo((select eve from ids)), 'a stranger may not');
update public.profiles set activity_visibility = 'counts' where id = (select ana from ids);
select ok(not pg_temp.photo((select leo from ids)), 'counts: a friend may not');
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);
select pg_temp.view_as((select ana from ids));
update public.tasks set published = false where id = (select plants from ids);
select ok(not pg_temp.photo((select leo from ids)), 'not published: a friend may not');
select is(
  (select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where f ->> 'title' = 'Regar el jardín')::int, 0,
  'the switch works after completing too');
select pg_temp.view_as((select ana from ids));
update public.tasks set published = true where id = (select plants from ids);
delete from public.task_photos where task_id = (select plants from ids);
select is(pg_temp.day_row((select ana from ids), pg_temp.utc_day()), '2,0,0,1,0,0',
  'removing the photo corrects the count');

-- Shared tasks -------------------------------------------------------------------

update public.profiles set activity_visibility = 'details' where id = (select sam from ids);
insert into public.friendships (requester_id, addressee_id, status)
select leo, sam, 'accepted' from ids;

select pg_temp.act_as((select sam from ids));
update public.tasks set published = false, owner_id = (select sam from ids)
where id = (select moving from ids);
update public.tasks set status = 'completed' where id = (select moving from ids);
reset role;
select ok((select published from public.tasks where id = (select moving from ids)),
  'a friend cannot change whether my task is published');
select is((select owner_id from public.tasks where id = (select moving from ids)),
  (select ana from ids), 'nor take the task');
select is((select actor_id from public.activities where task_id = (select moving from ids)),
  (select sam from ids), 'the achievement belongs to whoever checked it');
select is(
  (select f ->> 'title' from pg_temp.sees((select ana from ids), (select sam from ids)) f),
  'Mudanza', 'who can see the task receives its title');
select is(
  (select concat_ws(' ', f ->> 'kind', f ->> 'tasks', f ->> 'title', f ->> 'task_id')
   from pg_temp.sees((select leo from ids), (select sam from ids)) f),
  'day 1', 'anyone else receives it as part of the count');

-- Ana takes it over: one activity, now hers.
select pg_temp.act_as((select ana from ids));
update public.tasks set status = 'pending' where id = (select moving from ids);
update public.tasks set status = 'completed' where id = (select moving from ids);
reset role;
select is((select array_agg(actor_id) from public.activities
           where task_id = (select moving from ids)),
  (select array[ana] from ids), 'a task has one activity, of its last doer');
select is(pg_temp.day_row((select sam from ids), pg_temp.utc_day()), null,
  'and the previous doer stops counting it');

-- Goals --------------------------------------------------------------------------

select pg_temp.act_as((select ana from ids));
update public.goals set completed_at = now() + interval '3 days' where id = (select home from ids);
reset role;
select is((select completed_at from public.goals where id = (select home from ids)), now(),
  'a goal cannot be completed in the future');
select is(
  (select f ->> 'goal_title' from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where f ->> 'kind' = 'goal'), 'Casa bonita', 'a completed goal is an activity');
update public.goals set completed_at = null where id = (select home from ids);
select is(
  (select count(*) from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where f ->> 'kind' = 'goal')::int, 0, 'reopening it hides the activity');

-- Streaks ------------------------------------------------------------------------

insert into public.streak_days (user_id, day)
select ana, pg_temp.utc_day() - n from ids, generate_series(1, 6) n;
select is((select count(*) from public.activities where kind = 'streak')::int, 0,
  'six days are not a milestone');
insert into public.streak_days (user_id, day) select ana, pg_temp.utc_day() from ids;
select is(
  (select f ->> 'streak_days' from pg_temp.sees((select leo from ids), (select ana from ids)) f
   where f ->> 'kind' = 'streak'), '7', 'seven days in a row are one');

-- Pages --------------------------------------------------------------------------

select pg_temp.view_as((select ana from ids));
create temp table everything as
select row_number() over () as n, f.* from public.get_feed(p_limit => 50) f;
select is(
  (select array_agg(p.id order by p.occurred_at desc, p.id desc)
   from everything c,
        public.get_feed(c.occurred_at, c.id, 50) p where c.n = 2),
  (select array_agg(id order by n) from everything where n > 2),
  'the next page starts where the last one ended');

-- A profile ----------------------------------------------------------------------

create function pg_temp.profile(uid uuid) returns jsonb
language plpgsql as $$
begin
  perform pg_temp.view_as(uid);
  return public.get_profile_activity((select ana from ids));
end $$;
select is(pg_temp.profile((select eve from ids)), null, 'a stranger gets no profile activity');
select is(
  pg_temp.profile((select ana from ids)) #>> '{totals,year,tasks}',
  (select sum(tasks)::text from public.activity_days
   where user_id = (select ana from ids)
     and day >= date_trunc('year', pg_temp.utc_day())::date),
  'my totals are complete');
select is(
  pg_temp.profile((select leo from ids)) #>> '{totals,streak,current}', '7',
  'a friend sees the streak');
update public.profiles set activity_visibility = 'none' where id = (select ana from ids);
select ok(
  (select p -> 'items' = '[]'::jsonb and not p -> 'totals' ? 'days'
      and p #> '{totals,year,tasks}' is not null
   from pg_temp.profile((select leo from ids)) p),
  'none: a friend gets the totals, without items or days');

-- Deleting -----------------------------------------------------------------------

delete from public.tasks where id = (select plants from ids);
select is((select count(*) from public.activities where task_id = (select plants from ids))::int,
  0, 'deleting a task deletes its activity');
select lives_ok($$select public.delete_account((select ana from ids))$$,
  'an account with activity can be deleted');
select is(
  (select count(*) from public.activities where actor_id = (select ana from ids))::int
  + (select count(*) from public.activity_days where user_id = (select ana from ids))::int,
  0, 'and nothing of it stays');

-- The app cannot read what it is not given, through any column.
select is(
  (select count(*) from information_schema.role_table_grants
   where grantee in ('anon', 'authenticated')
     and table_name in ('activities', 'activity_days')
     and privilege_type <> 'SELECT')::int, 0, 'the tables are read-only for clients');
select is(
  (select count(*) from pg_policies where tablename in ('activities', 'activity_days'))::int,
  2, 'with one policy each');

select * from finish();
rollback;
