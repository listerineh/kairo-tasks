-- The Muro: how I see myself, who is told that there is something new, and
-- who can listen (docs/specs/groups-goals/SPEC-feed.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(35);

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

-- ana: the author. leo: her friend. sam: a friend she shares a task with.
-- pia: a pending request. eve: a stranger.
create temp table ids as
select pg_temp.new_user('ana') as ana, pg_temp.new_user('leo') as leo,
       pg_temp.new_user('sam') as sam, pg_temp.new_user('pia') as pia,
       pg_temp.new_user('eve') as eve;
grant select on ids to authenticated;
insert into public.friendships (requester_id, addressee_id, status)
select ana, leo, 'accepted' from ids
union all select sam, ana, 'accepted' from ids
union all select pia, ana, 'pending' from ids;
create temp table names as
select key as name, value::uuid as id from ids, jsonb_each_text(to_jsonb(ids));

-- Who was told since the last call, and forgets it.
create function pg_temp.told() returns text
language plpgsql as $$
declare r text;
begin
  select string_agg(n.name, ' ' order by n.name) into r
  from realtime.messages m join names n on m.topic = 'feed:' || n.id;
  delete from realtime.messages where topic like 'feed:%';
  return r;
end $$;
-- A minute goes by.
create function pg_temp.later() returns void
language sql as $$
  update private.feed_pings set sent_at = sent_at - interval '1 minute';
$$;
create function pg_temp.done(uid uuid, name text, published boolean default true)
returns uuid
language plpgsql as $$
declare new_id uuid := gen_random_uuid();
begin
  perform pg_temp.act_as(uid);
  insert into public.tasks (id, owner_id, title, published, status)
  values (new_id, uid, name, published, 'pending');
  update public.tasks set status = 'completed' where id = new_id;
  reset role;
  return new_id;
end $$;
create function pg_temp.share_as(uid uuid, value text) returns void
language sql as $$
  update public.profiles set activity_visibility = value where id = uid;
$$;
-- My own lines in my Muro.
create function pg_temp.me_in_feed(uid uuid) returns text
language plpgsql as $$
declare r text;
begin
  perform pg_temp.act_as(uid);
  select string_agg(coalesce(f.title, f.kind || ' ' || f.tasks), ', ' order by f.title)
  into r from public.get_feed() f where f.actor_id = uid;
  reset role;
  return r;
end $$;

-- Who is told ------------------------------------------------------------------

create temp table t as select pg_temp.done(ana, 'Uno') as one from ids;
select is(pg_temp.told(), null, 'counts: nobody is told, the minute would say too much');

select pg_temp.share_as(ana, 'none') from ids;
select pg_temp.done(ana, 'Dos') from ids;
select is(pg_temp.told(), null, 'none: nobody is told');

select pg_temp.share_as(ana, 'details') from ids;
select pg_temp.done(ana, 'Secreta', false) from ids;
select is(pg_temp.told(), null, 'a task not published tells nobody');

select pg_temp.done(ana, 'Tres') from ids;
select is((select count(*) from realtime.messages
           where topic like 'feed:%' and payload - 'id' = '{}'::jsonb
             and private and event = 'new')::int, 2,
  'details: a private message without a word in it');
select is(pg_temp.told(), 'leo sam',
  'to each friend, and not to a pending request, a stranger or me');

select pg_temp.done(ana, 'Cuatro') from ids;
select is(pg_temp.told(), null, 'another one in the same minute tells nobody again');
select pg_temp.later();
select pg_temp.done(ana, 'Cinco') from ids;
select is(pg_temp.told(), 'leo sam', 'a minute later it does');

-- The same task again.
select pg_temp.later();
select pg_temp.act_as(ana) from ids;
update public.tasks set status = 'pending' where title = 'Tres';
reset role;
select is(pg_temp.told(), null, 'unchecking tells nobody');
select pg_temp.act_as(ana) from ids;
update public.tasks set status = 'completed' where title = 'Tres';
reset role;
select is(pg_temp.told(), null, 'nor does checking it again the same day');
select pg_temp.act_as(ana) from ids;
update public.tasks set published = true where title = 'Secreta';
reset role;
select is(pg_temp.told(), 'leo sam', 'publishing it later is news');

-- A shared task: only who can see it.
select pg_temp.later();
insert into public.tasks (owner_id, title) select sam, 'Mudanza' from ids;
insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
select t.id, ana, sam from public.tasks t, ids where t.title = 'Mudanza';
select pg_temp.act_as(ana) from ids;
update public.tasks set status = 'completed' where title = 'Mudanza';
reset role;
select is(pg_temp.told(), 'sam', 'someone else''s task: only who can see it');
select pg_temp.done(ana, 'Seis') from ids;
select is(pg_temp.told(), 'leo', 'which does not use up the turn of the others');

-- Goals and streaks.
select pg_temp.later();
select pg_temp.act_as(ana) from ids;
insert into public.goals (owner_id, title, completed_at) select ana, 'Casa', now() from ids;
reset role;
select is(pg_temp.told(), 'leo sam', 'a goal is told');
select pg_temp.later();
insert into public.streak_days (user_id, day)
select ana, (now() at time zone 'utc')::date - n from ids, generate_series(6, 0, -1) n;
select is(pg_temp.told(), 'leo sam', 'a milestone too');

-- Blocked, and no longer friends.
select pg_temp.later();
select pg_temp.act_as(leo) from ids;
select public.block_person((select ana from ids));
reset role;
delete from realtime.messages where topic like 'feed:%';
select pg_temp.done(ana, 'Siete') from ids;
select is(pg_temp.told(), 'sam', 'who blocked me is not told');
select pg_temp.later();
delete from public.friendships f using ids where f.requester_id = ids.sam;
select pg_temp.done(ana, 'Ocho') from ids;
select is(pg_temp.told(), null, 'nor a former friend');

-- A failure to send never stops the achievement.
insert into public.friendships (requester_id, addressee_id, status)
select ana, sam, 'accepted' from ids;
alter table private.feed_pings add constraint broken check (false) not valid;
select lives_ok($$select pg_temp.done(ana, 'Nueve') from ids$$,
  'a task is completed even when nobody can be told');
select is((select count(*) from public.activities a join public.tasks t on t.id = a.task_id
           where t.title = 'Nueve')::int, 1, 'with its activity');
alter table private.feed_pings drop constraint broken;

-- Who listens ------------------------------------------------------------------

create function pg_temp.join_as(uid uuid, topic text) returns void
language plpgsql as $$
begin
  perform pg_temp.act_as(uid);
  perform set_config('realtime.topic', topic, true);
end $$;
insert into realtime.messages (topic, extension, payload, private)
select 'feed:' || leo, 'broadcast', '{}'::jsonb, true from ids;

select pg_temp.join_as(leo, 'feed:' || leo) from ids;
select is((select count(*) from realtime.messages)::int, 1, 'I hear my channel');
select throws_ok(
  $$insert into realtime.messages (topic, extension, payload, private)
    values (realtime.topic(), 'broadcast', '{}', true)$$,
  '42501', null, 'but nobody writes on it, me included');
select throws_ok(
  $$insert into realtime.messages (topic, extension, payload, private)
    values (realtime.topic(), 'presence', '{}', true)$$,
  '42501', null, 'nor says they are there');
reset role;
select pg_temp.join_as(ana, 'feed:' || leo) from ids;
select is((select count(*) from realtime.messages)::int, 0, 'a friend cannot listen to mine');
select throws_ok(
  $$insert into realtime.messages (topic, extension, payload, private)
    values (realtime.topic(), 'broadcast', '{}', true)$$,
  '42501', null, 'nor send me one');
reset role;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select set_config('realtime.topic', 'feed:' || leo, true) from ids;
set local role anon;
select is((select count(*) from realtime.messages)::int, 0, 'signed out: nothing');
reset role;

select pg_temp.act_as(leo) from ids;
select throws_ok($$select * from private.feed_pings$$, '42501', null,
  'nobody reads who was told');
select throws_ok(
  $$select * from private.activity_items((select ana from ids), array[(select ana from ids)], null, null, 9, false)$$,
  '42501', null, 'nor chooses who is looking');
reset role;

-- Myself, as my friends see me ---------------------------------------------------

select pg_temp.share_as(eve, 'details') from ids;
select pg_temp.done(eve, 'Abierta') from ids;
select pg_temp.done(eve, 'Oculta', false) from ids;
select is(pg_temp.me_in_feed(eve), 'Abierta',
  'details: my cards, without what I did not publish') from ids;
select pg_temp.share_as(eve, 'counts') from ids;
select is(pg_temp.me_in_feed(eve), 'day 1', 'counts: one line with how many') from ids;
select pg_temp.share_as(eve, 'none') from ids;
select is(pg_temp.me_in_feed(eve), null, 'none: nothing') from ids;

-- My complete record stays in my profile.
select pg_temp.act_as(eve) from ids;
select is(jsonb_array_length(
    public.get_profile_activity((select eve from ids)) -> 'items'), 2,
  'and my profile keeps everything, whatever I share');
reset role;

-- Someone else's task: its title for me, a count for who cannot see it.
insert into public.friendships (requester_id, addressee_id, status)
select ana, eve, 'accepted' from ids;
select pg_temp.act_as(ana) from ids;
select is((select count(*) from public.get_feed() f, ids
           where f.actor_id = ids.ana and f.title = 'Mudanza')::int, 1,
  'I see the title of the task someone shared with me');
reset role;
select pg_temp.act_as(eve) from ids;
select is((select count(*) from public.get_feed() f where f.title = 'Mudanza')::int, 0,
  'a friend who cannot see that task does not get its title');
select is((select f.tasks from public.get_feed() f, ids
           where f.actor_id = ids.ana and f.kind = 'day'), 1,
  'only that there was one');
reset role;

-- The channel's log of who was told does not outlive its use.
select is((select count(*) from cron.job where jobname = 'kairo-feed-pings-retention')::int, 1,
  'who was told is cleaned up every day');
delete from auth.users using ids where auth.users.id = ids.sam;
select is((select count(*) from private.feed_pings p, ids
           where ids.sam in (p.actor_id, p.friend_id))::int, 0,
  'and goes with the account');

select * from finish();
rollback;
