-- Only the person who gets a friend request can accept it.
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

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
select pg_temp.new_user('ana') as ana, pg_temp.new_user('leo') as leo,
       pg_temp.new_user('eve') as eve;
grant select on ids to authenticated;

-- What the rows really say, whoever asks.
create function pg_temp.status_of(asker uuid, asked uuid) returns text
language sql security definer as $$
  select status from public.friendships where requester_id = asker and addressee_id = asked;
$$;

-- Eve wants to be Ana's friend without asking her ---------------------------------

select pg_temp.act_as((select eve from ids));
select throws_ok(
  $$insert into public.friendships (requester_id, addressee_id, status)
    select eve, ana, 'accepted' from ids$$, '42501', null,
  'a request cannot be born accepted');
select lives_ok(
  $$insert into public.friendships (requester_id, addressee_id, status)
    select eve, ana, 'pending' from ids$$, 'anyone can ask');
select throws_ok(
  $$update public.friendships set status = 'accepted'
    where requester_id = (select eve from ids)$$, '42501', null,
  'who asked cannot accept their own request');
select is(pg_temp.status_of((select eve from ids), (select ana from ids)), 'pending',
  'the request is still waiting');
select lives_ok(
  $$update public.friendships set requester_color = '#112233'
    where requester_id = (select eve from ids)$$, 'who asked can still pick a color');

-- Leo asks Eve; she must not turn his request into a friendship with Ana.
select pg_temp.act_as((select leo from ids));
insert into public.friendships (requester_id, addressee_id) select leo, eve from ids;
select pg_temp.act_as((select eve from ids));
select throws_ok(
  $$update public.friendships set requester_id = (select ana from ids), status = 'accepted'
    where addressee_id = (select eve from ids)$$, '42501', null,
  'nobody can change who a request is from');
select throws_ok(
  $$update public.friendships set addressee_id = (select ana from ids)
    where requester_id = (select eve from ids)$$, '42501', null,
  'nobody can change who a request is for');

-- The normal path ------------------------------------------------------------------

select lives_ok(
  $$update public.friendships set status = 'accepted'
    where addressee_id = (select eve from ids)$$, 'who was asked can accept');
select is(pg_temp.status_of((select leo from ids), (select eve from ids)), 'accepted',
  'and they are friends');
select pg_temp.act_as((select ana from ids));
select lives_ok(
  $$update public.friendships set status = 'rejected'
    where addressee_id = (select ana from ids)$$, 'who was asked can say no');
select pg_temp.act_as((select eve from ids));
select throws_ok(
  $$update public.friendships set status = 'accepted'
    where requester_id = (select eve from ids)$$, '42501', null,
  'a no stays a no');
select is(pg_temp.status_of((select eve from ids), (select ana from ids)), 'rejected',
  'the answer did not change');

select * from finish();
rollback;
