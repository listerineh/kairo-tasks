-- Streak days: own rows only, insert-only, no future days (SPEC-streak).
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

create function pg_temp.act_as(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

create temp table ids as
select pg_temp.new_user('streaker') as me, pg_temp.new_user('other') as other;
grant select on ids to authenticated;

insert into public.streak_days (user_id, day)
select other, current_date - 1 from ids;

select pg_temp.act_as((select me from ids));

select lives_ok(
  $$insert into public.streak_days (user_id, day) select me, current_date from ids$$,
  'I can record today');
select lives_ok(
  $$insert into public.streak_days (user_id, day) select me, current_date from ids
    on conflict do nothing$$,
  'recording the same day again is harmless');
select is((select count(*) from public.streak_days)::int, 1,
  'I see only my own days');
select throws_ok(
  $$insert into public.streak_days (user_id, day) select other, current_date from ids$$,
  '42501', null, 'I cannot record a day for someone else');
select throws_ok(
  $$insert into public.streak_days (user_id, day)
    select me, (now() at time zone 'utc')::date + 2 from ids$$,
  '42501', null, 'a day beyond the widest time zone is rejected');
select throws_ok(
  $$delete from public.streak_days$$,
  '42501', null, 'an earned day cannot be deleted');
select throws_ok(
  $$update public.streak_days set day = current_date - 3$$,
  '42501', null, 'an earned day cannot be changed');

reset role;
delete from auth.users where id = (select me from ids);
select is(
  (select count(*) from public.streak_days where user_id = (select me from ids))::int, 0,
  'deleting the account removes its days');

select * from finish();
rollback;
