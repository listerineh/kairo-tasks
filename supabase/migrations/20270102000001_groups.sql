-- Groups of up to 20 people (docs/specs/groups-goals/SPEC-groups.md).
--
-- The app reads and changes a group only through the functions below. Each one
-- checks who is asking, and answers the same for a group that does not exist
-- and for one that the caller is not in.
--
-- Rollback: a new migration that drops these functions and the four tables,
-- and `group_id` from notifications, and restores private.notify from
-- 20261231000004, private.block from 20270101000001, and the two functions of
-- the reports from 20261231000005. The groups are lost; nothing else is.

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 1 and 40),
  tone text not null default 'sage'
    check (tone in ('sage', 'blue', 'clay', 'iris', 'sand')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.group_members (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  -- The moment itself: it decides who takes over when the owner goes.
  joined_at timestamptz not null default clock_timestamp(),
  primary key (group_id, user_id)
);

create index idx_group_members_user on public.group_members (user_id);
create unique index idx_group_members_owner
  on public.group_members (group_id) where role = 'owner';

-- The one link of each group. Kept as it is, and not as a hash, so that every
-- admin can share the same one.
create table private.group_links (
  group_id uuid primary key references public.groups (id) on delete cascade,
  code text not null unique,
  expires_at timestamptz not null
);

-- A friend asked to join. A "no" stays for 30 days, so nobody insists.
create table private.group_invites (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  invited_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  declined_at timestamptz,
  primary key (group_id, user_id)
);

create index idx_group_invites_user on private.group_invites (user_id);
create index idx_group_invites_by on private.group_invites (invited_by);

create trigger groups_updated_at
  before update on public.groups
  for each row execute function public.update_updated_at();

alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table private.group_links enable row level security;
alter table private.group_invites enable row level security;
revoke all on public.groups from public, anon, authenticated;
revoke all on public.group_members from public, anon, authenticated;
revoke all on private.group_links from public, anon, authenticated;
revoke all on private.group_invites from public, anon, authenticated;

-- Notifications can be about a group -------------------------------------------------------

alter table public.notifications
  add column group_id uuid references public.groups (id) on delete cascade;
create index idx_notifications_group on public.notifications (group_id);

insert into private.notification_types (type, category, push) values
  ('group_invite', 'social', true),
  ('group_joined', 'social', false),
  ('group_owner', 'social', false);

-- As in 20261231000004, plus the group.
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
  of_group uuid := (p_data ->> 'group_id')::uuid;
  extra jsonb := jsonb_strip_nulls(p_data - 'actor_id' - 'task_id' - 'group_id');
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
    task::text, of_group::text, extra ->> 'days', actor::text,
    gen_random_uuid()::text);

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
      (user_id, type, actor_id, task_id, group_id, data, group_key)
    values (p_user, p_type, actor, task, of_group, extra, about)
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

-- Asking ------------------------------------------------------------------------------------

-- My role in a group, or null when I am not in it.
create function private.my_group_role(p_group uuid) returns text
language sql
stable
security definer
set search_path = ''
as $$
  select m.role from public.group_members m
  where m.group_id = p_group and m.user_id = (select auth.uid());
$$;

-- Stops whoever may not do this. `p_owner`: only the owner may.
-- It also keeps the group still until the change is done.
create function private.manage_group(p_group uuid, p_owner boolean default false)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_role text;
begin
  perform 1 from public.groups g where g.id = p_group for update;
  my_role := private.my_group_role(p_group);
  if my_role is null or my_role = 'member' or (p_owner and my_role <> 'owner') then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return my_role;
end;
$$;

-- How many people of a group the viewer knows about.
create function private.group_size(p_group uuid) returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.group_members m
  where m.group_id = p_group
    and m.user_id <> all ((select private.hidden_people())::uuid[]);
$$;

-- Who takes over when the owner goes.
create function private.group_heir(p_group uuid, p_leaving uuid) returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.user_id from public.group_members m
  where m.group_id = p_group and m.user_id <> p_leaving
  order by m.role = 'admin' desc, m.joined_at, m.user_id
  limit 1;
$$;

-- However someone goes (leaving, removed, or with their account), the group
-- keeps one owner, or goes with its last person.
create function private.group_member_gone() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  heir uuid;
  group_name text;
begin
  select g.name into group_name from public.groups g where g.id = old.group_id for update;
  -- The whole group is being deleted.
  if not found then return null; end if;

  delete from private.group_invites i
  where i.group_id = old.group_id and i.invited_by = old.user_id and i.declined_at is null;
  delete from public.notifications n
  where n.group_id = old.group_id and n.user_id = old.user_id;

  if old.role = 'owner' then
    heir := private.group_heir(old.group_id, old.user_id);
    if heir is not null then
      update public.group_members m set role = 'owner'
      where m.group_id = old.group_id and m.user_id = heir;
      perform private.notify(heir, 'group_owner', jsonb_build_object(
        'group_id', old.group_id, 'group_name', group_name));
    end if;
  end if;
  if not exists (select 1 from public.group_members m where m.group_id = old.group_id) then
    delete from public.groups g where g.id = old.group_id;
  end if;
  return null;
end;
$$;

create trigger group_members_gone
  after delete on public.group_members
  for each row execute function private.group_member_gone();

-- The groups I am in, and the invitations I have not answered.
create function private.get_my_groups() returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'groups', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', g.id, 'name', g.name, 'tone', g.tone, 'role', m.role,
        'people', private.group_size(g.id)) order by lower(g.name), g.id), '[]'::jsonb)
      from public.group_members m
      join public.groups g on g.id = m.group_id
      where m.user_id = (select auth.uid())),
    'invites', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', g.id, 'name', g.name, 'tone', g.tone,
        'people', private.group_size(g.id),
        'invited_by', coalesce(nullif(p.display_name, ''), p.username))
        order by i.created_at desc, g.id), '[]'::jsonb)
      from private.group_invites i
      join public.groups g on g.id = i.group_id
      join public.profiles p on p.id = i.invited_by
      where i.user_id = (select auth.uid()) and i.declined_at is null));
$$;

-- One group with its people, or null for whoever is not in it.
create function private.get_my_group(p_group uuid) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  my_role text := private.my_group_role(p_group);
  hidden uuid[] := private.hidden_people();
  result jsonb;
begin
  if my_role is null then return null; end if;

  select jsonb_build_object(
    'id', g.id, 'name', g.name, 'tone', g.tone, 'role', my_role,
    'people', private.group_size(g.id),
    'members', (
      select jsonb_agg(
        case when m.user_id = any (hidden)
          -- Only whoever manages the group gets here, and only for someone
          -- they blocked themselves: enough to take them out.
          then jsonb_build_object('id', m.user_id, 'role', m.role, 'blocked', true)
          else jsonb_build_object(
            'id', m.user_id, 'role', m.role,
            'username', p.username, 'display_name', p.display_name,
            'avatar_url', p.avatar_url, 'color', p.color,
            'friend', private.are_friends(me, m.user_id))
        end
        order by array_position(array['owner', 'admin', 'member'], m.role), m.joined_at, m.user_id)
      from public.group_members m
      join public.profiles p on p.id = m.user_id
      where m.group_id = g.id
        and (m.user_id <> all (hidden)
             or (my_role <> 'member' and exists (
               select 1 from public.blocks k
               where k.blocker_id = me and k.blocked_id = m.user_id)))))
  into result
  from public.groups g where g.id = p_group;

  if my_role <> 'member' then
    -- Also who said no: the app shows both as invited.
    result := result || jsonb_build_object('invited', (
      select coalesce(jsonb_agg(i.user_id), '[]'::jsonb)
      from private.group_invites i
      where i.group_id = p_group
        and i.user_id <> all (hidden)
        and (i.declined_at is null or i.declined_at > now() - interval '30 days')));
  end if;
  if my_role = 'owner' then
    result := result || jsonb_build_object('heir', (
      select coalesce(nullif(p.display_name, ''), p.username)
      from public.profiles p
      where p.id = private.group_heir(p_group, me) and p.id <> all (hidden)));
  end if;
  return result;
end;
$$;

-- Changing ------------------------------------------------------------------------------------

-- Puts someone in, within both limits. Every way in goes through here.
create function private.enter_group(p_group uuid, p_user uuid, p_role text default 'member')
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- One at a time per group and then per person, always in that order, so
  -- nobody takes a place twice.
  perform 1 from public.groups g where g.id = p_group for update;
  perform pg_advisory_xact_lock(hashtextextended('groups:' || p_user, 0));
  if exists (select 1 from public.group_members m
             where m.group_id = p_group and m.user_id = p_user) then
    return;
  end if;
  if (select count(*) from public.group_members m where m.group_id = p_group) >= 20 then
    raise exception 'the group is full' using errcode = 'KR003';
  end if;
  if (select count(*) from public.group_members m where m.user_id = p_user) >= 20 then
    raise exception 'too many groups' using errcode = 'KR004';
  end if;
  insert into public.group_members (group_id, user_id, role) values (p_group, p_user, p_role);
  delete from private.group_invites i where i.group_id = p_group and i.user_id = p_user;

  if p_role <> 'owner' then
    perform private.notify(m.user_id, 'group_joined', jsonb_build_object(
      'actor_id', p_user, 'group_id', p_group, 'group_name', g.name))
    from public.group_members m
    join public.groups g on g.id = m.group_id
    where m.group_id = p_group and m.role <> 'member' and m.user_id <> p_user;
  end if;
end;
$$;

create function private.create_my_group(p_name text, p_tone text) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_id uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  insert into public.groups (name, tone) values (btrim(p_name), p_tone) returning id into new_id;
  perform private.enter_group(new_id, (select auth.uid()), 'owner');
  return new_id;
end;
$$;

create function private.edit_my_group(p_group uuid, p_name text, p_tone text) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.manage_group(p_group);
  update public.groups g set name = btrim(p_name), tone = p_tone where g.id = p_group;
end;
$$;

create function private.delete_my_group(p_group uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.manage_group(p_group, true);
  delete from public.groups g where g.id = p_group;
end;
$$;

-- Asks a friend to join. Nothing tells the caller that they said no before.
create function private.invite_my_friend(p_group uuid, p_user uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  perform private.manage_group(p_group);
  if not private.are_friends(me, p_user) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if exists (select 1 from public.group_members m
             where m.group_id = p_group and m.user_id = p_user) then
    return;
  end if;
  insert into private.group_invites as i (group_id, user_id, invited_by)
  values (p_group, p_user, me)
  on conflict (group_id, user_id) do update
    set invited_by = excluded.invited_by, created_at = now(), declined_at = null
    where i.declined_at <= now() - interval '30 days';
  if found then
    perform private.notify(p_user, 'group_invite', jsonb_build_object(
      'actor_id', me, 'group_id', p_group,
      'group_name', (select g.name from public.groups g where g.id = p_group)));
  end if;
end;
$$;

create function private.answer_my_group_invite(p_group uuid, p_accept boolean) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if not exists (select 1 from private.group_invites i
                 where i.group_id = p_group and i.user_id = me and i.declined_at is null) then
    raise exception 'no such invitation' using errcode = 'KR005';
  end if;
  if p_accept then
    perform private.enter_group(p_group, me);
  else
    update private.group_invites i set declined_at = now()
    where i.group_id = p_group and i.user_id = me;
    delete from public.notifications n
    where n.user_id = me and n.group_id = p_group;
  end if;
end;
$$;

-- The link of the group: the one that works, or a new one.
create function private.share_my_group(p_group uuid, p_renew boolean) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  link private.group_links;
begin
  perform private.manage_group(p_group);
  delete from private.group_links l
  where l.group_id = p_group and (coalesce(p_renew, false) or l.expires_at <= now());
  insert into private.group_links (group_id, code, expires_at)
  values (p_group, encode(extensions.gen_random_bytes(16), 'hex'), now() + interval '7 days')
  on conflict (group_id) do nothing;
  select * into link from private.group_links l where l.group_id = p_group;
  return jsonb_build_object('code', link.code, 'expires_at', link.expires_at);
end;
$$;

-- What someone with a link sees before joining. Null when it does not work,
-- whatever the reason.
create function private.preview_group_link(p_code text) returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', case when mine.role is not null then g.id end,
    'name', g.name, 'tone', g.tone,
    'people', private.group_size(g.id),
    'friends', (
      select coalesce(jsonb_agg(coalesce(nullif(p.display_name, ''), p.username)
                                order by m.joined_at, p.id), '[]'::jsonb)
      from public.group_members m
      join public.profiles p on p.id = m.user_id
      where m.group_id = g.id and private.are_friends((select auth.uid()), m.user_id)))
  from private.group_links l
  join public.groups g on g.id = l.group_id
  left join lateral (select private.my_group_role(g.id) as role) mine on true
  where l.code = p_code and l.expires_at > now() and (select auth.uid()) is not null;
$$;

create function private.join_group_by_link(p_code text) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  target uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  select l.group_id into target from private.group_links l where l.code = p_code;
  -- The link may be changed while waiting for the group: read again after it.
  perform 1 from public.groups g where g.id = target for update;
  if not exists (select 1 from private.group_links l
                 where l.code = p_code and l.expires_at > now()) then
    raise exception 'the link does not work' using errcode = 'KR005';
  end if;
  perform private.enter_group(target, (select auth.uid()));
  return target;
end;
$$;

-- 'admin' or 'member'; 'owner' hands the group over and leaves me as admin.
create function private.set_group_role(p_group uuid, p_user uuid, p_role text) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  perform private.manage_group(p_group, true);
  if p_role is null or p_role not in ('owner', 'admin', 'member') or p_user = me
     or not exists (select 1 from public.group_members m
                    where m.group_id = p_group and m.user_id = p_user) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_role = 'owner' then
    update public.group_members m set role = 'admin'
    where m.group_id = p_group and m.user_id = me;
  end if;
  update public.group_members m set role = p_role
  where m.group_id = p_group and m.user_id = p_user;
  if p_role = 'owner' then
    perform private.notify(p_user, 'group_owner', jsonb_build_object(
      'group_id', p_group,
      'group_name', (select g.name from public.groups g where g.id = p_group)));
  end if;
end;
$$;

-- The link goes with them, so they cannot walk back in.
create function private.remove_group_person(p_group uuid, p_user uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_role text := private.manage_group(p_group);
begin
  delete from public.group_members m
  where m.group_id = p_group and m.user_id = p_user
    and m.user_id <> (select auth.uid())
    and (m.role = 'member' or my_role = 'owner');
  if not found then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  delete from private.group_links l where l.group_id = p_group;
end;
$$;

create function private.leave_my_group(p_group uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform 1 from public.groups g where g.id = p_group for update;
  delete from public.group_members m
  where m.group_id = p_group and m.user_id = (select auth.uid());
end;
$$;

-- Blocking: as in 20270101000001, plus the invitations between both ---------------------------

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
  delete from private.group_invites i
  where i.declined_at is null
    and ((i.invited_by = p_blocker and i.user_id = p_blocked)
      or (i.invited_by = p_blocked and i.user_id = p_blocker));
  -- Before the notifications: one about several people names someone else.
  delete from public.activity_reactions r
  where (r.user_id = p_blocker and r.actor_id = p_blocked)
     or (r.user_id = p_blocked and r.actor_id = p_blocker);
  delete from public.notifications n
  where (n.user_id = p_blocker and n.actor_id = p_blocked)
     or (n.user_id = p_blocked and n.actor_id = p_blocker);
end;
$$;

-- Reporting a group for its name ------------------------------------------------------------

alter table private.reports drop constraint reports_kind_check;
alter table private.reports add constraint reports_kind_check
  check (kind in ('activity', 'photo', 'profile', 'group'));

-- As in 20261231000005, plus the group. It counts against its owner, whom the
-- caller may not know, so it never blocks them.
create or replace function private.report_my_content(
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
  if p_kind = 'group' then p_block := false; end if;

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
  elsif p_kind = 'group' then
    select o.user_id, g.name into person, seen
    from public.groups g
    join public.group_members o on o.group_id = g.id and o.role = 'owner'
    where g.id = p_target and o.user_id <> me
      and private.my_group_role(g.id) is not null;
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

-- As in 20261231000005; 'removed' takes the name away from a group.
create or replace function private.resolve_report(p_id uuid, p_outcome text) returns void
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
  elsif report.kind = 'group' then
    update public.groups g set name = 'Grupo' where g.id = report.target_id;
    update public.notifications n set data = n.data || '{"group_name": "Grupo"}'::jsonb
    where n.group_id = report.target_id;
  end if;
  if content is not null then
    insert into private.removed_content (content_id, kind)
    values (content, report.kind) on conflict do nothing;
  end if;
  update private.reports r set status = 'removed', resolved_at = now()
  where r.status = 'open' and r.kind = report.kind and r.target_id = report.target_id;
end;
$$;

-- What the API exposes: plain wrappers without rights of their own ----------------------------

create function public.get_groups() returns jsonb
language sql stable set search_path = ''
as $$ select private.get_my_groups(); $$;

create function public.get_group(p_group uuid) returns jsonb
language sql stable set search_path = ''
as $$ select private.get_my_group(p_group); $$;

create function public.create_group(p_name text, p_tone text) returns uuid
language sql set search_path = ''
as $$ select private.create_my_group(p_name, p_tone); $$;

create function public.edit_group(p_group uuid, p_name text, p_tone text) returns void
language sql set search_path = ''
as $$ select private.edit_my_group(p_group, p_name, p_tone); $$;

create function public.delete_group(p_group uuid) returns void
language sql set search_path = ''
as $$ select private.delete_my_group(p_group); $$;

create function public.invite_to_group(p_group uuid, p_user uuid) returns void
language sql set search_path = ''
as $$ select private.invite_my_friend(p_group, p_user); $$;

create function public.answer_group_invite(p_group uuid, p_accept boolean) returns void
language sql set search_path = ''
as $$ select private.answer_my_group_invite(p_group, p_accept); $$;

create function public.share_group(p_group uuid, p_renew boolean default false) returns jsonb
language sql set search_path = ''
as $$ select private.share_my_group(p_group, p_renew); $$;

create function public.preview_group(p_code text) returns jsonb
language sql stable set search_path = ''
as $$ select private.preview_group_link(p_code); $$;

create function public.join_group(p_code text) returns uuid
language sql set search_path = ''
as $$ select private.join_group_by_link(p_code); $$;

create function public.set_group_role(p_group uuid, p_user uuid, p_role text) returns void
language sql set search_path = ''
as $$ select private.set_group_role(p_group, p_user, p_role); $$;

create function public.remove_from_group(p_group uuid, p_user uuid) returns void
language sql set search_path = ''
as $$ select private.remove_group_person(p_group, p_user); $$;

create function public.leave_group(p_group uuid) returns void
language sql set search_path = ''
as $$ select private.leave_my_group(p_group); $$;

-- For the signed-in only, and the helpers for nobody.
do $$
declare
  f regprocedure;
begin
  foreach f in array array[
    'private.my_group_role(uuid)', 'private.manage_group(uuid, boolean)',
    'private.group_size(uuid)', 'private.group_heir(uuid, uuid)',
    'private.group_member_gone()', 'private.enter_group(uuid, uuid, text)'
  ]::regprocedure[] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array[
    'private.get_my_groups()', 'private.get_my_group(uuid)',
    'private.create_my_group(text, text)', 'private.edit_my_group(uuid, text, text)',
    'private.delete_my_group(uuid)', 'private.invite_my_friend(uuid, uuid)',
    'private.answer_my_group_invite(uuid, boolean)', 'private.share_my_group(uuid, boolean)',
    'private.preview_group_link(text)', 'private.join_group_by_link(text)',
    'private.set_group_role(uuid, uuid, text)', 'private.remove_group_person(uuid, uuid)',
    'private.leave_my_group(uuid)',
    'public.get_groups()', 'public.get_group(uuid)',
    'public.create_group(text, text)', 'public.edit_group(uuid, text, text)',
    'public.delete_group(uuid)', 'public.invite_to_group(uuid, uuid)',
    'public.answer_group_invite(uuid, boolean)', 'public.share_group(uuid, boolean)',
    'public.preview_group(text)', 'public.join_group(text)',
    'public.set_group_role(uuid, uuid, text)', 'public.remove_from_group(uuid, uuid)',
    'public.leave_group(uuid)'
  ]::regprocedure[] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;
