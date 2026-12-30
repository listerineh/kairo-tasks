-- Complete a task with a photo (docs/specs/groups-goals/SPEC-task-photos.md).
--
-- One photo per task. Its owner and the friends the task is shared with can
-- see it; only the owner can add, change or remove it. Files live in the private
-- `task-photos` bucket under <owner id>/<task id>/; the table holds their
-- paths and size so the app (and a future wrapped) can find them.

create table public.task_photos (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null unique references public.tasks (id) on delete cascade,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  path text not null,
  thumb_path text not null,
  width int not null check (width > 0),
  height int not null check (height > 0),
  taken_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index idx_task_photos_owner_taken on public.task_photos (owner_id, taken_at);

create trigger task_photos_updated_at
  before update on public.task_photos
  for each row execute function public.update_updated_at();

alter table public.task_photos enable row level security;

-- Whoever can see the task (its owner, friends it is shared with) sees the photo.
create policy "Users can see photos of tasks they can see"
  on public.task_photos for select to authenticated
  using (private.can_see_task(task_id, (select auth.uid())));

create policy "Owners can add their task photos"
  on public.task_photos for insert to authenticated
  with check ((select auth.uid()) = owner_id);

create policy "Owners can update their task photos"
  on public.task_photos for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy "Owners can delete their task photos"
  on public.task_photos for delete to authenticated
  using ((select auth.uid()) = owner_id);

-- A photo may only belong to a task of the same owner; it raises KP001.
-- A task that is not there yet (still in the phone's outbox) is left to the
-- foreign key, whose 23503 the app retries later.
create or replace function private.task_photos_check_owner()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if exists (
    select 1 from public.tasks t
    where t.id = new.task_id and t.owner_id <> new.owner_id
  ) then
    raise exception 'task % does not belong to the photo owner', new.task_id
      using errcode = 'KP001';
  end if;
  return new;
end;
$$;

revoke execute on function private.task_photos_check_owner() from public, anon, authenticated;

create trigger task_photos_check_owner
  before insert or update of task_id, owner_id on public.task_photos
  for each row execute function private.task_photos_check_owner();

-- Private bucket: read through signed URLs, JPEG only, 1 MB per file.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('task-photos', 'task-photos', false, 1048576, array['image/jpeg'])
on conflict (id) do nothing;

-- The second folder of a file is its task id. Compared as text, so a
-- malformed path is simply not readable instead of raising a cast error.
create or replace function private.can_see_task_photo_file(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.tasks t
    where t.id::text = (storage.foldername(p_name))[2]
      and (
        t.owner_id = auth.uid()
        or exists (
          select 1 from public.shared_tasks st
          where st.task_id = t.id and st.shared_with_id = auth.uid()
        )
      )
  );
$$;

revoke execute on function private.can_see_task_photo_file(text) from public, anon;
grant execute on function private.can_see_task_photo_file(text) to authenticated;

create policy "Users can read photo files of tasks they can see"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'task-photos'
    and private.can_see_task_photo_file(name)
  );

create policy "Owners can upload their task photo files"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'task-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

create policy "Owners can replace their task photo files"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'task-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  )
  with check (
    bucket_id = 'task-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

create policy "Owners can delete their task photo files"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'task-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

-- Photo changes reach the user's other devices live.
alter publication supabase_realtime add table public.task_photos;
