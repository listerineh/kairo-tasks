-- Every trigger that notifies goes through `private.notify`, with a type and
-- ids instead of finished text (SPEC-notifications, section 3). The person
-- who did something is never told about it.

drop function public.fcm_friendship_inserted() cascade;
drop function public.fcm_friendship_updated() cascade;
drop function public.fcm_shared_task_inserted() cascade;
drop function public.fcm_shared_task_deleted() cascade;
drop function public.fcm_task_completed() cascade;
drop function public.fcm_nudge_inserted() cascade;
drop function public.fcm_send(uuid, text, text, jsonb);

-- Friendships ---------------------------------------------------------------------

create function private.notify_friendship() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.status = 'pending' then
      perform private.notify(new.addressee_id, 'friend_request',
        jsonb_build_object('actor_id', new.requester_id));
    end if;
    return new;
  end if;

  -- Answered or withdrawn: the request is not waiting any more.
  update public.notifications n set read_at = now()
  where n.user_id = old.addressee_id
    and n.type = 'friend_request'
    and n.actor_id = old.requester_id
    and n.read_at is null;

  if tg_op = 'UPDATE' then
    if new.status = 'accepted' and old.status <> 'accepted' then
      perform private.notify(new.requester_id, 'friend_accepted',
        jsonb_build_object('actor_id', new.addressee_id));
    end if;
    return new;
  end if;
  return old;
end;
$$;

create trigger notify_friendship_inserted
  after insert on public.friendships
  for each row execute function private.notify_friendship();
create trigger notify_friendship_updated
  after update on public.friendships
  for each row when (old.status is distinct from new.status)
  execute function private.notify_friendship();
create trigger notify_friendship_deleted
  after delete on public.friendships
  for each row when (old.status = 'pending')
  execute function private.notify_friendship();

-- Shared tasks --------------------------------------------------------------------

create function private.notify_task_share() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  share public.shared_tasks := case when tg_op = 'DELETE' then old else new end;
  title text;
begin
  -- An account being deleted takes its shares with it; nobody needs a push.
  if current_setting('kairo.deleting_account', true) = 'on' then
    return share;
  end if;
  select t.title into title from public.tasks t where t.id = share.task_id;
  perform private.notify(
    share.shared_with_id,
    case when tg_op = 'DELETE' then 'task_unshared' else 'task_shared' end,
    jsonb_build_object(
      'actor_id', share.shared_by_id,
      'task_id', share.task_id,
      'task_title', title));
  return share;
end;
$$;

create trigger notify_task_shared
  after insert on public.shared_tasks
  for each row execute function private.notify_task_share();
create trigger notify_task_unshared
  after delete on public.shared_tasks
  for each row execute function private.notify_task_share();

-- Completed: a push for everyone else on the task. Edited (title or dates):
-- the inbox only.
create function private.notify_task_change() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  doer uuid := coalesce((select auth.uid()), new.owner_id);
begin
  perform private.notify(
    person.id,
    case when new.status = 'completed' and old.status <> 'completed'
      then 'task_completed' else 'task_edited' end,
    jsonb_build_object(
      'actor_id', doer, 'task_id', new.id, 'task_title', new.title))
  from (
    select s.shared_with_id as id
    from public.shared_tasks s where s.task_id = new.id
    union
    select new.owner_id
    where exists (select 1 from public.shared_tasks s where s.task_id = new.id)
  ) person
  where person.id <> doer;
  return new;
end;
$$;

create trigger notify_task_change
  after update on public.tasks
  for each row
  when (
    (new.status = 'completed' and old.status <> 'completed')
    or (new.status <> 'completed' and (
      new.title is distinct from old.title
      or new.start_date is distinct from old.start_date
      or new.due_date is distinct from old.due_date))
  )
  execute function private.notify_task_change();

-- Nudges --------------------------------------------------------------------------
-- The 30-minute limit stays in nudges_rate_limit.

create function private.notify_nudge() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.notify(new.recipient_id, 'nudge', jsonb_build_object(
    'actor_id', new.sender_id,
    'task_id', new.task_id,
    'task_title',
      (select t.title from public.tasks t where t.id = new.task_id)));
  return new;
end;
$$;

create trigger notify_nudge
  after insert on public.nudges
  for each row execute function private.notify_nudge();

-- Streak milestones ----------------------------------------------------------------
-- Days synced late (an old phone, a first import) are history, not news.

create function private.notify_streak_day() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  days int;
begin
  if new.day < (now() at time zone 'utc')::date - 2 then return new; end if;
  -- Consecutive days ending in this one share the same `day - position`.
  select count(*) into days from (
    select d.day,
           d.day + (row_number() over (order by d.day desc))::int as run
    from public.streak_days d
    where d.user_id = new.user_id and d.day <= new.day
  ) s
  where s.run = new.day + 1;
  if days in (7, 30, 100, 365) then
    perform private.notify(new.user_id, 'streak_milestone',
      jsonb_build_object('days', days));
  end if;
  return new;
end;
$$;

create trigger notify_streak_day
  after insert on public.streak_days
  for each row execute function private.notify_streak_day();

revoke execute on function private.notify_friendship() from public, anon, authenticated;
revoke execute on function private.notify_task_share() from public, anon, authenticated;
revoke execute on function private.notify_task_change() from public, anon, authenticated;
revoke execute on function private.notify_nudge() from public, anon, authenticated;
revoke execute on function private.notify_streak_day() from public, anon, authenticated;
