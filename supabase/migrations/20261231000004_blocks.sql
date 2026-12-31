-- Blocking a person (docs/specs/groups-goals/SPEC-social-safety.md, section 1).
--
-- A block hides two people from each other everywhere, whoever made it, and
-- never tells the other one. Every rule asks private.is_blocked or, where a
-- query reads many people, private.hidden_people.
--
-- Rollback: recreate the two policies from 20261229000003 and 20260825000001,
-- private.are_friends from 20261229000006 and private.notify from
-- 20261230000004. The table can stay.

create table public.blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create index idx_blocks_blocked on public.blocks (blocked_id);

alter table public.blocks enable row level security;

-- Only who blocked. The other person must not find out.
create policy "Users can see the blocks they made"
  on public.blocks for select to authenticated
  using (blocker_id = (select auth.uid()));

revoke all on public.blocks from public, anon, authenticated;
grant select on public.blocks to authenticated;

-- Asking --------------------------------------------------------------------------------

create function private.is_blocked(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.blocks k
    where (k.blocker_id = a and k.blocked_id = b)
       or (k.blocker_id = b and k.blocked_id = a)
  );
$$;

-- Everyone the caller must not see, in one list, so a search over every
-- profile asks once instead of once per person.
create function private.hidden_people()
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(
    case when k.blocker_id = (select auth.uid()) then k.blocked_id else k.blocker_id end
  ), '{}')
  from public.blocks k
  where (select auth.uid()) in (k.blocker_id, k.blocked_id);
$$;

revoke execute on function private.is_blocked(uuid, uuid) from public, anon;
revoke execute on function private.hidden_people() from public, anon;
grant execute on function private.is_blocked(uuid, uuid) to authenticated;
grant execute on function private.hidden_people() to authenticated;

-- The rules that ask --------------------------------------------------------------------

drop policy "Users can view any profile" on public.profiles;
create policy "Users can view profiles"
  on public.profiles for select to authenticated
  using (id <> all ((select private.hidden_people())::uuid[]));

drop policy "Users can send friend requests" on public.friendships;
create policy "Users can send friend requests"
  on public.friendships for insert to authenticated
  with check (
    requester_id = (select auth.uid())
    and requester_id <> addressee_id
    and status = 'pending'
    and not private.is_blocked(requester_id, addressee_id)
  );

create or replace function private.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not private.is_blocked(a, b) and exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester_id = a and f.addressee_id = b)
        or (f.requester_id = b and f.addressee_id = a))
  );
$$;

-- As in 20261230000004, plus the block: nobody hears about someone they
-- blocked or who blocked them, not even through a third person's task.
create or replace function private.notify(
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
  if private.is_blocked(p_user, actor) then return null; end if;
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

-- Blocking and unblocking --------------------------------------------------------------

create function private.block(p_blocker uuid, p_blocked uuid) returns void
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
  delete from public.notifications n
  where (n.user_id = p_blocker and n.actor_id = p_blocked)
     or (n.user_id = p_blocked and n.actor_id = p_blocker);
end;
$$;

create function private.block_my_person(p_user uuid) returns void
language sql
security definer
set search_path = ''
as $$ select private.block((select auth.uid()), p_user); $$;

-- Only the block goes away; the friendship and the shares do not come back.
create function private.unblock_my_person(p_user uuid) returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.blocks k
  where k.blocker_id = (select auth.uid()) and k.blocked_id = p_user;
$$;

-- The one place where a blocked person still has a name: my own list.
create function private.my_blocked_people()
returns table (
  id uuid, username text, display_name text, avatar_url text,
  blocked_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.username, p.display_name, p.avatar_url, k.created_at
  from public.blocks k
  join public.profiles p on p.id = k.blocked_id
  where k.blocker_id = (select auth.uid())
  order by k.created_at desc, p.id;
$$;

revoke execute on function private.block(uuid, uuid) from public, anon, authenticated;
revoke execute on function private.block_my_person(uuid) from public, anon;
revoke execute on function private.unblock_my_person(uuid) from public, anon;
revoke execute on function private.my_blocked_people() from public, anon;
grant execute on function private.block_my_person(uuid) to authenticated;
grant execute on function private.unblock_my_person(uuid) to authenticated;
grant execute on function private.my_blocked_people() to authenticated;

-- What the API exposes: plain wrappers without rights of their own.
create function public.block_person(p_user uuid) returns void
language sql
set search_path = ''
as $$ select private.block_my_person(p_user); $$;

create function public.unblock_person(p_user uuid) returns void
language sql
set search_path = ''
as $$ select private.unblock_my_person(p_user); $$;

create function public.blocked_people()
returns table (
  id uuid, username text, display_name text, avatar_url text,
  blocked_at timestamptz
)
language sql
stable
set search_path = ''
as $$ select * from private.my_blocked_people(); $$;

revoke execute on function public.block_person(uuid) from public, anon;
revoke execute on function public.unblock_person(uuid) from public, anon;
revoke execute on function public.blocked_people() from public, anon;
grant execute on function public.block_person(uuid) to authenticated;
grant execute on function public.unblock_person(uuid) to authenticated;
grant execute on function public.blocked_people() to authenticated;
