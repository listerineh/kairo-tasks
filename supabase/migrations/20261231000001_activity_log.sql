-- The activity log: what each person achieves, one row per achievement, and
-- how many per day (docs/specs/groups-goals/SPEC-activity-log.md, ADR 0009).
--
-- Only triggers write here. No text is copied: titles are read from their
-- own tables when a feed is built (20261231000002), so a rename shows
-- everywhere and nothing outlives a deleted task.
--
-- New columns have defaults and old apps never send them, so installed
-- versions keep working. Apply this BEFORE releasing an app that sends them.

alter table public.profiles
  add column activity_visibility text not null default 'counts'
    check (activity_visibility in ('details', 'counts', 'none'));

alter table public.tasks
  add column published boolean not null default true,
  add column completed_day date;

alter table public.goals
  add column completed_day date;

-- When and which day ----------------------------------------------------------------

-- The date it is at `p_at` where this person is: the time zone of the device
-- they used last, or UTC.
create function private.local_date(p_at timestamptz, p_user uuid)
returns date
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  zone text;
begin
  select d.time_zone into zone
  from private.push_devices d
  where d.user_id = p_user and d.time_zone is not null
  order by d.last_seen_at desc
  limit 1;
  return (p_at at time zone coalesce(zone, 'UTC'))::date;
exception when invalid_parameter_value then
  return (p_at at time zone 'UTC')::date;
end;
$$;

-- What the phone says, within limits: never the future, at most 30 days ago,
-- and a day at most one away from the UTC date. Anything else is now.
create function private.completion_time(p_at timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select case
    when p_at <= now() and p_at >= now() - interval '30 days' then p_at
    else now()
  end;
$$;

create function private.completion_day(p_at timestamptz, p_day date, p_user uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when abs(p_day - (p_at at time zone 'UTC')::date) <= 1 then p_day
    else private.local_date(p_at, p_user)
  end;
$$;

-- Used to write the server's time over whatever the phone sent, so a task
-- completed offline counted for the day it was synced.
create or replace function public.tasks_set_completed_at()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from 'completed' then
    new.completed_at := null;
    new.completed_day := null;
  elsif tg_op = 'UPDATE' and old.status = 'completed' then
    new.completed_at := coalesce(old.completed_at, now());
    new.completed_day := old.completed_day;
  else
    new.completed_at := private.completion_time(new.completed_at);
    new.completed_day := private.completion_day(
      new.completed_at, new.completed_day,
      case when tg_op = 'INSERT' then new.owner_id
           else coalesce((select auth.uid()), new.owner_id) end);
  end if;
  return new;
end;
$$;

create function private.goals_set_completed_day() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.completed_at is null then
    new.completed_day := null;
  elsif tg_op = 'UPDATE' and old.completed_at is not null then
    new.completed_at := old.completed_at;
    new.completed_day := old.completed_day;
  else
    new.completed_at := private.completion_time(new.completed_at);
    new.completed_day := private.completion_day(
      new.completed_at, new.completed_day, new.owner_id);
  end if;
  return new;
end;
$$;

create trigger goals_set_completed_day
  before insert or update on public.goals
  for each row execute function private.goals_set_completed_day();

-- A friend the task is shared with may edit it, but not decide whether it is
-- published, nor become its owner to do so.
create function private.tasks_keep_owner_choices() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) <> old.owner_id then
    new.owner_id := old.owner_id;
    new.published := old.published;
  end if;
  return new;
end;
$$;

create trigger tasks_keep_owner_choices
  before update on public.tasks
  for each row
  when (new.owner_id is distinct from old.owner_id
        or new.published is distinct from old.published)
  execute function private.tasks_keep_owner_choices();

-- Tables ------------------------------------------------------------------------------

create table public.activities (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('task', 'goal', 'streak')),
  task_id uuid unique references public.tasks (id) on delete cascade,
  goal_id uuid unique references public.goals (id) on delete cascade,
  streak_days int check (streak_days in (7, 30, 100, 365)),
  -- The actor completed someone else's task: only who can see that task may
  -- read its title.
  shared_task boolean not null default false,
  occurred_at timestamptz not null,
  day date not null,
  published boolean not null default true,
  hidden_at timestamptz,
  created_at timestamptz not null default now(),
  check (case kind
    when 'task' then num_nonnulls(goal_id, streak_days) = 0 and task_id is not null
    when 'goal' then num_nonnulls(task_id, streak_days) = 0 and goal_id is not null
    else num_nonnulls(task_id, goal_id) = 0 and streak_days is not null
  end),
  unique (actor_id, streak_days, day)
);

create index idx_activities_feed
  on public.activities (actor_id, occurred_at desc, id desc)
  where hidden_at is null;
create index idx_activities_day on public.activities (actor_id, day);
create index idx_activities_shared
  on public.activities (actor_id) where shared_task and hidden_at is null;

create table public.activity_days (
  user_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  tasks int not null,
  goals int not null,
  photos int not null,
  published_tasks int not null,
  published_goals int not null,
  published_photos int not null,
  last_published_at timestamptz,
  primary key (user_id, day)
);

alter table public.activities enable row level security;
alter table public.activity_days enable row level security;

create policy "Users can see their activities"
  on public.activities for select to authenticated
  using (actor_id = (select auth.uid()));
create policy "Users can see their activity days"
  on public.activity_days for select to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.activities from public, anon, authenticated;
revoke all on public.activity_days from public, anon, authenticated;
grant select on public.activities to authenticated;
grant select on public.activity_days to authenticated;

-- Counting ------------------------------------------------------------------------------

-- Recounts one day from the activities, so the numbers cannot drift. The
-- lock makes two completions at once count each other.
create function private.recount_activity_day(p_user uuid, p_day date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- The account is being deleted.
  if not exists (select 1 from public.profiles p where p.id = p_user) then
    return;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('activity:' || p_user, 0));
  delete from public.activity_days d where d.user_id = p_user and d.day = p_day;
  insert into public.activity_days
  select p_user, p_day,
         count(*) filter (where a.kind = 'task'),
         count(*) filter (where a.kind = 'goal'),
         count(ph.id),
         count(*) filter (where a.kind = 'task' and a.published),
         count(*) filter (where a.kind = 'goal' and a.published),
         count(ph.id) filter (where a.published),
         max(a.occurred_at) filter (where a.published)
  from public.activities a
  left join public.task_photos ph on ph.task_id = a.task_id
  where a.actor_id = p_user and a.day = p_day
    and a.kind in ('task', 'goal') and a.hidden_at is null
  having count(*) > 0;
end;
$$;

create function private.activities_recount() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op <> 'INSERT' then
    perform private.recount_activity_day(old.actor_id, old.day);
  end if;
  if tg_op = 'INSERT' or (tg_op = 'UPDATE' and new.day <> old.day) then
    perform private.recount_activity_day(new.actor_id, new.day);
  end if;
  return null;
end;
$$;

create trigger activities_recount
  after insert or update or delete on public.activities
  for each row execute function private.activities_recount();

create function private.task_photos_recount() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.recount_activity_day(a.actor_id, a.day)
  from public.activities a
  where a.task_id = case when tg_op = 'DELETE' then old.task_id else new.task_id end;
  return null;
end;
$$;

create trigger task_photos_recount
  after insert or delete on public.task_photos
  for each row execute function private.task_photos_recount();

-- Recording -----------------------------------------------------------------------------

create function private.log_task() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  doer uuid := new.owner_id;
begin
  if tg_op = 'UPDATE' then
    if new.status <> 'completed' then
      update public.activities a set hidden_at = now()
      where a.task_id = new.id and a.hidden_at is null;
      return null;
    end if;
    if old.status = 'completed' then
      update public.activities a set published = new.published
      where a.task_id = new.id;
      return null;
    end if;
    doer := coalesce((select auth.uid()), new.owner_id);
  end if;

  -- One activity per task: of whoever checked it last.
  delete from public.activities a where a.task_id = new.id and a.actor_id <> doer;
  insert into public.activities as a
    (actor_id, kind, task_id, shared_task, occurred_at, day, published)
  values (doer, 'task', new.id, doer <> new.owner_id,
          new.completed_at, new.completed_day, new.published)
  on conflict (task_id) do update set
    hidden_at = null,
    published = excluded.published,
    -- Checked again the same day: its first time, so nobody returns to the
    -- top of the feed by checking and unchecking.
    occurred_at = case when a.day = excluded.day
      then a.occurred_at else excluded.occurred_at end,
    day = excluded.day;
  return null;
end;
$$;

create trigger log_task_inserted
  after insert on public.tasks
  for each row when (new.status = 'completed')
  execute function private.log_task();
create trigger log_task_updated
  after update on public.tasks
  for each row
  when ((old.status = 'completed') is distinct from (new.status = 'completed')
        or (new.status = 'completed' and new.published <> old.published))
  execute function private.log_task();

create function private.log_goal() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.completed_at is null then
    update public.activities a set hidden_at = now()
    where a.goal_id = new.id and a.hidden_at is null;
    return null;
  end if;
  insert into public.activities as a (actor_id, kind, goal_id, occurred_at, day)
  values (new.owner_id, 'goal', new.id, new.completed_at, new.completed_day)
  on conflict (goal_id) do update set
    hidden_at = null,
    published = true,
    occurred_at = case when a.day = excluded.day
      then a.occurred_at else excluded.occurred_at end,
    day = excluded.day;
  return null;
end;
$$;

create trigger log_goal_inserted
  after insert on public.goals
  for each row when (new.completed_at is not null)
  execute function private.log_goal();
create trigger log_goal_updated
  after update on public.goals
  for each row
  when ((old.completed_at is null) <> (new.completed_at is null))
  execute function private.log_goal();

-- Days in a row that end in `p_day` (0 when that day was not earned).
create function private.streak_length(p_user uuid, p_day date)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  -- Consecutive days ending in this one share the same `day + position`.
  select count(*)::int from (
    select d.day + (row_number() over (order by d.day desc))::int as run
    from public.streak_days d
    where d.user_id = p_user and d.day <= p_day
  ) s
  where s.run = p_day + 1;
$$;

create or replace function private.notify_streak_day() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  days int;
begin
  -- Days synced late (an old phone, a first import) are history, not news.
  if new.day < (now() at time zone 'utc')::date - 2 then return new; end if;
  days := private.streak_length(new.user_id, new.day);
  if days in (7, 30, 100, 365) then
    perform private.notify(new.user_id, 'streak_milestone',
      jsonb_build_object('days', days));
  end if;
  return new;
end;
$$;

create function private.log_streak_day() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'utc')::date;
  days int;
begin
  -- The same limit as a completion.
  if new.day < today - 30 then return null; end if;
  days := private.streak_length(new.user_id, new.day);
  if days in (7, 30, 100, 365) then
    insert into public.activities (actor_id, kind, streak_days, occurred_at, day)
    values (new.user_id, 'streak', days,
            case when new.day >= today - 1 then now()
                 else (new.day + time '12:00') at time zone 'utc' end,
            new.day)
    on conflict (actor_id, streak_days, day) do nothing;
  end if;
  return null;
end;
$$;

create trigger log_streak_day
  after insert on public.streak_days
  for each row execute function private.log_streak_day();

revoke execute on function private.local_date(timestamptz, uuid) from public, anon, authenticated;
revoke execute on function private.completion_time(timestamptz) from public, anon, authenticated;
revoke execute on function private.completion_day(timestamptz, date, uuid) from public, anon, authenticated;
revoke execute on function public.tasks_set_completed_at() from public, anon, authenticated;
revoke execute on function private.goals_set_completed_day() from public, anon, authenticated;
revoke execute on function private.tasks_keep_owner_choices() from public, anon, authenticated;
revoke execute on function private.recount_activity_day(uuid, date) from public, anon, authenticated;
revoke execute on function private.activities_recount() from public, anon, authenticated;
revoke execute on function private.task_photos_recount() from public, anon, authenticated;
revoke execute on function private.log_task() from public, anon, authenticated;
revoke execute on function private.log_goal() from public, anon, authenticated;
revoke execute on function private.streak_length(uuid, date) from public, anon, authenticated;
revoke execute on function private.log_streak_day() from public, anon, authenticated;

-- History -------------------------------------------------------------------------------
-- What was completed before fills each person's own year; no friend sees it.
-- `tasks` and `goals` are not updated: that would touch `updated_at` and beat
-- the changes phones still have waiting.

insert into public.activities (actor_id, kind, task_id, occurred_at, day, published)
select t.owner_id, 'task', t.id, c.at, private.local_date(c.at, t.owner_id), false
from public.tasks t
cross join lateral (select coalesce(t.completed_at, t.updated_at) as at) c
where t.status = 'completed';

insert into public.activities (actor_id, kind, goal_id, occurred_at, day, published)
select g.owner_id, 'goal', g.id, g.completed_at,
       private.local_date(g.completed_at, g.owner_id), false
from public.goals g
where g.completed_at is not null;
