-- Hardening from the Supabase advisors
-- (docs/specs/groups-goals/SPEC-supabase-platform.md, slice 1).
--
-- 1. Policies call auth.uid() once per query instead of once per row:
--    `(select auth.uid())`. Same rules.
-- 2. get_public_friend_tasks no longer sends the title and description of a
--    task on a private calendar (unless it is shared with the viewer). The
--    app already hid them, but any signed-in friend could read them by
--    calling the RPC directly.
-- 3. rls_auto_enable is the event trigger that turns RLS on for new public
--    tables. It stays; it just stops being exposed as an RPC.
-- 4. A duplicate index goes, two missing foreign key indexes come.
--
-- Accepted and not changed: pg_net stays in `public`. Moving it means dropping
-- and recreating the extension, which breaks the push triggers.

-- 1. Policies ---------------------------------------------------------------

drop policy "Users can delete own friend requests" on public.friendships;
create policy "Users can delete own friend requests"
  on public.friendships for delete to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

drop policy "Users can send friend requests" on public.friendships;
create policy "Users can send friend requests"
  on public.friendships for insert to authenticated
  with check (
    requester_id = (select auth.uid()) and requester_id <> addressee_id
  );

drop policy "Users can update own friendship" on public.friendships;
create policy "Users can update own friendship"
  on public.friendships for update to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id))
  with check ((select auth.uid()) in (requester_id, addressee_id));

drop policy "Users can view own friendships" on public.friendships;
create policy "Users can view own friendships"
  on public.friendships for select to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

drop policy "Users can nudge friends about shared tasks" on public.nudges;
create policy "Users can nudge friends about shared tasks"
  on public.nudges for insert to authenticated
  with check (
    (select auth.uid()) = sender_id
    and exists (
      select 1 from public.friendships f
      where f.status = 'accepted'
        and (
          (f.requester_id = nudges.sender_id and f.addressee_id = nudges.recipient_id)
          or (f.requester_id = nudges.recipient_id and f.addressee_id = nudges.sender_id)
        )
    )
    and private.can_see_task(task_id, sender_id)
    and private.can_see_task(task_id, recipient_id)
  );

drop policy "Users can see nudges they sent or got" on public.nudges;
create policy "Users can see nudges they sent or got"
  on public.nudges for select to authenticated
  using ((select auth.uid()) in (sender_id, recipient_id));

drop policy "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile"
  on public.profiles for insert to authenticated
  with check ((select auth.uid()) = id);

drop policy "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
  on public.profiles for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

drop policy "Task owners can share their tasks" on public.shared_tasks;
create policy "Task owners can share their tasks"
  on public.shared_tasks for insert to authenticated
  with check (
    shared_by_id = (select auth.uid())
    and exists (
      select 1 from public.tasks
      where tasks.id = shared_tasks.task_id
        and tasks.owner_id = (select auth.uid())
    )
    and exists (
      select 1 from public.friendships
      where friendships.status = 'accepted'
        and (
          (friendships.requester_id = (select auth.uid())
            and friendships.addressee_id = shared_tasks.shared_with_id)
          or (friendships.addressee_id = (select auth.uid())
            and friendships.requester_id = shared_tasks.shared_with_id)
        )
    )
  );

drop policy "Task owners can unshare their tasks" on public.shared_tasks;
create policy "Task owners can unshare their tasks"
  on public.shared_tasks for delete to authenticated
  using (shared_by_id = (select auth.uid()));

drop policy "Users can view their shared tasks" on public.shared_tasks;
create policy "Users can view their shared tasks"
  on public.shared_tasks for select to authenticated
  using ((select auth.uid()) in (shared_with_id, shared_by_id));

drop policy "Users can create own tasks" on public.tasks;
create policy "Users can create own tasks"
  on public.tasks for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy "Users can delete own tasks" on public.tasks;
create policy "Users can delete own tasks"
  on public.tasks for delete to authenticated
  using (owner_id = (select auth.uid()));

drop policy "Users can update own tasks or shared tasks" on public.tasks;
create policy "Users can update own tasks or shared tasks"
  on public.tasks for update to authenticated
  using (
    owner_id = (select auth.uid())
    or id in (
      select st.task_id from public.shared_tasks st
      where st.shared_with_id = (select auth.uid())
    )
  );

drop policy "Users can view own or shared tasks" on public.tasks;
create policy "Users can view own or shared tasks"
  on public.tasks for select to authenticated
  using (
    owner_id = (select auth.uid())
    or id in (
      select st.task_id from public.shared_tasks st
      where st.shared_with_id = (select auth.uid())
    )
  );

-- 2. Friend calendar: private calendars send busy time only ------------------

create or replace function public.get_public_friend_tasks()
returns table (
  id uuid,
  owner_id uuid,
  title text,
  description text,
  priority text,
  status text,
  start_date timestamptz,
  due_date timestamptz,
  created_at timestamptz,
  updated_at timestamptz,
  calendar_visibility text,
  is_shared_with_me boolean
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  viewer_id uuid := auth.uid();
begin
  -- Runs as the owner to read friends' tasks that RLS would hide, so it
  -- filters by accepted friendship itself and blanks the text of tasks on a
  -- private calendar that are not shared with the viewer.
  return query
    select
      t.id,
      t.owner_id,
      case when p.calendar_visibility = 'public' or st.shared_with_id is not null
        then t.title end,
      case when p.calendar_visibility = 'public' or st.shared_with_id is not null
        then t.description end,
      t.priority,
      t.status,
      t.start_date,
      t.due_date,
      t.created_at,
      t.updated_at,
      p.calendar_visibility::text,
      (st.shared_with_id is not null)
    from public.tasks t
    join public.profiles p on p.id = t.owner_id
    left join public.shared_tasks st
      on st.task_id = t.id and st.shared_with_id = viewer_id
    where t.owner_id <> viewer_id
      and t.owner_id in (
        select f.requester_id from public.friendships f
        where f.addressee_id = viewer_id and f.status = 'accepted'
        union
        select f.addressee_id from public.friendships f
        where f.requester_id = viewer_id and f.status = 'accepted'
      );
end;
$$;

revoke execute on function public.get_public_friend_tasks() from public, anon;
grant execute on function public.get_public_friend_tasks() to authenticated;

-- 3. The RLS event trigger is not an API --------------------------------------

do $$
begin
  if exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'rls_auto_enable'
  ) then
    revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
  end if;
end;
$$;

-- 4. Indexes -----------------------------------------------------------------

drop index if exists public.idx_profiles_username_unique;
create index if not exists idx_nudges_task_id on public.nudges (task_id);
create index if not exists idx_shared_tasks_shared_by_id on public.shared_tasks (shared_by_id);
