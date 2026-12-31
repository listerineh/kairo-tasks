-- Scheduled jobs (SPEC-supabase-platform, slice 2). The push queue is tested
-- in 06_notifications.test.sql.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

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

-- Not an API for app users.
set local role authenticated;
select throws_ok($$select * from public.orphan_task_photo_files()$$, '42501', null,
  'app users cannot list orphaned files');
reset role;

select * from finish();
rollback;
