-- Scheduled jobs and the push queue (SPEC-supabase-platform, slices 2 and 3).
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

create function pg_temp.new_user(name text) returns uuid
language plpgsql as $$
declare uid uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data)
  values (uid, name || '@test.local', 'authenticated', 'authenticated',
          jsonb_build_object('username', name, 'display_name', name));
  return uid;
end $$;

-- Jobs ------------------------------------------------------------------------

select is(
  (select schedule from cron.job where jobname = 'kairo-logs-retention'),
  '0 3 * * *', 'logs retention runs daily at 03:00 UTC');
select is(
  (select schedule from cron.job where jobname = 'kairo-orphan-photos'),
  '0 4 * * 0', 'orphan photo cleanup runs on Sundays at 04:00 UTC');
select is(
  (select schedule from cron.job where jobname = 'kairo-push-drain'),
  '10 seconds', 'the push queue is checked every 10 seconds');

insert into public.logs (level, message, created_at) values
  ('info', 'old', now() - interval '91 days'),
  ('info', 'recent', now() - interval '89 days');
select private.run_logs_retention();
select is((select count(*) from public.logs where message = 'old')::int, 0,
  'logs older than 90 days are deleted');
select is((select count(*) from public.logs where message = 'recent')::int, 1,
  'logs from the last 90 days stay');

-- Orphaned photo files ------------------------------------------------------------

create temp table u as select pg_temp.new_user('photographer') as id;
insert into public.tasks (id, owner_id, title)
select '00000000-0000-0000-0000-0000000000c1'::uuid, id, 'with photo' from u;
insert into public.task_photos (task_id, owner_id, path, thumb_path, width, height, taken_at)
select '00000000-0000-0000-0000-0000000000c1'::uuid, id, 'kept.jpg', 'kept_thumb.jpg', 1, 1, now() from u;
insert into storage.objects (bucket_id, name, created_at) values
  ('task-photos', 'kept.jpg', now() - interval '2 days'),
  ('task-photos', 'kept_thumb.jpg', now() - interval '2 days'),
  ('task-photos', 'orphan.jpg', now() - interval '2 days'),
  ('task-photos', 'in_flight.jpg', now() - interval '1 hour');
select is(
  array(select name from public.orphan_task_photo_files()),
  array['orphan.jpg'],
  'only files with no row, older than a day, are orphans');

-- Push queue ----------------------------------------------------------------------

select public.fcm_send((select id from u), 'Hola', 'Cuerpo', '{"k":"v"}');
select is(
  (select message->>'title' from pgmq.q_push order by msg_id desc limit 1),
  'Hola', 'fcm_send enqueues the push');
select is(
  (select message->'data'->>'k' from pgmq.q_push order by msg_id desc limit 1),
  'v', 'the payload travels with it');

select is((select count(*) from public.push_read(10, 60))::int, 1, 'the worker reads it');
select is((select count(*) from public.push_read(10, 60))::int, 0,
  'a read message is hidden until its visibility timeout');

-- Not an API for app users.
set local role authenticated;
select throws_ok($$select public.push_read(1, 1)$$, '42501', null,
  'app users cannot read the queue');
select throws_ok($$select * from public.orphan_task_photo_files()$$, '42501', null,
  'app users cannot list orphaned files');
select throws_ok($$select public.fcm_send(gen_random_uuid(), 'x', 'y')$$, '42501', null,
  'app users cannot send pushes');
reset role;

select * from finish();
rollback;
