-- Friends can read activity, now that they can be blocked and reported
-- (docs/specs/groups-goals/SPEC-social-safety.md, section 4).
--
-- The two reading functions of 20261231000002 move to `private`, and the API
-- gets plain wrappers without rights of their own, like the other functions
-- of the app.
--
-- Rollback: revoke execute on the two public functions from authenticated,
-- and recreate the storage policy from 20261229000002.

alter function public.get_feed(timestamptz, uuid, int) set schema private;
alter function public.get_profile_activity(uuid, timestamptz, uuid, int) set schema private;

grant execute on function private.get_feed(timestamptz, uuid, int) to authenticated;
grant execute on function private.get_profile_activity(uuid, timestamptz, uuid, int) to authenticated;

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
  photo_height int
)
language sql
stable
set search_path = ''
as $$ select * from private.get_feed(p_before, p_before_id, p_limit); $$;

create function public.get_profile_activity(
  p_user uuid,
  p_before timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 30
) returns jsonb
language sql
stable
set search_path = ''
as $$ select private.get_profile_activity(p_user, p_before, p_before_id, p_limit); $$;

revoke execute on function public.get_feed(timestamptz, uuid, int) from public, anon;
revoke execute on function public.get_profile_activity(uuid, timestamptz, uuid, int) from public, anon;
grant execute on function public.get_feed(timestamptz, uuid, int) to authenticated;
grant execute on function public.get_profile_activity(uuid, timestamptz, uuid, int) to authenticated;

-- A friend who sees an activity in detail may load its photo.
grant execute on function private.can_see_activity_photo(text) to authenticated;

drop policy "Users can read photo files of tasks they can see" on storage.objects;
create policy "Users can read photo files of tasks they can see"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'task-photos'
    and (private.can_see_task_photo_file(name) or private.can_see_activity_photo(name))
  );
