-- Push queue with retries (docs/specs/groups-goals/SPEC-supabase-platform.md,
-- slice 3).
--
-- fcm_send keeps its signature, so no trigger changes, but it now enqueues
-- the push in the `push` pgmq queue instead of calling the fcm function.
-- kairo-push-drain checks the queue every 10 seconds and calls the `push`
-- Edge Function only when something is waiting. The function sends each
-- message; a failed one comes back after its visibility timeout, and after
-- 5 reads it is archived.

create extension if not exists pgmq;

do $$
begin
  if not exists (select 1 from pgmq.list_queues() where queue_name = 'push') then
    perform pgmq.create('push');
  end if;
end;
$$;

create or replace function public.fcm_send(
  target_user_id uuid,
  title text,
  body text,
  payload jsonb default '{}'::jsonb
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pgmq.send(
    'push',
    jsonb_build_object(
      'user_id', target_user_id,
      'title', title,
      'body', body,
      'data', coalesce(payload, '{}'::jsonb)
    )
  );
end;
$$;

revoke execute on function public.fcm_send(uuid, text, text, jsonb) from public, anon, authenticated;

-- The push function reaches the queue only through these, with the service
-- role. They are not callable by app users.

create or replace function public.push_read(p_qty int default 50, p_vt int default 60)
returns table (msg_id bigint, read_ct int, message jsonb)
language sql
security definer
set search_path = ''
as $$
  select r.msg_id, r.read_ct, r.message
  from pgmq.read('push', p_vt, least(greatest(p_qty, 1), 100)) r;
$$;

create or replace function public.push_delete(p_ids bigint[])
returns void
language sql
security definer
set search_path = ''
as $$
  select pgmq.delete('push', p_ids);
$$;

create or replace function public.push_archive(p_ids bigint[])
returns void
language sql
security definer
set search_path = ''
as $$
  select pgmq.archive('push', p_ids);
$$;

revoke execute on function public.push_read(int, int) from public, anon, authenticated;
revoke execute on function public.push_delete(bigint[]) from public, anon, authenticated;
revoke execute on function public.push_archive(bigint[]) from public, anon, authenticated;
grant execute on function public.push_read(int, int) to service_role;
grant execute on function public.push_delete(bigint[]) to service_role;
grant execute on function public.push_archive(bigint[]) to service_role;

-- Calls the push function only when a message is ready, so an idle project
-- costs no invocations.
create or replace function private.drain_push()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from pgmq.q_push where vt <= now() limit 1) then
    perform private.invoke_internal('push');
  end if;
end;
$$;

revoke execute on function private.drain_push() from public, anon, authenticated;

select cron.schedule('kairo-push-drain', '10 seconds', $$select private.drain_push()$$);
