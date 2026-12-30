-- Earned streak days (docs/specs/groups-goals/SPEC-streak.md).
--
-- One row per user and local day on which they completed a task. The app
-- writes the row the first time a task is completed that day; deleting or
-- unchecking the task later never removes it, so there is no update or
-- delete policy. `day` is the phone's local date, so the server never needs
-- a time zone.

create table public.streak_days (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  earned_at timestamptz not null default now(),
  primary key (user_id, day)
);

alter table public.streak_days enable row level security;

create policy "Users can see their streak days"
  on public.streak_days for select to authenticated
  using (user_id = (select auth.uid()));

-- No future days: the widest time zone is UTC+14, so a local date can be at
-- most one day ahead of the UTC date.
create policy "Users can record their streak days"
  on public.streak_days for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and day <= (now() at time zone 'utc')::date + 1
  );

grant select, insert on public.streak_days to authenticated;
revoke update, delete on public.streak_days from authenticated, anon;
