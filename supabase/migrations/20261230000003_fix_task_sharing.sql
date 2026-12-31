-- Sharing a task from the app failed with 42P17, "infinite recursion
-- detected in policy for relation shared_tasks".
--
-- The insert policy of shared_tasks reads `tasks`, whose own policy reads
-- shared_tasks. Postgres only allows that loop while the shared_tasks policy
-- has no subquery, and 20261229000003 added one: (select auth.uid()). The
-- ownership check now runs in a function, outside the policies.

create function private.owns_task(p_task uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.tasks t where t.id = p_task and t.owner_id = p_user
  );
$$;

revoke execute on function private.owns_task(uuid, uuid) from public, anon;
grant execute on function private.owns_task(uuid, uuid) to authenticated;

drop policy "Task owners can share their tasks" on public.shared_tasks;
create policy "Task owners can share their tasks"
  on public.shared_tasks for insert to authenticated
  with check (
    shared_by_id = (select auth.uid())
    and private.owns_task(task_id, (select auth.uid()))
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
