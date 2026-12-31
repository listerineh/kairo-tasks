-- Only the person who gets a friend request can accept it.
--
-- Until now either side could write any column of the row, so whoever asked
-- could mark their own request as accepted (or create it accepted), and
-- whoever was asked could change who it came from. Each of those made a
-- friendship that the other person never agreed to, and friends see
-- calendars, focus and, soon, activity.
--
-- The app already works this way; nothing changes for it.
--
-- Rollback: grant update on the table to authenticated, drop the trigger and
-- its function, and recreate the insert policy from 20261229000003.

-- 1. A request always starts waiting.
drop policy "Users can send friend requests" on public.friendships;
create policy "Users can send friend requests"
  on public.friendships for insert to authenticated
  with check (
    requester_id = (select auth.uid())
    and requester_id <> addressee_id
    and status = 'pending'
  );

-- 2. Who asked whom never changes: the app may write only the answer and the
-- colors.
revoke update on public.friendships from public, anon, authenticated;
grant update (status, requester_color, addressee_color)
  on public.friendships to authenticated;

-- 3. The answer belongs to the person who was asked. A policy cannot compare
-- the old row with the new one, so a trigger does. Without a signed-in user
-- it is the server itself.
create function private.friendships_check_answer() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status is distinct from old.status
     and (select auth.uid()) is not null
     and (select auth.uid()) <> old.addressee_id then
    raise exception 'Only the person who was asked can answer a friend request'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke execute on function private.friendships_check_answer() from public, anon, authenticated;

create trigger friendships_check_answer
  before update on public.friendships
  for each row execute function private.friendships_check_answer();
