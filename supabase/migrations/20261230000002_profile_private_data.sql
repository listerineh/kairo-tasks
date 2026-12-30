-- Private account data leaves `profiles`.
--
-- Every signed-in person may read `profiles` (friend search, shared tasks),
-- so it holds only what others may see. The push token moves to
-- `private.push_tokens`, which the API does not expose, and the email is no
-- longer copied: it lives in `auth.users` and the app reads it from the
-- session.
--
-- The two columns stay, always null, because installed apps write
-- `profiles.fcm_token` and stream every column. A trigger stores the token
-- in its new place. Column grants would break that stream.
--
-- Deploy the `push` function of the same change BEFORE applying this: it
-- keeps pushes queued until `push_token` exists, while the old one would
-- drop them.

create table private.push_tokens (
  user_id uuid primary key references auth.users (id) on delete cascade,
  token text not null,
  updated_at timestamptz not null default now()
);

alter table private.push_tokens enable row level security;
revoke all on private.push_tokens from public, anon, authenticated;

-- BEFORE, so the values are never written to the row and Realtime never
-- broadcasts them.
create or replace function private.profiles_hide_private_data()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.fcm_token is not null then
    insert into private.push_tokens (user_id, token)
    values (new.id, new.fcm_token)
    on conflict (user_id) do update
      set token = excluded.token, updated_at = now();
    new.fcm_token := null;
  end if;
  new.email := null;
  return new;
end;
$$;

revoke execute on function private.profiles_hide_private_data()
  from public, anon, authenticated;

-- Creating the trigger locks writes to the table until this commits, so no
-- token is registered between the copy and the clean-up.
create trigger profiles_hide_private_data
  before insert or update on public.profiles
  for each row execute function private.profiles_hide_private_data();

insert into private.push_tokens (user_id, token)
select id, fcm_token from public.profiles where fcm_token is not null;

update public.profiles set fcm_token = null, email = null
where fcm_token is not null or email is not null;

-- The push function reaches the tokens only through these, with the service
-- role.

create or replace function public.push_token(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select t.token from private.push_tokens t where t.user_id = p_user;
$$;

-- Clears only the token that was rejected, never a newer one.
create or replace function public.push_clear_token(p_user uuid, p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from private.push_tokens t
  where t.user_id = p_user and t.token = p_token;
$$;

revoke execute on function public.push_token(uuid) from public, anon, authenticated;
revoke execute on function public.push_clear_token(uuid, text) from public, anon, authenticated;
grant execute on function public.push_token(uuid) to service_role;
grant execute on function public.push_clear_token(uuid, text) to service_role;
