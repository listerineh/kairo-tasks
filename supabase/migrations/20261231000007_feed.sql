-- The Muro (docs/specs/groups-goals/SPEC-feed.md):
--   * in the feed I see myself as my friends see me;
--   * an empty message tells each friend that there is something new.

-- Reading ---------------------------------------------------------------------------------

-- As in 20261231000005, plus `p_as_friends`. Its callers that pass five
-- values (a profile, a report) keep working as they did.
drop function private.activity_items(uuid, uuid[], timestamptz, uuid, int);
create function private.activity_items(
  p_viewer uuid,
  p_actors uuid[],
  p_before timestamptz,
  p_before_id uuid,
  p_limit int,
  -- Mine too, only as a friend of mine receives it (the Muro).
  p_as_friends boolean default false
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

revoke execute on function
  private.activity_items(uuid, uuid[], timestamptz, uuid, int, boolean)
  from public, anon, authenticated;

create or replace function private.get_feed(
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
    p_before, p_before_id, p_limit, true) i;
$$;

-- "Hay novedades" -------------------------------------------------------------------------

-- When each friend was last told about each person, so a phone that syncs
-- twenty tasks sends one message.
create table private.feed_pings (
  actor_id uuid not null references public.profiles (id) on delete cascade,
  friend_id uuid not null references public.profiles (id) on delete cascade,
  sent_at timestamptz not null default now(),
  primary key (actor_id, friend_id)
);
create index feed_pings_friend on private.feed_pings (friend_id);
alter table private.feed_pings enable row level security;
revoke all on private.feed_pings from public, anon, authenticated;

-- Tells the friends who will see this card in full, on their own private
-- channel `feed:<their id>`. The message is empty: no name, title or id.
-- Whoever shares only how many tells nobody, since the minute would say what
-- rounding their line to the hour hides.
create function private.tell_friends() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  friend uuid;
begin
  if tg_op = 'UPDATE' then
    -- Only what others could not see until now. Checking the same task again
    -- on the same day is not news.
    if old.published and old.occurred_at = new.occurred_at then return null; end if;
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = new.actor_id and p.activity_visibility = 'details'
  ) then
    return null;
  end if;

  for friend in
    insert into private.feed_pings as sent (actor_id, friend_id)
    select new.actor_id, f.id
    from (
      select case when f.requester_id = new.actor_id
        then f.addressee_id else f.requester_id end as id
      from public.friendships f
      where f.status = 'accepted'
        and new.actor_id in (f.requester_id, f.addressee_id)
    ) f
    where private.are_friends(new.actor_id, f.id)
      and (not new.shared_task or private.can_see_task(new.task_id, f.id))
    order by f.id
    on conflict (actor_id, friend_id) do update set sent_at = excluded.sent_at
      where sent.sent_at <= excluded.sent_at - interval '1 minute'
    returning sent.friend_id
  loop
    perform realtime.send('{}'::jsonb, 'new', 'feed:' || friend, true);
  end loop;
  return null;
exception when others then
  -- The achievement matters more than telling about it.
  raise warning 'feed ping failed: %', sqlerrm;
  return null;
end;
$$;

revoke execute on function private.tell_friends() from public, anon, authenticated;

create trigger activities_tell_friends
  after insert or update on public.activities
  for each row when (new.published and new.hidden_at is null)
  execute function private.tell_friends();

-- Only I listen to my channel. No policy lets anyone write on it.
create policy "feed: only its person listens"
  on realtime.messages
  for select
  to authenticated
  using (
    realtime.messages.extension = 'broadcast'
    and realtime.topic() = 'feed:' || (select auth.uid())
  );

-- A pair says who is whose friend: kept only as long as the limit needs it.
select cron.schedule(
  'kairo-feed-pings-retention',
  '35 3 * * *',
  $$delete from private.feed_pings where sent_at < now() - interval '1 hour'$$
);
