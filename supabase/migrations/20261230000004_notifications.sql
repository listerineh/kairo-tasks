-- Notifications (docs/specs/groups-goals/SPEC-notifications.md).
--
-- One inbox row per person and notification, one way to write it
-- (`private.notify`), preferences the server obeys, and every device of the
-- person instead of the last one that signed in.
--
-- The push queue now holds only a notification id. The push function reads
-- the row when it sends, so no task title waits in the queue, and a push
-- that was read or turned off meanwhile is never sent.
--
-- Deploy the `push` function of the same change BEFORE applying this: until
-- `push_batch` exists it leaves the queue untouched, while the old one would
-- not understand the new messages.

-- 1. Catalog ------------------------------------------------------------------
-- Mirrored in lib/features/notifications/domain/notification_type.dart and
-- supabase/functions/push/templates.ts.

create table private.notification_types (
  type text primary key,
  category text not null
    check (category in ('tasks', 'social', 'streak', 'focus', 'system')),
  -- False: it only shows in the inbox.
  push boolean not null default true
);

revoke all on private.notification_types from public, anon, authenticated;

insert into private.notification_types (type, category, push) values
  ('friend_request', 'social', true),
  ('friend_accepted', 'social', true),
  ('nudge', 'social', true),
  ('task_shared', 'tasks', true),
  ('task_completed', 'tasks', true),
  ('task_edited', 'tasks', false),
  ('task_unshared', 'tasks', true),
  -- The app celebrates the milestone itself; the inbox keeps it.
  ('streak_milestone', 'streak', false),
  ('system', 'system', true);

-- 2. Inbox --------------------------------------------------------------------

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  type text not null references private.notification_types (type),
  -- Who did it. Their account going away takes the row with it.
  actor_id uuid references public.profiles (id) on delete cascade,
  -- Deleting the task removes what was said about it.
  task_id uuid references public.tasks (id) on delete cascade,
  -- `task_title` (as it was), `days` (streak) and `count` (repeats).
  data jsonb not null default '{}'::jsonb,
  -- What it is about: repeats with the same key replace each other.
  group_key text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index idx_notifications_user_time
  on public.notifications (user_id, created_at desc);
create index idx_notifications_unread
  on public.notifications (user_id, group_key) where read_at is null;
create index idx_notifications_actor on public.notifications (actor_id);
create index idx_notifications_task on public.notifications (task_id);
create index idx_notifications_created on public.notifications (created_at);

alter table public.notifications enable row level security;

create policy "Users can see their notifications"
  on public.notifications for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Users can mark their notifications"
  on public.notifications for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Only the server writes rows; the owner changes nothing but `read_at`.
revoke all on public.notifications from public, anon, authenticated;
grant select on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;

alter publication supabase_realtime add table public.notifications;

-- 3. Preferences ----------------------------------------------------------------
-- No row means the defaults. The time zone is not here: it is the one of the
-- device used last, so it follows a person who travels.

create table public.notification_preferences (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  -- `all`: push and inbox. `in_app`: inbox only. `none`: nothing.
  tasks text not null default 'all' check (tasks in ('all', 'in_app', 'none')),
  social text not null default 'all' check (social in ('all', 'in_app', 'none')),
  streak text not null default 'all' check (streak in ('all', 'in_app', 'none')),
  focus text not null default 'all' check (focus in ('all', 'in_app', 'none')),
  quiet_hours boolean not null default true,
  quiet_start time not null default '22:00',
  quiet_end time not null default '08:00',
  hide_content boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table public.notification_preferences enable row level security;

create policy "Users can see their notification preferences"
  on public.notification_preferences for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Users can create their notification preferences"
  on public.notification_preferences for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy "Users can change their notification preferences"
  on public.notification_preferences for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke all on public.notification_preferences from public, anon, authenticated;
grant select, insert, update on public.notification_preferences to authenticated;

-- 4. Devices --------------------------------------------------------------------

create table private.push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  token text not null unique,
  platform text,
  locale text not null default 'es' check (locale in ('es', 'en')),
  time_zone text,
  app_version text,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create index idx_push_devices_user
  on private.push_devices (user_id, last_seen_at desc);

alter table private.push_devices enable row level security;
revoke all on private.push_devices from public, anon, authenticated;

insert into private.push_devices (user_id, token, locale, last_seen_at)
select t.user_id, t.token,
       case when p.language = 'en' then 'en' else 'es' end, t.updated_at
from private.push_tokens t
join public.profiles p on p.id = t.user_id
on conflict (token) do nothing;

-- A token belongs to one installation: signing in with another account on
-- the same phone moves it, so the previous person's pushes stop there.
create function private.save_push_device(
  p_user uuid,
  p_token text,
  p_platform text,
  p_locale text,
  p_time_zone text,
  p_app_version text
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_user is null or coalesce(p_token, '') = '' or length(p_token) > 4096 then
    return;
  end if;
  insert into private.push_devices
    (user_id, token, platform, locale, time_zone, app_version)
  values (
    p_user, p_token, left(p_platform, 20),
    case when p_locale = 'en' then 'en' else 'es' end,
    left(p_time_zone, 64), left(p_app_version, 32)
  )
  on conflict (token) do update set
    user_id = excluded.user_id,
    platform = coalesce(excluded.platform, private.push_devices.platform),
    locale = excluded.locale,
    time_zone = coalesce(excluded.time_zone, private.push_devices.time_zone),
    app_version = coalesce(excluded.app_version, private.push_devices.app_version),
    last_seen_at = now();

  -- The ten used last: old installations never pile up.
  delete from private.push_devices d
  where d.user_id = p_user
    and d.id not in (
      select k.id from private.push_devices k
      where k.user_id = p_user
      order by k.last_seen_at desc, k.id
      limit 10
    );
end;
$$;

revoke execute on function
  private.save_push_device(uuid, text, text, text, text, text)
  from public, anon, authenticated;

create function private.register_my_push_device(
  p_token text, p_platform text, p_locale text, p_time_zone text,
  p_app_version text
) returns void
language sql
security definer
set search_path = ''
as $$
  select private.save_push_device(
    (select auth.uid()), p_token, p_platform, p_locale, p_time_zone,
    p_app_version);
$$;

create function private.unregister_my_push_device(p_token text) returns void
language sql
security definer
set search_path = ''
as $$
  delete from private.push_devices d
  where d.token = p_token and d.user_id = (select auth.uid());
$$;

revoke execute on function
  private.register_my_push_device(text, text, text, text, text)
  from public, anon;
revoke execute on function private.unregister_my_push_device(text)
  from public, anon;
grant execute on function
  private.register_my_push_device(text, text, text, text, text)
  to authenticated;
grant execute on function private.unregister_my_push_device(text)
  to authenticated;

-- What the API exposes: plain wrappers without rights of their own.
create function public.register_push_device(
  p_token text,
  p_platform text default null,
  p_locale text default 'es',
  p_time_zone text default null,
  p_app_version text default null
) returns void
language sql
set search_path = ''
as $$
  select private.register_my_push_device(
    p_token, p_platform, p_locale, p_time_zone, p_app_version);
$$;

create function public.unregister_push_device(p_token text) returns void
language sql
set search_path = ''
as $$
  select private.unregister_my_push_device(p_token);
$$;

revoke execute on function
  public.register_push_device(text, text, text, text, text) from public, anon;
revoke execute on function public.unregister_push_device(text) from public, anon;
grant execute on function
  public.register_push_device(text, text, text, text, text) to authenticated;
grant execute on function public.unregister_push_device(text) to authenticated;

-- Installed versions still write `profiles.fcm_token`.
create or replace function private.profiles_hide_private_data()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.fcm_token is not null then
    -- On insert the account exists already (auth.users), so this is safe.
    perform private.save_push_device(
      new.id, new.fcm_token, null, new.language, null, null);
    new.fcm_token := null;
  end if;
  new.email := null;
  return new;
end;
$$;

revoke execute on function private.profiles_hide_private_data()
  from public, anon, authenticated;

drop function public.push_token(uuid);
drop table private.push_tokens;

-- 5. Notify ---------------------------------------------------------------------

create function private.notification_level(p_user uuid, p_category text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select case p_category
              when 'tasks' then p.tasks
              when 'social' then p.social
              when 'streak' then p.streak
              when 'focus' then p.focus
            end
     from public.notification_preferences p where p.user_id = p_user),
    'all');
$$;

-- Seconds until the person's quiet hours end; 0 outside them. Without a
-- known time zone (only old app versions) there is nothing to wait for.
create function private.quiet_delay(
  p_user uuid,
  p_now timestamptz default now()
) returns int
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  is_on boolean := true;
  starts time := '22:00';
  ends time := '08:00';
  zone text;
  here timestamp;
  until timestamp;
begin
  select p.quiet_hours, p.quiet_start, p.quiet_end
    into is_on, starts, ends
    from public.notification_preferences p where p.user_id = p_user;
  if not found then
    is_on := true; starts := '22:00'; ends := '08:00';
  end if;
  if not is_on or starts = ends then return 0; end if;

  select d.time_zone into zone
    from private.push_devices d
    where d.user_id = p_user and d.time_zone is not null
    order by d.last_seen_at desc limit 1;
  if zone is null then return 0; end if;

  begin
    here := p_now at time zone zone;
  exception when invalid_parameter_value then
    return 0;
  end;

  if starts < ends then
    if here::time < starts or here::time >= ends then return 0; end if;
    until := here::date + ends;
  elsif here::time >= starts then
    until := here::date + 1 + ends;
  elsif here::time < ends then
    until := here::date + ends;
  else
    return 0;
  end if;
  return greatest(
    0, ceil(extract(epoch from (until at time zone zone) - p_now)))::int;
end;
$$;

-- The only way to notify someone. `p_data` may hold `actor_id`, `task_id`,
-- `task_title` and `days`; never a finished sentence.
create function private.notify(
  p_user uuid,
  p_type text,
  p_data jsonb default '{}'::jsonb
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  kind private.notification_types;
  person_level text;
  actor uuid := (p_data ->> 'actor_id')::uuid;
  task uuid := (p_data ->> 'task_id')::uuid;
  extra jsonb := jsonb_strip_nulls(p_data - 'actor_id' - 'task_id');
  about text;
  row_id uuid;
begin
  select * into kind from private.notification_types t where t.type = p_type;
  if not found then
    raise exception 'unknown notification type: %', p_type;
  end if;

  -- An account being deleted: nobody to tell, or nobody to name.
  if not exists (select 1 from public.profiles p where p.id = p_user) then
    return null;
  end if;
  if not exists (select 1 from public.profiles p where p.id = actor) then
    actor := null;
  end if;
  if not exists (select 1 from public.tasks t where t.id = task) then
    task := null;
  end if;

  person_level := private.notification_level(p_user, kind.category);
  if person_level = 'none' then return null; end if;

  about := p_type || ':' || coalesce(
    task::text, extra ->> 'days', actor::text, gen_random_uuid()::text);

  -- The same person about the same thing, still unread: one row, counted.
  update public.notifications n
    set created_at = now(),
        data = extra || jsonb_build_object(
          'count', coalesce((n.data ->> 'count')::int, 1) + 1)
    where n.user_id = p_user
      and n.group_key = about
      and n.actor_id is not distinct from actor
      and n.read_at is null
    returning n.id into row_id;

  if row_id is null then
    insert into public.notifications
      (user_id, type, actor_id, task_id, data, group_key)
    values (p_user, p_type, actor, task, extra, about)
    returning id into row_id;
  end if;

  if kind.push and person_level = 'all'
    and exists (select 1 from private.push_devices d where d.user_id = p_user)
    -- One already waiting (quiet hours) will send the newest state.
    and not exists (
      select 1 from pgmq.q_push q
      where q.message ->> 'notification_id' = row_id::text and q.read_ct = 0
    )
  then
    perform pgmq.send(
      'push',
      jsonb_build_object('notification_id', row_id),
      private.quiet_delay(p_user));
  end if;
  return row_id;
end;
$$;

revoke execute on function private.notification_level(uuid, text)
  from public, anon, authenticated;
revoke execute on function private.quiet_delay(uuid, timestamptz)
  from public, anon, authenticated;
revoke execute on function private.notify(uuid, text, jsonb)
  from public, anon, authenticated;

-- 6. What the push function uses --------------------------------------------------

-- Reads up to p_qty waiting messages with everything needed to send them.
-- `notification` is null when it must not be sent any more: deleted, read,
-- or turned off after it was queued.
create function public.push_batch(p_qty int default 50, p_vt int default 60)
returns table (msg_id bigint, read_ct int, notification jsonb, devices jsonb)
language sql
security definer
set search_path = ''
as $$
  with picked as materialized (
    select r.msg_id, r.read_ct, r.message
    from pgmq.read('push', p_vt, least(greatest(p_qty, 1), 100)) r
  )
  select
    m.msg_id,
    m.read_ct,
    case when n.id is null then null else jsonb_build_object(
      'id', n.id,
      'type', n.type,
      'category', t.category,
      'actor_id', n.actor_id,
      'actor', coalesce(nullif(a.display_name, ''), a.username),
      'task_id', n.task_id,
      'data', n.data,
      'group_key', n.group_key,
      'hide_content', coalesce(p.hide_content, false),
      'unread', (select count(*) from public.notifications u
                 where u.user_id = n.user_id and u.read_at is null)
    ) end,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', d.id, 'token', d.token, 'locale', d.locale))
      from private.push_devices d
      where d.user_id = n.user_id
        -- A retry goes only to the devices that missed it.
        and (m.message -> 'device_ids' is null
             or m.message -> 'device_ids' ? d.id::text)
    ), '[]'::jsonb)
  from picked m
  left join lateral (
    select x.* from public.notifications x
    where x.id = (m.message ->> 'notification_id')::uuid
      and x.read_at is null
      and private.notification_level(
        x.user_id,
        (select y.category from private.notification_types y
         where y.type = x.type)) = 'all'
  ) n on true
  left join private.notification_types t on t.type = n.type
  left join public.profiles a on a.id = n.actor_id
  left join public.notification_preferences p on p.user_id = n.user_id;
$$;

-- Leaves a message in the queue for the devices that did not get it.
create function public.push_retry(p_id bigint, p_device_ids uuid[])
returns void
language sql
security definer
set search_path = ''
as $$
  update pgmq.q_push q
  set message = q.message
    || jsonb_build_object('device_ids', to_jsonb(p_device_ids))
  where q.msg_id = p_id;
$$;

-- Clears only the token that was rejected, never a newer one.
drop function public.push_clear_token(uuid, text);
create function public.push_clear_token(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from private.push_devices d where d.token = p_token;
$$;

drop function public.push_read(int, int);

revoke execute on function public.push_batch(int, int)
  from public, anon, authenticated;
revoke execute on function public.push_retry(bigint, uuid[])
  from public, anon, authenticated;
revoke execute on function public.push_clear_token(text)
  from public, anon, authenticated;
grant execute on function public.push_batch(int, int) to service_role;
grant execute on function public.push_retry(bigint, uuid[]) to service_role;
grant execute on function public.push_clear_token(text) to service_role;

-- 7. Retention --------------------------------------------------------------------

create function private.run_notifications_retention()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  removed int;
begin
  delete from public.notifications where created_at < now() - interval '90 days';
  get diagnostics removed = row_count;
  perform private.log_server('info', 'job.notifications_retention',
    jsonb_build_object('removed', removed));
exception when others then
  perform private.log_server('error', 'job.notifications_retention',
    jsonb_build_object('error', sqlerrm));
end;
$$;

revoke execute on function private.run_notifications_retention()
  from public, anon, authenticated;

select cron.schedule(
  'kairo-notifications-retention',
  '15 3 * * *',
  $$select private.run_notifications_retention()$$
);
