-- Notifications: who reads them, what the server obeys, every trigger
-- (docs/specs/groups-goals/SPEC-notifications.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(56);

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
grant select on ids to authenticated, service_role;

-- How many of `kind` this person has.
create function pg_temp.has(uid uuid, kind text) returns int
language sql security definer as $$
  select count(*)::int from public.notifications where user_id = uid and type = kind;
$$;
create function pg_temp.queued() returns int
language sql security definer as $$ select count(*)::int from pgmq.q_push $$;

-- Devices ------------------------------------------------------------------------

select pg_temp.act_as((select leo from ids));
select public.register_push_device('leo-phone', 'android', 'es', 'UTC', '2.12.0');
select public.register_push_device('leo-tablet', 'android', 'en', 'UTC', '2.12.0');
select throws_ok($$select * from private.push_devices$$, '42501', null,
  'app users cannot read the devices');
select throws_ok($$select private.notify((select ana from ids), 'system')$$, '42501', null,
  'app users cannot notify anyone');
select throws_ok(
  $$select private.save_push_device((select ana from ids), 'x', null, 'es', null, null)$$,
  '42501', null, 'app users cannot register a device for someone else');
select throws_ok($$select * from public.push_batch(1, 1)$$, '42501', null,
  'app users cannot read the push queue');
select throws_ok($$select public.push_clear_token('leo-phone')$$, '42501', null,
  'app users cannot clear a token');
reset role;
select is((select count(*) from private.push_devices
           where user_id = (select leo from ids))::int, 2,
  'both devices of a person are kept');

select pg_temp.act_as((select eve from ids));
select public.unregister_push_device('leo-phone');
reset role;
select is((select count(*) from private.push_devices where token = 'leo-phone')::int, 1,
  'nobody can remove the device of another person');

set local role anon;
select throws_ok($$select public.register_push_device('x')$$, '42501', null,
  'signed-out callers cannot register a device');
reset role;

-- An installed version that still writes the profile.
select pg_temp.act_as((select eve from ids));
update public.profiles set fcm_token = 'eve-old-app' where id = (select eve from ids);
reset role;
select is((select user_id from private.push_devices where token = 'eve-old-app'),
  (select eve from ids), 'old app versions still register their device');
select is((select fcm_token from public.profiles where id = (select eve from ids)), null,
  'and the token never stays in profiles');

-- The same phone, another account.
select pg_temp.act_as((select ana from ids));
select public.register_push_device('eve-old-app', 'ios', 'es', 'UTC', '2.12.0');
reset role;
select is((select user_id from private.push_devices where token = 'eve-old-app'),
  (select ana from ids), 'a phone that changes account stops getting the old one''s pushes');
select pg_temp.act_as((select ana from ids));
select public.unregister_push_device('eve-old-app');
reset role;
select is((select count(*) from private.push_devices where token = 'eve-old-app')::int, 0,
  'signing out removes the device');

-- Quiet hours off for Leo while the triggers are tested.
insert into public.notification_preferences (user_id, quiet_hours)
select leo, false from ids;

-- Friendships ---------------------------------------------------------------------

select pg_temp.act_as((select ana from ids));
insert into public.friendships (requester_id, addressee_id) select ana, leo from ids;
select is(pg_temp.has((select leo from ids), 'friend_request'), 1, 'a request notifies the addressee');
select is((select count(*) from public.notifications)::int, 0,
  'the sender does not see the other person''s notification');

select pg_temp.act_as((select leo from ids));
select is((select count(*) from public.notifications)::int, 1, 'the owner sees it');
select throws_ok(
  $$insert into public.notifications (user_id, type, group_key)
    values ((select leo from ids), 'system', 'x')$$, '42501', null,
  'nobody writes notifications from the app');
select throws_ok($$delete from public.notifications$$, '42501', null,
  'nobody deletes notifications from the app');
select throws_ok($$update public.notifications set data = '{}'$$, '42501', null,
  'the owner cannot change what it says');
update public.friendships set status = 'accepted'
where addressee_id = (select leo from ids);
select isnt((select read_at from public.notifications where type = 'friend_request'), null,
  'answering the request marks it read');
select is(pg_temp.has((select ana from ids), 'friend_accepted'), 1, 'accepting notifies the requester');

-- Shared tasks ----------------------------------------------------------------------

select pg_temp.act_as((select ana from ids));
insert into public.tasks (id, owner_id, title)
select '00000000-0000-0000-0000-0000000000d1'::uuid, ana, 'Buy coffee' from ids;
select is(pg_temp.has((select leo from ids), 'task_edited'), 0, 'a private task tells nobody');
insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
select '00000000-0000-0000-0000-0000000000d1'::uuid, leo, ana from ids;
select is(pg_temp.has((select leo from ids), 'task_shared'), 1, 'sharing notifies the friend');

reset role;
select is((select count(*) from pgmq.q_push q join public.notifications n
             on n.id = (q.message ->> 'notification_id')::uuid
           where n.type = 'task_shared')::int, 1, 'and queues a push');
select is((select count(*) from pgmq.q_push where message::text ilike '%coffee%')::int, 0,
  'no task title waits in the queue');
select set_config('test.queued', pg_temp.queued()::text, true);

select pg_temp.act_as((select ana from ids));
update public.tasks set title = 'Buy good coffee' where id = '00000000-0000-0000-0000-0000000000d1';
select is(pg_temp.has((select leo from ids), 'task_edited'), 1, 'an edit reaches the inbox');
select is(pg_temp.queued(), current_setting('test.queued')::int, 'but sends no push');
update public.tasks set description = 'beans' where id = '00000000-0000-0000-0000-0000000000d1';
update public.tasks set title = 'Buy the best coffee' where id = '00000000-0000-0000-0000-0000000000d1';
select pg_temp.act_as((select leo from ids));
select is((select data ->> 'count' from public.notifications where type = 'task_edited'), '2',
  'unread repeats are one counted row; notes do not count');

update public.tasks set status = 'completed' where id = '00000000-0000-0000-0000-0000000000d1';
select is(pg_temp.has((select ana from ids), 'task_completed'), 1,
  'the owner is told when a friend completes the task');
select is(pg_temp.has((select leo from ids), 'task_completed'), 0,
  'whoever completed it is not');

-- Nudges -----------------------------------------------------------------------------

select pg_temp.act_as((select ana from ids));
insert into public.nudges (sender_id, recipient_id, task_id)
select ana, leo, '00000000-0000-0000-0000-0000000000d1'::uuid from ids;
reset role;
update public.nudges set created_at = now() - interval '31 minutes';
select pg_temp.act_as((select ana from ids));
insert into public.nudges (sender_id, recipient_id, task_id)
select ana, leo, '00000000-0000-0000-0000-0000000000d1'::uuid from ids;
reset role;
select is(pg_temp.has((select leo from ids), 'nudge'), 1, 'two nudges about a task are one row');
select is((select count(*) from pgmq.q_push q join public.notifications n
             on n.id = (q.message ->> 'notification_id')::uuid
           where n.type = 'nudge')::int, 1, 'and one push waiting');

-- What the push function gets ---------------------------------------------------------

set local role service_role;
create temp table batch as select * from public.push_batch(100, 60);
select is((select jsonb_array_length(devices) from batch where notification ->> 'type' = 'nudge'),
  2, 'a push goes to every device');
select is((select notification ->> 'actor' from batch where notification ->> 'type' = 'nudge'),
  'ana', 'with who did it');
select is((select notification -> 'data' ->> 'task_title' from batch
           where notification ->> 'type' = 'nudge'), 'Buy the best coffee', 'and the task');
select is((select count(*) from batch where notification ->> 'type' = 'friend_request')::int, 0,
  'one that was read meanwhile is not sent');

select public.push_retry(
  (select msg_id from batch where notification ->> 'type' = 'nudge'),
  array[(select (devices -> 0 ->> 'id')::uuid from batch where notification ->> 'type' = 'nudge')]);
reset role;
select pgmq.set_vt('push', msg_id, 0) from batch where notification ->> 'type' = 'nudge';
set local role service_role;
create temp table again as select * from public.push_batch(100, 60);
select is((select jsonb_array_length(devices) from again where notification ->> 'type' = 'nudge'),
  1, 'a retry goes only to the device that missed it');
select public.push_clear_token('leo-tablet');
reset role;
select is((select count(*) from private.push_devices where token = 'leo-tablet')::int, 0,
  'a rejected token is removed');

-- Preferences ---------------------------------------------------------------------------

select pg_temp.act_as((select leo from ids));
update public.notification_preferences set social = 'in_app', tasks = 'none';
select is((select count(*) from public.notification_preferences)::int, 1, 'I see my preferences');
select pg_temp.act_as((select eve from ids));
select is((select count(*) from public.notification_preferences)::int, 0,
  'and nobody else''s');
select throws_ok(
  $$insert into public.notification_preferences (user_id) values ((select ana from ids))$$,
  '42501', null, 'nor can anyone set them for another person');

reset role;
select pgmq.purge_queue('push');
update public.notifications set read_at = now();
select isnt(private.notify((select leo from ids), 'nudge',
  jsonb_build_object('actor_id', (select ana from ids))), null, 'in_app keeps the inbox');
select is(pg_temp.queued(), 0, 'without a push');
select is(private.notify((select leo from ids), 'task_shared',
  jsonb_build_object('actor_id', (select ana from ids))), null, 'none keeps nothing');
select is(pg_temp.queued(), 0, 'and pushes nothing');

-- Turned off after it was queued.
update public.notification_preferences set social = 'all';
select private.notify((select leo from ids), 'friend_accepted',
  jsonb_build_object('actor_id', (select ana from ids)));
select is(pg_temp.queued(), 1, 'a push is waiting');
update public.notification_preferences set social = 'in_app';
select is((select count(*) from public.push_batch(10, 60) where notification is not null)::int, 0,
  'turning the topic off stops a push already waiting');

-- Quiet hours (Leo's phone is in UTC) -------------------------------------------------------

update public.notification_preferences set quiet_hours = true, social = 'all';
select results_eq(
  $$select private.quiet_delay((select leo from ids), ('2026-12-30 ' || t || '+00')::timestamptz)
    from unnest(array['21:59', '22:00', '23:30', '07:59', '08:00']) with ordinality x(t, n)
    order by n$$,
  array[0, 36000, 30600, 60, 0], 'a push at night waits until the morning');
update public.notification_preferences set quiet_start = '13:00', quiet_end = '15:00';
select is(private.quiet_delay((select leo from ids), '2026-12-30 14:00+00'), 3600,
  'quiet hours inside one day work too');
select is(private.quiet_delay((select leo from ids), '2026-12-30 23:00+00'), 0,
  'and only then');
update private.push_devices set time_zone = 'Mars/Base' where token = 'leo-phone';
select is(private.quiet_delay((select leo from ids), '2026-12-30 14:00+00'), 0,
  'an unknown time zone never blocks a notification');
update private.push_devices set time_zone = 'UTC' where token = 'leo-phone';
update public.notification_preferences set
  quiet_start = ((now() at time zone 'UTC') - interval '1 hour')::time,
  quiet_end = ((now() at time zone 'UTC') + interval '1 hour')::time;
select pgmq.purge_queue('push');
select private.notify((select leo from ids), 'nudge',
  jsonb_build_object('actor_id', (select eve from ids)));
select ok((select vt > now() + interval '50 minutes' from pgmq.q_push),
  'notify leaves the push for the end of the quiet hours');

-- Streak ---------------------------------------------------------------------------------------

select pg_temp.act_as((select eve from ids));
insert into public.streak_days (user_id, day)
select eve, current_date - n from ids, generate_series(1, 6) n;
select is(pg_temp.has((select eve from ids), 'streak_milestone'), 0, 'six days are no milestone');
insert into public.streak_days (user_id, day) select eve, current_date from ids;
select is(pg_temp.has((select eve from ids), 'streak_milestone'), 1, 'the seventh is');
reset role;

-- Unsharing, retention and deleted accounts --------------------------------------------------------

update public.notification_preferences set tasks = 'all';
select pg_temp.act_as((select ana from ids));
delete from public.tasks where id = '00000000-0000-0000-0000-0000000000d1';
reset role;
select is(
  (select array_agg(distinct type) from public.notifications
   where user_id = (select leo from ids) and type like 'task%'),
  array['task_unshared'], 'deleting a task leaves only the news that it is gone');

insert into public.notifications (user_id, type, group_key, created_at)
select eve, 'system', 'old', now() - interval '91 days' from ids;
select private.run_notifications_retention();
select is((select count(*) from public.notifications where group_key = 'old')::int, 0,
  'notifications older than 90 days are deleted');

delete from auth.users where id = (select ana from ids);
select is((select count(*) from public.notifications n, ids
           where n.user_id = ids.ana or n.actor_id = ids.ana)::int, 0,
  'deleting an account removes its notifications, sent and received');

select * from finish();
rollback;
