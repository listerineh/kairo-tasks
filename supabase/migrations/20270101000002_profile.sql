-- The profile of each person (docs/specs/groups-goals/SPEC-social-profile.md):
--   * its week, also across two years, its photos and its reactions;
--   * nothing that activity_items would not show in the Muro.

-- Reading ---------------------------------------------------------------------------------

-- As in 20261231000007, plus `p_with_photo`. Its callers that pass fewer
-- values keep working as they did.
drop function private.activity_items(uuid, uuid[], timestamptz, uuid, int, boolean);
create function private.activity_items(
  p_viewer uuid,
  p_actors uuid[],
  p_before timestamptz,
  p_before_id uuid,
  p_limit int,
  -- Mine too, only as a friend of mine receives it (the Muro).
  p_as_friends boolean default false,
  -- Only what has a photo of theirs that the viewer can see.
  p_with_photo boolean default false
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
    -- Photos are also counted here, so they may be many more.
    select least(greatest(coalesce(p_limit, 30), 1),
                 case when p_with_photo then 1000 else 50 end) as size,
           coalesce(p_before, 'infinity'::timestamptz) as before,
           coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid) as before_id
  ),
  people as (
    select p.id, w.mine, w.mine or p.activity_visibility = 'details' as details
    from public.profiles p
    -- My own record, with everything in it.
    cross join lateral (select p.id = p_viewer and not p_as_friends as mine) w
    where p.id = any (p_actors)
      and (w.mine
           or (p.activity_visibility <> 'none'
               and (p.id = p_viewer or private.are_friends(p_viewer, p.id))))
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
        -- A case keeps the order: the rules only for what has a photo, or
        -- counting them would check every achievement.
        and case
          when not p_with_photo or exists (
            select 1 from public.task_photos ph
            where ph.task_id = a.task_id and ph.owner_id = a.actor_id)
          then not private.activity_hidden(
                 a.id, coalesce(a.task_id, a.goal_id, a.id), a.actor_id, p_viewer)
               and (not p_with_photo or not private.photo_hidden(a.task_id, p_viewer))
          else false
        end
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
    where not p_with_photo
      and not w.details and d.published_tasks + d.published_goals > 0
    union all
    -- Tasks of other people that the viewer cannot see.
    select w.id, a.day, 'shared', count(*)::int, 0,
           date_trunc('hour', max(a.occurred_at))
    from people w
    join public.activities a on a.actor_id = w.id
    where not p_with_photo
      and w.details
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

revoke execute on function
  private.activity_items(uuid, uuid[], timestamptz, uuid, int, boolean, boolean)
  from public, anon, authenticated;

-- One person's: a page of `items` and, on the first page, their `totals`.
-- Null for whoever is not a friend, without saying why. Each row has the
-- viewer's reaction and everyone else's, as in get_feed; mine also say
-- whether my friends get anything of them (`shared`).
create or replace function private.get_profile_activity(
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
  monday date;
  result jsonb;
  totals jsonb;
begin
  if viewer is null or p_user is null
     or not (mine or private.are_friends(viewer, p_user)) then
    return null;
  end if;

  select jsonb_build_object('items', coalesce(
    jsonb_agg(
      to_jsonb(i) || jsonb_build_object(
        'my_reaction', case when i.kind = 'day' then (
          select r.kind from public.activity_reactions r
          where r.user_id = viewer and r.activity_id is null
            and r.actor_id = i.actor_id and r.day = i.day
        ) else (
          select r.kind from public.activity_reactions r
          where r.user_id = viewer and r.activity_id = i.id
        ) end,
        'reactions', private.card_reactions(
          viewer, case when i.kind <> 'day' then i.id end, i.actor_id, i.day)
      ) || case when mine then jsonb_build_object(
        'shared', i.kind = 'day' or exists (
          select 1 from public.activities a
          where a.id = i.id and a.published
            and not exists (
              select 1 from private.removed_content c
              where c.kind = 'activity'
                and c.content_id = coalesce(a.task_id, a.goal_id, a.id)))
      ) else '{}'::jsonb end
      order by i.occurred_at desc, i.id desc), '[]'::jsonb))
  into result
  from private.activity_items(viewer, array[p_user], p_before, p_before_id, p_limit) i;
  if p_before is not null then return result; end if;

  today := private.local_date(now(), p_user);
  monday := date_trunc('week', today)::date;

  -- Friends get the published numbers; mine are complete.
  with counted as (
    select d.day,
           case when mine then d.tasks else d.published_tasks end as tasks,
           case when mine then d.goals else d.published_goals end as goals
    from public.activity_days d
    where d.user_id = p_user
      and d.day >= least(date_trunc('year', today)::date, monday)
  )
  select jsonb_build_object(
      'week', jsonb_build_object(
        'tasks', coalesce(sum(c.tasks) filter (where c.day >= monday), 0),
        'goals', coalesce(sum(c.goals) filter (where c.day >= monday), 0)),
      'year', jsonb_build_object(
        'tasks', coalesce(sum(c.tasks) filter (where c.day >= date_trunc('year', today)::date), 0),
        'goals', coalesce(sum(c.goals) filter (where c.day >= date_trunc('year', today)::date), 0)))
  into totals
  from counted c;

  -- "Nada" keeps the totals and says nothing about which days.
  if mine or (select p.activity_visibility from public.profiles p where p.id = p_user) <> 'none' then
    totals := totals || jsonb_build_object(
      'today', today,
      'week_days', (
        select jsonb_agg(jsonb_build_object(
          'day', monday + n,
          'tasks', coalesce(case when mine then d.tasks else d.published_tasks end, 0),
          'goals', coalesce(case when mine then d.goals else d.published_goals end, 0))
          order by n)
        from generate_series(0, 6) n
        left join public.activity_days d on d.user_id = p_user and d.day = monday + n))
    || (
      -- How many, and the last three.
      select jsonb_build_object('photos', count(*), 'last_photos', coalesce(
        jsonb_agg(to_jsonb(p) - 'n' order by p.n) filter (where p.n <= 3), '[]'::jsonb))
      from (
        select row_number() over (order by i.occurred_at desc, i.id desc) as n, i.*
        from private.activity_items(
          viewer, array[p_user], null, null, 1000, false, true) i) p);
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

-- Their photos, newest first: the rows of their activity that have one.
-- Null for whoever is not a friend.
create function private.get_profile_photos(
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
begin
  if viewer is null or p_user is null
     or not (viewer = p_user or private.are_friends(viewer, p_user)) then
    return null;
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(i) order by i.occurred_at desc, i.id desc), '[]'::jsonb)
    from private.activity_items(
      viewer, array[p_user], p_before, p_before_id,
      least(coalesce(p_limit, 30), 60), false, true) i);
end;
$$;

revoke execute on function private.get_profile_photos(uuid, timestamptz, uuid, int)
  from public, anon;
grant execute on function private.get_profile_photos(uuid, timestamptz, uuid, int)
  to authenticated;

-- What the API exposes: a plain wrapper without rights of its own.
create function public.get_profile_photos(
  p_user uuid,
  p_before timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 30
) returns jsonb
language sql
stable
set search_path = ''
as $$ select private.get_profile_photos(p_user, p_before, p_before_id, p_limit); $$;

revoke execute on function public.get_profile_photos(uuid, timestamptz, uuid, int)
  from public, anon;
grant execute on function public.get_profile_photos(uuid, timestamptz, uuid, int)
  to authenticated;
