-- "En foco" in Juntos (docs/specs/groups-goals/SPEC-supabase-platform.md,
-- slice 4).
--
-- While a focus round runs the app tracks presence on the private Realtime
-- channel `focus:<my id>`. Realtime Authorization checks these policies on
-- realtime.messages when a client joins a private channel:
--   * only I can track (insert presence) on focus:<my id>;
--   * I and my accepted friends can listen (select presence) to it.
-- Nothing else uses private channels yet, so other topics stay closed.

-- Whether a and b have an accepted friendship. Definer, so the policy does
-- not depend on the caller's own read access to friendships.
create or replace function private.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester_id = a and f.addressee_id = b)
        or (f.requester_id = b and f.addressee_id = a))
  );
$$;

revoke execute on function private.are_friends(uuid, uuid) from public, anon;
grant execute on function private.are_friends(uuid, uuid) to authenticated;

-- The user id in a focus topic, or null for any other topic. Compared as
-- text first so a malformed topic never raises.
create or replace function private.focus_topic_owner(p_topic text)
returns uuid
language sql
immutable
set search_path = ''
as $$
  select case
    when p_topic ~ '^focus:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then substr(p_topic, 7)::uuid
  end;
$$;

revoke execute on function private.focus_topic_owner(text) from public, anon;
grant execute on function private.focus_topic_owner(text) to authenticated;

drop policy if exists "focus: owner and friends listen" on realtime.messages;
create policy "focus: owner and friends listen"
  on realtime.messages
  for select
  to authenticated
  using (
    realtime.messages.extension = 'presence'
    and private.focus_topic_owner(realtime.topic()) is not null
    and (
      private.focus_topic_owner(realtime.topic()) = (select auth.uid())
      or private.are_friends(private.focus_topic_owner(realtime.topic()), (select auth.uid()))
    )
  );

drop policy if exists "focus: only the owner tracks" on realtime.messages;
create policy "focus: only the owner tracks"
  on realtime.messages
  for insert
  to authenticated
  with check (
    realtime.messages.extension = 'presence'
    and private.focus_topic_owner(realtime.topic()) = (select auth.uid())
  );
