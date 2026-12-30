-- Email and push token never reach another person through `profiles`
-- (docs/engineering/data-model.md#push_tokens).
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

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
select pg_temp.new_user('phone') as me, pg_temp.new_user('snoop') as other;
grant select on ids to authenticated, service_role;

-- The app registers its token exactly as the released versions do.
select pg_temp.act_as((select me from ids));
select lives_ok(
  $$update public.profiles set fcm_token = 'token-1' where id = (select me from ids)$$,
  'I can register my push token');
select lives_ok(
  $$update public.profiles set color = '#3E8A62' where id = (select me from ids)$$,
  'I can still edit my profile');

-- Another signed-in person.
select pg_temp.act_as((select other from ids));
select is(
  (select username from public.profiles where id = (select me from ids)), 'phone',
  'others still see my username');
select lives_ok($$select * from public.profiles$$,
  'selecting every column still works (the calendar stream does it)');
select is((select count(*) from public.profiles where fcm_token is not null)::int, 0,
  'nobody reads a push token from profiles');
select is((select count(*) from public.profiles where email is not null)::int, 0,
  'nobody reads an email from profiles');
select throws_ok($$select * from private.push_tokens$$, '42501', null,
  'the token table is closed to signed-in users');
select throws_ok($$select public.push_token((select me from ids))$$, '42501', null,
  'signed-in users cannot ask for a token');
select throws_ok(
  $$select public.push_clear_token((select me from ids), 'token-1')$$, '42501', null,
  'signed-in users cannot clear a token');

-- The push function (service role).
reset role;
set local role service_role;
select is(public.push_token((select me from ids)), 'token-1',
  'the push function gets the token, untouched by other profile edits');
select public.push_clear_token((select me from ids), 'older-token');
select is(public.push_token((select me from ids)), 'token-1',
  'clearing an older token keeps the current one');
select public.push_clear_token((select me from ids), 'token-1');
select is(public.push_token((select me from ids)), null,
  'a rejected token is cleared');

reset role;
select pg_temp.act_as((select me from ids));
update public.profiles set fcm_token = 'token-2' where id = (select me from ids);
update public.profiles set fcm_token = 'token-3' where id = (select me from ids);
reset role;
select is((select token from private.push_tokens where user_id = (select me from ids)),
  'token-3', 'the newest token wins');
select is((select email from auth.users where id = (select me from ids)),
  'phone@test.local', 'the account keeps its email');

delete from auth.users where id = (select me from ids);
select is((select count(*) from private.push_tokens
           where user_id = (select me from ids))::int, 0,
  'deleting the account removes its token');

select * from finish();
rollback;
