-- Personal goals (docs/specs/groups-goals/SPEC-goals.md).
--
-- A goal groups tasks toward one result. Progress is computed on the device
-- from the tasks it already has, so the server only stores the goal and
-- each task's goal_id. Deleting a goal keeps its tasks (goal_id → null).
-- Group goals (module group-goals) will add a group_id later.

create table public.goals (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 80),
  description text,
  due_date date,
  tone text not null default 'sage'
    check (tone in ('sage', 'blue', 'clay', 'iris', 'sand')),
  completed_at timestamptz,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index idx_goals_owner_archived on public.goals (owner_id, archived_at);

create trigger goals_updated_at
  before update on public.goals
  for each row execute function public.update_updated_at();

alter table public.goals enable row level security;

create policy "Owners can see their goals"
  on public.goals for select to authenticated
  using ((select auth.uid()) = owner_id);

create policy "Owners can create their goals"
  on public.goals for insert to authenticated
  with check ((select auth.uid()) = owner_id);

create policy "Owners can update their goals"
  on public.goals for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy "Owners can delete their goals"
  on public.goals for delete to authenticated
  using ((select auth.uid()) = owner_id);

-- Tasks point at most at one goal.
alter table public.tasks
  add column goal_id uuid references public.goals (id) on delete set null;

create index idx_tasks_goal_id on public.tasks (goal_id) where goal_id is not null;

-- A task may only join a goal of its own owner. It runs as its owner so the
-- check sees the goal whatever the caller's RLS allows; it raises KG001.
create or replace function private.tasks_check_goal_owner()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.goal_id is not null
     and (tg_op = 'INSERT' or new.goal_id is distinct from old.goal_id
          or new.owner_id is distinct from old.owner_id)
     and not exists (
       select 1 from public.goals g
       where g.id = new.goal_id and g.owner_id = new.owner_id
     ) then
    raise exception 'goal % does not belong to the task owner', new.goal_id
      using errcode = 'KG001';
  end if;
  return new;
end;
$$;

revoke execute on function private.tasks_check_goal_owner() from public, anon, authenticated;

create trigger tasks_check_goal_owner
  before insert or update of goal_id, owner_id on public.tasks
  for each row execute function private.tasks_check_goal_owner();

-- Goal changes reach the user's other devices live.
alter publication supabase_realtime add table public.goals;
