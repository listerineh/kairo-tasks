-- Reactions (docs/specs/groups-goals/SPEC-reactions.md): one per person and
-- card of the Muro, closed to the app except through three functions.

-- The reactions ---------------------------------------------------------------------------

create table public.activity_reactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  -- The card: an activity, or (without one) what this person did that day.
  activity_id uuid references public.activities (id) on delete cascade,
  actor_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  kind text not null check (kind in ('paw', 'cheer', 'power', 'love', 'rest')),
  -- When this person first reacted; choosing another one keeps it.
  created_at timestamptz not null default now(),
  check (user_id <> actor_id)
);

create unique index activity_reactions_one_per_activity
  on public.activity_reactions (activity_id, user_id) where activity_id is not null;
create unique index activity_reactions_one_per_day
  on public.activity_reactions (actor_id, day, user_id) where activity_id is null;
create index activity_reactions_user on public.activity_reactions (user_id);
create index activity_reactions_author on public.activity_reactions (actor_id, day);

-- No policy: who reacted says who is whose friend.
alter table public.activity_reactions enable row level security;
revoke all on public.activity_reactions from public, anon, authenticated;

-- Whether the Muro would show `p_viewer` this card right now. It asks the
-- same function that draws it, so there is no second set of rules.
create function private.sees_card(
  p_viewer uuid, p_activity uuid, p_actor uuid, p_day date
) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case when p_activity is not null then exists (
    select 1 from public.activities a
    cross join lateral private.activity_items(
      p_viewer, array[a.actor_id], a.occurred_at, null, 50, true) i
    where a.id = p_activity and i.id = a.id
  ) else exists (
    -- Where the day's line can be: its last achievement, to the hour.
    select 1 from (
      select date_trunc('hour', d.last_published_at) as at
      from public.activity_days d
      where d.user_id = p_actor and d.day = p_day
      union
      select date_trunc('hour', max(a.occurred_at))
      from public.activities a
      where a.actor_id = p_actor and a.day = p_day
        and a.shared_task and a.hidden_at is null and a.published
        and not private.can_see_task(a.task_id, p_viewer)
    ) line
    cross join lateral private.activity_items(
      p_viewer, array[p_actor], line.at, null, 50, true) i
    where line.at is not null and i.kind = 'day' and i.day = p_day
  ) end;
$$;

-- The reactions of a card that count for `p_viewer`: from people who are
-- still friends of its author, without anyone blocked. `known` is whether the
-- viewer may learn who it was.
create function private.card_people(
  p_viewer uuid, p_activity uuid, p_actor uuid, p_day date
) returns table (user_id uuid, kind text, created_at timestamptz, known boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select r.user_id, r.kind, r.created_at,
         r.user_id = p_viewer or p_actor = p_viewer
           or private.are_friends(p_viewer, r.user_id)
  from public.activity_reactions r
  where r.activity_id = p_activity
    and private.are_friends(r.user_id, p_actor)
    and not private.is_blocked(p_viewer, r.user_id)
  union all
  select r.user_id, r.kind, r.created_at,
         r.user_id = p_viewer or p_actor = p_viewer
           or private.are_friends(p_viewer, r.user_id)
  from public.activity_reactions r
  where p_activity is null
    and r.activity_id is null and r.actor_id = p_actor and r.day = p_day
    and private.are_friends(r.user_id, p_actor)
    and not private.is_blocked(p_viewer, r.user_id);
$$;

-- What a card says about them, without the viewer's own: how many, the three
-- most used, and the name of the last one the viewer knows.
create function private.card_reactions(
  p_viewer uuid, p_activity uuid, p_actor uuid, p_day date
) returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with others as materialized (
    select * from private.card_people(p_viewer, p_activity, p_actor, p_day) c
    where c.user_id <> p_viewer
  )
  select case when count(*) > 0 then jsonb_build_object(
    'others', count(*),
    'kinds', (
      select jsonb_agg(k.kind order by k.n desc, k.kind)
      from (select o.kind, count(*) as n from others o
            group by o.kind order by n desc, o.kind limit 3) k),
    'name', (
      select coalesce(nullif(trim(p.display_name), ''), p.username)
      from others o join public.profiles p on p.id = o.user_id
      where o.known order by o.created_at desc, o.user_id limit 1)
  ) end
  from others;
$$;

revoke execute on function private.sees_card(uuid, uuid, uuid, date)
  from public, anon, authenticated;
revoke execute on function private.card_people(uuid, uuid, uuid, date)
  from public, anon, authenticated;
revoke execute on function private.card_reactions(uuid, uuid, uuid, date)
  from public, anon, authenticated;

-- Reacting ----------------------------------------------------------------------------------

-- KR002: the card is not there for me (any more), or it is mine.
create function private.set_my_reaction(
  p_kind text, p_activity uuid, p_actor uuid, p_day date
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  author uuid := p_actor;
  on_day date := p_day;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if p_activity is not null then
    select a.actor_id, a.day into author, on_day
    from public.activities a where a.id = p_activity;
  end if;
  if author is null or on_day is null or author = me
     or not private.sees_card(me, p_activity, author, on_day) then
    raise exception 'no such card' using errcode = 'KR002';
  end if;

  if p_activity is not null then
    insert into public.activity_reactions (user_id, activity_id, actor_id, day, kind)
    values (me, p_activity, author, on_day, p_kind)
    on conflict (activity_id, user_id) where activity_id is not null
      do update set kind = excluded.kind;
  else
    insert into public.activity_reactions (user_id, actor_id, day, kind)
    values (me, author, on_day, p_kind)
    on conflict (actor_id, day, user_id) where activity_id is null
      do update set kind = excluded.kind;
  end if;
end;
$$;

-- Always allowed: it is mine, even if I no longer see the card.
create function private.remove_my_reaction(
  p_activity uuid, p_actor uuid, p_day date
) returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.activity_reactions r
  where r.user_id = (select auth.uid())
    and case when p_activity is null
      then r.activity_id is null and r.actor_id = p_actor and r.day = p_day
      else r.activity_id = p_activity end;
$$;

-- Who reacted: the people I may know about, and how many more.
create function private.get_card_reactions(
  p_activity uuid, p_actor uuid, p_day date
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  author uuid := p_actor;
  on_day date := p_day;
begin
  if p_activity is not null then
    select a.actor_id, a.day into author, on_day
    from public.activities a where a.id = p_activity;
  end if;
  if me is null or author is null or on_day is null
     or not private.sees_card(me, p_activity, author, on_day) then
    raise exception 'no such card' using errcode = 'KR002';
  end if;
  return (
    select jsonb_build_object(
      'more', count(*) filter (where not c.known),
      'people', coalesce(jsonb_agg(jsonb_build_object(
        'id', p.id, 'username', p.username, 'display_name', p.display_name,
        'avatar_url', p.avatar_url, 'color', p.color, 'kind', c.kind
      ) order by c.created_at desc, p.id) filter (where c.known), '[]'::jsonb))
    from private.card_people(me, p_activity, author, on_day) c
    join public.profiles p on p.id = c.user_id);
end;
$$;

revoke execute on function private.set_my_reaction(text, uuid, uuid, date) from public, anon;
revoke execute on function private.remove_my_reaction(uuid, uuid, date) from public, anon;
revoke execute on function private.get_card_reactions(uuid, uuid, date) from public, anon;
grant execute on function private.set_my_reaction(text, uuid, uuid, date) to authenticated;
grant execute on function private.remove_my_reaction(uuid, uuid, date) to authenticated;
grant execute on function private.get_card_reactions(uuid, uuid, date) to authenticated;

-- What the API exposes: plain wrappers without rights of their own.
create function public.set_reaction(
  p_kind text, p_activity uuid default null,
  p_actor uuid default null, p_day date default null
) returns void
language sql
set search_path = ''
as $$ select private.set_my_reaction(p_kind, p_activity, p_actor, p_day); $$;

create function public.remove_reaction(
  p_activity uuid default null, p_actor uuid default null, p_day date default null
) returns void
language sql
set search_path = ''
as $$ select private.remove_my_reaction(p_activity, p_actor, p_day); $$;

create function public.get_reactions(
  p_activity uuid default null, p_actor uuid default null, p_day date default null
) returns jsonb
language sql
stable
set search_path = ''
as $$ select private.get_card_reactions(p_activity, p_actor, p_day); $$;

revoke execute on function public.set_reaction(text, uuid, uuid, date) from public, anon;
revoke execute on function public.remove_reaction(uuid, uuid, date) from public, anon;
revoke execute on function public.get_reactions(uuid, uuid, date) from public, anon;
grant execute on function public.set_reaction(text, uuid, uuid, date) to authenticated;
grant execute on function public.remove_reaction(uuid, uuid, date) to authenticated;
grant execute on function public.get_reactions(uuid, uuid, date) to authenticated;

-- The same task finished on another day is a new achievement.
create function private.forget_old_reactions() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.activity_reactions r where r.activity_id = new.id;
  return null;
end;
$$;
revoke execute on function private.forget_old_reactions() from public, anon, authenticated;

create trigger activities_forget_old_reactions
  after update of day on public.activities
  for each row when (old.day <> new.day)
  execute function private.forget_old_reactions();

-- The Muro ----------------------------------------------------------------------------------

-- As in 20261231000007, plus the last two columns: my reaction, if any, and
-- everyone else's (private.card_reactions). Apps that do not know them leave
-- them alone.
drop function public.get_feed(timestamptz, uuid, int);
drop function private.get_feed(timestamptz, uuid, int);

create function private.get_feed(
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
  photo_height int,
  my_reaction text,
  reactions jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
  select i.*,
    case when i.kind = 'day' then (
      select r.kind from public.activity_reactions r
      where r.user_id = (select auth.uid()) and r.activity_id is null
        and r.actor_id = i.actor_id and r.day = i.day
    ) else (
      select r.kind from public.activity_reactions r
      where r.user_id = (select auth.uid()) and r.activity_id = i.id
    ) end,
    private.card_reactions(
      (select auth.uid()), case when i.kind <> 'day' then i.id end,
      i.actor_id, i.day)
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
    p_before, p_before_id, p_limit, true) i
  order by i.occurred_at desc, i.id desc;
$$;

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
  photo_height int,
  my_reaction text,
  reactions jsonb
)
language sql
stable
set search_path = ''
as $$ select * from private.get_feed(p_before, p_before_id, p_limit); $$;

revoke execute on function private.get_feed(timestamptz, uuid, int) from public, anon;
revoke execute on function public.get_feed(timestamptz, uuid, int) from public, anon;
grant execute on function private.get_feed(timestamptz, uuid, int) to authenticated;
grant execute on function public.get_feed(timestamptz, uuid, int) to authenticated;

-- Blocking ----------------------------------------------------------------------------------

-- As in 20261231000004, plus the reactions between both.
create or replace function private.block(p_blocker uuid, p_blocked uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_blocker is null or p_blocked is null or p_blocker = p_blocked
     or not exists (select 1 from public.profiles p where p.id = p_blocked) then
    return;
  end if;
  -- First, so that what follows notifies nobody.
  insert into public.blocks (blocker_id, blocked_id)
  values (p_blocker, p_blocked)
  on conflict do nothing;

  delete from public.friendships f
  where (f.requester_id = p_blocker and f.addressee_id = p_blocked)
     or (f.requester_id = p_blocked and f.addressee_id = p_blocker);
  delete from public.shared_tasks s
  where (s.shared_by_id = p_blocker and s.shared_with_id = p_blocked)
     or (s.shared_by_id = p_blocked and s.shared_with_id = p_blocker);
  delete from public.nudges n
  where (n.sender_id = p_blocker and n.recipient_id = p_blocked)
     or (n.sender_id = p_blocked and n.recipient_id = p_blocker);
  -- Before the notifications: one about several people names someone else.
  delete from public.activity_reactions r
  where (r.user_id = p_blocker and r.actor_id = p_blocked)
     or (r.user_id = p_blocked and r.actor_id = p_blocker);
  delete from public.notifications n
  where (n.user_id = p_blocker and n.actor_id = p_blocked)
     or (n.user_id = p_blocked and n.actor_id = p_blocker);
end;
$$;

-- Telling the author ------------------------------------------------------------------------

insert into private.notification_types (type, category, push) values
  ('reaction', 'social', true);

-- The last push about reactions that each person got or is going to get.
create table private.reaction_pushes (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  notification_id uuid not null,
  due_at timestamptz not null
);
alter table private.reaction_pushes enable row level security;
revoke all on private.reaction_pushes from public, anon, authenticated;

-- Keeps the one unread line about a card equal to its reactions: who was the
-- last, and how many since the line appeared. Without any, it goes away, and
-- with it the push still waiting.
create function private.reactions_tell_author() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  card public.activity_reactions := case when tg_op = 'DELETE' then old else new end;
  author uuid := card.actor_id;
  about text := 'reaction:' || coalesce(card.activity_id::text, card.day::text);
  line public.notifications;
  last_one uuid;
  people int;
  wait int;
begin
  -- One at a time per author, so two friends at once make one line.
  perform pg_advisory_xact_lock(hashtextextended('reaction:' || author, 0));
  select * into line from public.notifications n
  where n.user_id = author and n.group_key = about and n.read_at is null
  order by n.created_at desc limit 1;

  if line.id is null then
    if tg_op = 'DELETE' or private.notification_level(author, 'social') = 'none' then
      return null;
    end if;
    insert into public.notifications (user_id, type, actor_id, task_id, data, group_key)
    select author, 'reaction', card.user_id, t.id,
           jsonb_strip_nulls(jsonb_build_object(
             'about', coalesce(a.kind, 'day'),
             'task_title', coalesce(t.title, g.title),
             'days', a.streak_days,
             'since', card.created_at,
             'count', 1)),
           about
    from (select 1) one
    left join public.activities a on a.id = card.activity_id
    left join public.tasks t on t.id = a.task_id
    left join public.goals g on g.id = a.goal_id
    returning * into line;
  else
    select count(*), (array_agg(r.user_id order by r.created_at desc, r.user_id))[1]
    into people, last_one
    from public.activity_reactions r
    where r.actor_id = author and r.day = card.day
      and r.activity_id is not distinct from card.activity_id
      and r.created_at >= (line.data ->> 'since')::timestamptz;
    if people = 0 then
      delete from public.notifications n where n.id = line.id;
      -- It was never sent, so it does not use up the hour.
      delete from private.reaction_pushes s
      where s.notification_id = line.id and s.due_at > now();
      return null;
    end if;
    update public.notifications n
    set actor_id = last_one,
        data = n.data || jsonb_build_object('count', people),
        created_at = case when tg_op = 'INSERT' then now() else n.created_at end
    where n.id = line.id;
  end if;

  if tg_op <> 'INSERT'
     or private.notification_level(author, 'social') <> 'all'
     or not exists (select 1 from private.push_devices d where d.user_id = author) then
    return null;
  end if;
  -- Two minutes, for others to join or for this one to be taken back, and
  -- then whatever is left of the quiet hours.
  wait := 120 + private.quiet_delay(author, now() + interval '2 minutes');
  insert into private.reaction_pushes as sent (user_id, notification_id, due_at)
  values (author, line.id, now() + make_interval(secs => wait))
  on conflict (user_id) do update
    set notification_id = excluded.notification_id, due_at = excluded.due_at
    where sent.due_at <= now() - interval '1 hour';
  if found then
    perform pgmq.send('push', jsonb_build_object('notification_id', line.id), wait);
  end if;
  return null;
exception when others then
  -- The reaction matters more than telling about it.
  raise warning 'reaction notice failed: %', sqlerrm;
  return null;
end;
$$;
revoke execute on function private.reactions_tell_author() from public, anon, authenticated;

create trigger activity_reactions_tell_author
  after insert or delete on public.activity_reactions
  for each row execute function private.reactions_tell_author();
