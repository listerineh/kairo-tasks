-- Scheduled jobs (docs/specs/groups-goals/SPEC-supabase-platform.md, slice 2).
--
-- kairo-logs-retention  daily 03:00 UTC   logs older than 90 days go.
-- kairo-orphan-photos   Sunday 04:00 UTC  the storage-cleanup function removes
--                                         task-photos files no row points at.
--
-- Jobs are scheduled by name, so applying this again replaces them.

create extension if not exists pg_cron;

-- Server-side log lines (jobs, queue) use the same table as the app.
create or replace function private.log_server(
  p_level text,
  p_message text,
  p_data jsonb default '{}'::jsonb
) returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.logs (level, message, data, device_os, app_version)
  values (p_level, p_message, p_data, 'server', 'supabase');
$$;

revoke execute on function private.log_server(text, text, jsonb) from public, anon, authenticated;

-- Calls one of our Edge Functions from the database with the internal key
-- (the same Vault secret and header the push function has always checked).
-- Returns the pg_net request id, or null when the project is not set up.
create or replace function private.invoke_internal(
  p_function text,
  p_body jsonb default '{}'::jsonb
) returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  internal_key text;
  project_url text;
begin
  select decrypted_secret into internal_key
  from vault.decrypted_secrets where name = 'fcm_internal_key';
  select rtrim(decrypted_secret, '/') into project_url
  from vault.decrypted_secrets where name = 'project_url';

  if internal_key is null or project_url is null then
    return null;
  end if;

  return net.http_post(
    url := project_url || '/functions/v1/' || p_function,
    body := p_body,
    headers := jsonb_build_object(
      'x-fcm-internal-key', internal_key,
      'Content-Type', 'application/json'
    ),
    timeout_milliseconds := 10000
  );
end;
$$;

revoke execute on function private.invoke_internal(text, jsonb) from public, anon, authenticated;

-- Logs retention -------------------------------------------------------------

create or replace function private.run_logs_retention()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  removed int;
begin
  delete from public.logs where created_at < now() - interval '90 days';
  get diagnostics removed = row_count;
  perform private.log_server('info', 'job.logs_retention', jsonb_build_object('removed', removed));
exception when others then
  perform private.log_server('error', 'job.logs_retention', jsonb_build_object('error', sqlerrm));
end;
$$;

revoke execute on function private.run_logs_retention() from public, anon, authenticated;

-- Orphaned photo files ----------------------------------------------------------

-- Files in task-photos that no task_photos row points at, older than a day
-- (an upload in flight writes the files before the row). Called only by the
-- storage-cleanup function with the service role; files are then removed
-- through the Storage API, never by deleting from storage.objects.
create or replace function public.orphan_task_photo_files(p_limit int default 1000)
returns table (name text)
language sql
stable
security definer
set search_path = ''
as $$
  select o.name
  from storage.objects o
  where o.bucket_id = 'task-photos'
    and o.created_at < now() - interval '24 hours'
    and not exists (
      select 1 from public.task_photos p
      where p.path = o.name or p.thumb_path = o.name
    )
  order by o.created_at
  limit least(greatest(p_limit, 1), 1000);
$$;

revoke execute on function public.orphan_task_photo_files(int) from public, anon, authenticated;
grant execute on function public.orphan_task_photo_files(int) to service_role;

-- Schedules -------------------------------------------------------------------

select cron.schedule(
  'kairo-logs-retention',
  '0 3 * * *',
  $$select private.run_logs_retention()$$
);

select cron.schedule(
  'kairo-orphan-photos',
  '0 4 * * 0',
  $$select private.invoke_internal('storage-cleanup')$$
);
