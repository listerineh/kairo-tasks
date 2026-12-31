-- Reporting a person, an activity or a photo, and reviewing it
-- (docs/specs/groups-goals/SPEC-social-safety.md, sections 2 and 3).
--
-- Everything lives in `private`: the app can send a report and nothing else.
-- What is reported disappears for whoever reported it; what the owner of the
-- app removes disappears for everyone except who made it.

-- Who reviews. Rows are added by hand in the dashboard.
create table private.moderators (
  user_id uuid primary key references public.profiles (id) on delete cascade
);

create table private.reports (
  id uuid primary key default gen_random_uuid(),
  -- Kept without a name when the reporter deletes their account.
  reporter_id uuid references public.profiles (id) on delete set null,
  reported_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('activity', 'photo', 'profile')),
  -- The activity, the task of the photo, or the person.
  target_id uuid not null,
  task_id uuid references public.tasks (id) on delete set null,
  photo_path text,
  -- As the reporter saw it: it can be renamed or deleted before the review.
  seen_text text,
  reason text not null check (reason in ('offensive', 'private', 'spam', 'other')),
  note text check (length(note) <= 500),
  status text not null default 'open' check (status in ('open', 'removed', 'dismissed')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  unique (reporter_id, kind, target_id)
);

create index idx_reports_reported on private.reports (reported_id);
create index idx_reports_task on private.reports (task_id);
create index idx_reports_target on private.reports (kind, target_id);

-- What the review took away. `content_id` is the task or the goal, not the
-- activity, so checking the task again does not bring it back.
create table private.removed_content (
  content_id uuid not null,
  kind text not null check (kind in ('activity', 'photo')),
  removed_at timestamptz not null default now(),
  primary key (content_id, kind)
);

alter table private.moderators enable row level security;
alter table private.reports enable row level security;
alter table private.removed_content enable row level security;
revoke all on private.moderators from public, anon, authenticated;
revoke all on private.reports from public, anon, authenticated;
revoke all on private.removed_content from public, anon, authenticated;

-- Hiding -------------------------------------------------------------------------------

-- Whether `p_viewer` must not see this activity, because they reported it or
-- because the review removed it.
create function private.activity_hidden(
  p_activity uuid, p_content uuid, p_actor uuid, p_viewer uuid
) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_actor <> p_viewer and (
    exists (
      select 1 from private.reports r
      where r.reporter_id = p_viewer and r.kind = 'activity' and r.target_id = p_activity)
    or exists (
      select 1 from private.removed_content c
      where c.content_id = p_content and c.kind = 'activity'));
$$;

-- The same for the photo of a task. Whoever owns the task always sees it.
create function private.photo_hidden(p_task uuid, p_viewer uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (
    exists (
      select 1 from private.reports r
      where r.reporter_id = p_viewer and r.kind in ('activity', 'photo')
        and r.task_id = p_task)
    or exists (
      select 1 from private.removed_content c where c.content_id = p_task)
  ) and not exists (
    select 1 from public.tasks t where t.id = p_task and t.owner_id = p_viewer);
$$;

revoke execute on function private.activity_hidden(uuid, uuid, uuid, uuid) from public, anon, authenticated;
revoke execute on function private.photo_hidden(uuid, uuid) from public, anon;
grant execute on function private.photo_hidden(uuid, uuid) to authenticated;

drop policy "Users can see photos of tasks they can see" on public.task_photos;
create policy "Users can see photos of tasks they can see"
  on public.task_photos for select to authenticated
  using (
    private.can_see_task(task_id, (select auth.uid()))
    and not private.photo_hidden(task_id, (select auth.uid()))
  );

create or replace function private.can_see_task_photo_file(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.tasks t
    where t.id::text = (storage.foldername(p_name))[2]
      and private.can_see_task(t.id, auth.uid())
      and not private.photo_hidden(t.id, auth.uid())
  );
$$;

-- As in 20261231000002, plus what the viewer reported and what was removed.
create or replace function private.activity_items(
  p_viewer uuid,
  p_actors uuid[],
  p_before timestamptz,
  p_before_id uuid,
  p_limit int
) returns table (
  id uuid,
  -- task, goal, streak, or day: only how many.
  kind text,
  actor_id uuid,
  actor_username text,
  actor_display_name text,
  actor_avatar_url text,
  actor_color text,
  occurred_at timestamptz,
  day date,
  title text,
  goal_title text,
  task_id uuid,
  goal_id uuid,
  streak_days int,
  tasks int,
  goals int,
  photo_path text,
  thumb_path text,
  photo_width int,
  photo_height int
)
language sql
stable
security definer
set search_path = ''
as $$
  with page as (
    select least(greatest(coalesce(p_limit, 30), 1), 50) as size,
           coalesce(p_before, 'infinity'::timestamptz) as before,
           coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid) as before_id
  ),
  people as (
    select p.id,
           p.id = p_viewer as mine,
           p.id = p_viewer or p.activity_visibility = 'details' as details
    from public.profiles p
    where p.id = any (p_actors)
      and (p.id = p_viewer
           or (p.activity_visibility <> 'none' and private.are_friends(p_viewer, p.id)))
  ),
  single as (
    select a.*
    from people w
    cross join page
    cross join lateral (
      select a.id, a.kind, a.actor_id, a.occurred_at, a.day, a.task_id,
             a.goal_id, a.streak_days
      from public.activities a
      where a.actor_id = w.id
        and a.hidden_at is null
        and (w.mine or a.published)
        and (not a.shared_task or private.can_see_task(a.task_id, p_viewer))
        and not private.activity_hidden(
          a.id, coalesce(a.task_id, a.goal_id, a.id), a.actor_id, p_viewer)
        and (a.occurred_at, a.id) < (page.before, page.before_id)
      order by a.occurred_at desc, a.id desc
      limit page.size
    ) a
    where w.details
  ),
  counted as (
    -- Who shares only how many. The hour, so it does not tell to the minute
    -- when someone was awake.
    select w.id as actor_id, d.day, 'counts' as reason,
           d.published_tasks as tasks, d.published_goals as goals,
           date_trunc('hour', d.last_published_at) as occurred_at
    from people w
    join public.activity_days d on d.user_id = w.id
    where not w.details and d.published_tasks + d.published_goals > 0
    union all
    -- Tasks of other people that the viewer cannot see.
    select w.id, a.day, 'shared', count(*)::int, 0,
           date_trunc('hour', max(a.occurred_at))
    from people w
    join public.activities a on a.actor_id = w.id
    where w.details
      and a.shared_task
      and a.hidden_at is null
      and (w.mine or a.published)
      and not private.can_see_task(a.task_id, p_viewer)
    group by w.id, a.day
  ),
  items as (
    select s.id, s.kind, s.actor_id, s.occurred_at, s.day, s.task_id,
           s.goal_id, s.streak_days, null::int as tasks, null::int as goals
    from single s
    union all
    select c.id, 'day', c.actor_id, c.occurred_at, c.day, null, null, null,
           c.tasks, c.goals
    from (
      -- The same line has the same id on every page.
      select md5(c.actor_id::text || c.day || c.reason)::uuid as id, c.*
      from counted c
    ) c
    cross join page
    where (c.occurred_at, c.id) < (page.before, page.before_id)
    order by occurred_at desc, id desc
    limit (select size from page)
  )
  select i.id, i.kind, i.actor_id, p.username, p.display_name, p.avatar_url,
         p.color, i.occurred_at, i.day,
         t.title,
         g.title,
         -- An id only for who can open it.
         case when private.can_see_task(i.task_id, p_viewer) then i.task_id end,
         case when i.actor_id = p_viewer then i.goal_id end,
         i.streak_days, i.tasks, i.goals,
         ph.path, ph.thumb_path, ph.width, ph.height
  from items i
  join public.profiles p on p.id = i.actor_id
  left join public.tasks t on t.id = i.task_id
  -- The goal of someone else's task is only its owner's.
  left join public.goals g on g.id = coalesce(i.goal_id, t.goal_id)
    and (g.owner_id = i.actor_id or g.owner_id = p_viewer)
  left join public.task_photos ph on ph.task_id = i.task_id
    and not private.photo_hidden(i.task_id, p_viewer)
  order by i.occurred_at desc, i.id desc;
$$;

create or replace function private.can_see_activity_photo(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.activities a
    join public.profiles p on p.id = a.actor_id
    -- Compared as text, so a malformed path is not readable instead of
    -- raising a cast error; the actor's index keeps it short.
    where a.actor_id in (
        select case when f.requester_id = (select auth.uid())
          then f.addressee_id else f.requester_id end
        from public.friendships f
        where f.status = 'accepted'
          and (select auth.uid()) in (f.requester_id, f.addressee_id))
      and a.actor_id::text = (storage.foldername(p_name))[1]
      and a.task_id::text = (storage.foldername(p_name))[2]
      and not a.shared_task
      and a.published
      and a.hidden_at is null
      and p.activity_visibility = 'details'
      and private.are_friends(a.actor_id, (select auth.uid()))
      and not private.activity_hidden(a.id, a.task_id, a.actor_id, (select auth.uid()))
      and not private.photo_hidden(a.task_id, (select auth.uid()))
  );
$$;

-- Reporting ----------------------------------------------------------------------------

-- `p_target` is an activity, the task of a photo, or a person. It must be
-- something the caller can see right now. With `p_block`, the person who made
-- it is blocked in the same step.
create function private.report_my_content(
  p_kind text, p_target uuid, p_reason text, p_note text, p_block boolean
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  person uuid;
  task uuid;
  photo text;
  seen text;
  before private.reports;
  moderator uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;

  select * into before from private.reports r
  where r.reporter_id = me and r.kind = p_kind and r.target_id = p_target;
  if found then
    -- Said again: the newest words count.
    update private.reports r set
      reason = p_reason, note = nullif(left(trim(p_note), 500), '')
    where r.id = before.id and r.status = 'open';
    if p_block then perform private.block(me, before.reported_id); end if;
    return;
  end if;

  if p_kind = 'profile' then
    select p.id, concat_ws(' · ', p.display_name, '@' || p.username)
    into person, seen
    from public.profiles p
    where p.id = p_target and p.id <> me and not private.is_blocked(me, p.id);
  elsif p_kind = 'photo' then
    -- Through the task, or through a friend's activity.
    select t.owner_id, t.id, ph.path, t.title
    into person, task, photo, seen
    from public.tasks t
    join public.task_photos ph on ph.task_id = t.id
    where t.id = p_target and t.owner_id <> me
      and not private.photo_hidden(t.id, me)
      and (private.can_see_task(t.id, me)
           or exists (
             select 1 from public.activities a
             cross join lateral private.activity_items(
               me, array[a.actor_id], a.occurred_at, null, 50) i
             where a.task_id = t.id and i.id = a.id and i.photo_path is not null));
  elsif p_kind = 'activity' then
    select i.actor_id, a.task_id, i.photo_path,
           coalesce(i.title, i.goal_title, i.kind || ' ' || i.streak_days)
    into person, task, photo, seen
    from public.activities a
    cross join lateral private.activity_items(
      me, array[a.actor_id], a.occurred_at, null, 50) i
    where a.id = p_target and i.id = a.id and a.actor_id <> me;
  end if;
  if person is null then
    raise exception 'nothing to report' using errcode = '42501';
  end if;

  -- One at a time per person, so the limit counts them all.
  perform pg_advisory_xact_lock(hashtextextended('report:' || me, 0));
  if (select count(*) from private.reports r
      where r.reporter_id = me and r.created_at > now() - interval '1 day') >= 20 then
    raise exception 'too many reports today' using errcode = 'KR001';
  end if;

  insert into private.reports
    (reporter_id, reported_id, kind, target_id, task_id, photo_path, seen_text, reason, note)
  values (me, person, p_kind, p_target, task, photo, seen, p_reason,
          nullif(left(trim(p_note), 500), ''))
  on conflict (reporter_id, kind, target_id) do nothing;

  -- Says only that there is one: no name, no title.
  for moderator in select m.user_id from private.moderators m loop
    perform private.notify(moderator, 'system', jsonb_build_object('about', 'report'));
  end loop;

  if p_block then perform private.block(me, person); end if;
end;
$$;

revoke execute on function private.report_my_content(text, uuid, text, text, boolean) from public, anon;
grant execute on function private.report_my_content(text, uuid, text, text, boolean) to authenticated;

create function public.report_content(
  p_kind text, p_target uuid, p_reason text,
  p_note text default null, p_block boolean default false
) returns void
language sql
set search_path = ''
as $$ select private.report_my_content(p_kind, p_target, p_reason, p_note, p_block); $$;

revoke execute on function public.report_content(text, uuid, text, text, boolean) from public, anon;
grant execute on function public.report_content(text, uuid, text, text, boolean) to authenticated;

-- Reviewing, from the dashboard ----------------------------------------------------------

create view private.open_reports with (security_invoker = true) as
select r.id, r.created_at, r.kind, r.reason, r.note, r.seen_text,
       r.photo_path,
       r.photo_path is not null and exists (
         select 1 from public.task_photos ph where ph.path = r.photo_path) as photo_still_there,
       d.username as reported, r.reported_id,
       w.username as reporter,
       (select count(*) from private.reports o where o.reported_id = r.reported_id) as reports_about_them
from private.reports r
join public.profiles d on d.id = r.reported_id
left join public.profiles w on w.id = r.reporter_id
where r.status = 'open'
order by r.created_at;

revoke all on private.open_reports from public, anon, authenticated;

-- 'removed' takes the content away from everyone but its owner and closes
-- every open report about it. For a profile it only records that action was
-- taken by hand. 'dismissed' closes one report.
create function private.resolve_report(p_id uuid, p_outcome text) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  report private.reports;
  content uuid;
begin
  if p_outcome is null or p_outcome not in ('removed', 'dismissed') then
    raise exception 'the outcome is removed or dismissed';
  end if;
  select * into report from private.reports r where r.id = p_id;
  if not found then raise exception 'no such report'; end if;

  if p_outcome = 'dismissed' then
    update private.reports r set status = 'dismissed', resolved_at = now() where r.id = p_id;
    return;
  end if;

  if report.kind = 'photo' then
    content := report.target_id;
  elsif report.kind = 'activity' then
    select coalesce(a.task_id, a.goal_id, a.id) into content
    from public.activities a where a.id = report.target_id;
    content := coalesce(content, report.task_id);
  end if;
  if content is not null then
    insert into private.removed_content (content_id, kind)
    values (content, report.kind) on conflict do nothing;
  end if;
  update private.reports r set status = 'removed', resolved_at = now()
  where r.status = 'open' and r.kind = report.kind and r.target_id = report.target_id;
end;
$$;

revoke execute on function private.resolve_report(uuid, text) from public, anon, authenticated;

-- Closed reports go after 90 days, and so do removals of what no longer exists.
create function private.run_reports_retention() returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  removed int;
begin
  delete from private.reports r
  where r.status <> 'open' and r.resolved_at < now() - interval '90 days';
  get diagnostics removed = row_count;
  delete from private.removed_content c
  where not exists (select 1 from public.tasks t where t.id = c.content_id)
    and not exists (select 1 from public.goals g where g.id = c.content_id)
    and not exists (select 1 from public.activities a where a.id = c.content_id);
  perform private.log_server('info', 'job.reports_retention',
    jsonb_build_object('removed', removed));
exception when others then
  perform private.log_server('error', 'job.reports_retention',
    jsonb_build_object('error', sqlerrm));
end;
$$;

revoke execute on function private.run_reports_retention() from public, anon, authenticated;

select cron.schedule(
  'kairo-reports-retention',
  '25 3 * * *',
  $$select private.run_reports_retention()$$
);
