-- "En foco": Realtime Authorization on focus:<user id> (SPEC-supabase-platform, slice 4).
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

create function pg_temp.new_user(name text) returns uuid
language plpgsql as $$
declare uid uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data)
  values (uid, name || '@test.local', 'authenticated', 'authenticated',
          jsonb_build_object('username', name, 'display_name', name));
  return uid;
end $$;

-- Realtime sets the topic of the channel being joined before checking.
create function pg_temp.join_as(uid uuid, topic text) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
  perform set_config('realtime.topic', topic, true);
  execute 'set local role authenticated';
end $$;

create temp table ids as
select pg_temp.new_user('focuser') as me,
       pg_temp.new_user('buddy') as friend,
       pg_temp.new_user('nobody') as stranger;
grant select on ids to authenticated;

insert into public.friendships (requester_id, addressee_id, status)
select me, friend, 'accepted' from ids;

-- A presence message on my channel, written as Realtime would.
insert into realtime.messages (topic, extension, payload, private)
select 'focus:' || me, 'presence', '{}'::jsonb, true from ids;

select pg_temp.join_as((select me from ids), 'focus:' || (select me from ids));
select is((select count(*) from realtime.messages where extension = 'presence')::int, 1,
  'I can listen to my own focus channel');
select lives_ok(
  $$insert into realtime.messages (topic, extension, payload, private)
    values (realtime.topic(), 'presence', '{}', true)$$,
  'I can track on my own focus channel');
reset role;

select pg_temp.join_as((select friend from ids), 'focus:' || (select me from ids));
select is((select count(*) from realtime.messages where extension = 'presence')::int, 2,
  'an accepted friend can listen');
select throws_ok(
  $$insert into realtime.messages (topic, extension, payload, private)
    values (realtime.topic(), 'presence', '{}', true)$$,
  '42501', null, 'a friend cannot track on my channel');
reset role;

select pg_temp.join_as((select stranger from ids), 'focus:' || (select me from ids));
select is((select count(*) from realtime.messages where extension = 'presence')::int, 0,
  'a stranger cannot listen');
reset role;

select pg_temp.join_as((select me from ids), 'focus:not-a-uuid');
select is((select count(*) from realtime.messages)::int, 0,
  'a malformed topic opens nothing');
select throws_ok(
  $$insert into realtime.messages (topic, extension, payload, private)
    values (realtime.topic(), 'presence', '{}', true)$$,
  '42501', null, 'and cannot be tracked on');
reset role;

select pg_temp.join_as((select me from ids), 'other:' || (select me from ids));
select is((select count(*) from realtime.messages)::int, 0,
  'other private topics stay closed');
reset role;

select * from finish();
rollback;
