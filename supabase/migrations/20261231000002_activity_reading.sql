-- The only way to read other people's activity
-- (docs/specs/groups-goals/SPEC-activity-log.md, sections 4 to 6).
--
-- Every rule about who sees what lives in private.activity_items; what a
-- viewer may not see is never in the result.
--
-- Nothing here is granted to the app yet. The social-safety module grants
-- the two public functions and adds can_see_activity_photo to the storage
-- policy together with blocking, so no friend's activity can be read before
-- that friend can be blocked.

-- A page of what `p_viewer` may see of `p_actors`, newest first, after the
-- cursor (the occurred_at and id of the last row they have).
create function private.activity_items(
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
  order by i.occurred_at desc, i.id desc;
$$;

-- Mine and my friends'.
create function public.get_feed(
  p_before timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 30
) returns table (
  id uuid,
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
  select i.*
  from private.activity_items(
    (select auth.uid()),
    array(
      select (select auth.uid())
      union
      select case when f.requester_id = (select auth.uid())
        then f.addressee_id else f.requester_id end
      from public.friendships f
      where f.status = 'accepted'
        and (select auth.uid()) in (f.requester_id, f.addressee_id)
    ),
    p_before, p_before_id, p_limit) i;
$$;

-- One person's: a page of `items` and, on the first page, their `totals`.
-- Null for whoever is not a friend.
create function public.get_profile_activity(
  p_user uuid,
  p_before timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 30
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  viewer uuid := (select auth.uid());
  mine boolean := viewer = p_user;
  today date;
  result jsonb;
  totals jsonb;
  days jsonb;
begin
  if viewer is null or p_user is null
     or not (mine or private.are_friends(viewer, p_user)) then
    return null;
  end if;

  select jsonb_build_object('items', coalesce(
    jsonb_agg(to_jsonb(i) order by i.occurred_at desc, i.id desc), '[]'::jsonb))
  into result
  from private.activity_items(viewer, array[p_user], p_before, p_before_id, p_limit) i;
  if p_before is not null then return result; end if;

  today := private.local_date(now(), p_user);

  -- Friends get the published numbers; mine are complete.
  with counted as (
    select d.day,
           case when mine then d.tasks else d.published_tasks end as tasks,
           case when mine then d.goals else d.published_goals end as goals
    from public.activity_days d
    where d.user_id = p_user
      and d.day >= least(date_trunc('year', today)::date, date_trunc('week', today)::date)
  )
  select jsonb_build_object(
      'week', jsonb_build_object(
        'tasks', coalesce(sum(c.tasks) filter (where c.day >= date_trunc('week', today)::date), 0),
        'goals', coalesce(sum(c.goals) filter (where c.day >= date_trunc('week', today)::date), 0)),
      'year', jsonb_build_object(
        'tasks', coalesce(sum(c.tasks) filter (where c.day >= date_trunc('year', today)::date), 0),
        'goals', coalesce(sum(c.goals) filter (where c.day >= date_trunc('year', today)::date), 0))),
    coalesce(jsonb_agg(
      jsonb_build_object('day', c.day, 'tasks', c.tasks, 'goals', c.goals)
      order by c.day)
      filter (where c.day >= date_trunc('year', today)::date and c.tasks + c.goals > 0),
      '[]'::jsonb)
  into totals, days
  from counted c;

  -- "Nada" keeps the totals and says nothing about which days.
  if mine or (select p.activity_visibility from public.profiles p where p.id = p_user) <> 'none' then
    totals := totals || jsonb_build_object('days', days);
  end if;

  return result || jsonb_build_object('totals', totals || jsonb_build_object(
    'streak', jsonb_build_object(
      -- Still alive until today ends without a task.
      'current', greatest(private.streak_length(p_user, today),
                          private.streak_length(p_user, today - 1)),
      'best', (
        select coalesce(max(r.length), 0) from (
          select count(*) as length from (
            select d.day - (row_number() over (order by d.day))::int as run
            from public.streak_days d where d.user_id = p_user
          ) s group by s.run
        ) r))));
end;
$$;

-- Friends may load the photo of an activity they see in detail. A photo of a
-- shared task stays with who can see the task.
create function private.can_see_activity_photo(p_name text)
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
  );
$$;

revoke execute on function private.activity_items(uuid, uuid[], timestamptz, uuid, int) from public, anon, authenticated;
revoke execute on function public.get_feed(timestamptz, uuid, int) from public, anon, authenticated;
revoke execute on function public.get_profile_activity(uuid, timestamptz, uuid, int) from public, anon, authenticated;
revoke execute on function private.can_see_activity_photo(text) from public, anon, authenticated;
