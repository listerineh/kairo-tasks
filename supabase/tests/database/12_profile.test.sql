-- The profile of each person: its week, photos and reactions, and what each
-- viewer receives (docs/specs/groups-goals/SPEC-social-profile.md).
begin;
create extension if not exists pgtap with schema extensions;
select * from no_plan();

create function pg_temp.new_user(name text) returns uuid
language plpgsql as $$
declare uid uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data)
  values (uid, name || '@test.local', 'authenticated', 'authenticated',
          jsonb_build_object('username', name, 'display_name', name));
  return uid;
end $$;
create function pg_temp.act_as(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

-- ana: whose profile it is. leo: her friend. sam: a friend with a task of his
-- that ana completes.
-- old: a friend no more. bad: blocked. eve: a stranger.
create temp table ids as
select pg_temp.new_user('ana') as ana, pg_temp.new_user('leo') as leo,
       pg_temp.new_user('sam') as sam, pg_temp.new_user('old') as old,
       pg_temp.new_user('bad') as bad, pg_temp.new_user('eve') as eve;
grant select on ids to authenticated, anon;
insert into public.friendships (requester_id, addressee_id, status)
select ana, leo, 'accepted' from ids
union all select sam, ana, 'accepted' from ids
union all select old, ana, 'accepted' from ids
union all select bad, ana, 'accepted' from ids;
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);

create function pg_temp.uid(who text) returns uuid language sql as
$$ select value::uuid from ids, jsonb_each_text(to_jsonb(ids)) where key = who $$;
-- What `who` gets of ana.
create function pg_temp.profile(who text, before timestamptz default null) returns jsonb
language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  r := public.get_profile_activity(pg_temp.uid('ana'), before);
  reset role;
  return r;
end $$;
create function pg_temp.photos(who text) returns jsonb
language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  r := public.get_profile_photos(pg_temp.uid('ana'));
  reset role;
  return r;
end $$;
create function pg_temp.feed(who text) returns jsonb
language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  select jsonb_agg(to_jsonb(f)) into r from public.get_feed() f
  where f.actor_id = pg_temp.uid('ana');
  reset role;
  return r;
end $$;
-- The titles of some rows, in one line.
create function pg_temp.titles(items jsonb) returns text language sql as $$
  select string_agg(x ->> 'title', ', ' order by x ->> 'title')
  from jsonb_array_elements(items) x where x ->> 'title' is not null
$$;
create function pg_temp.share(value text) returns void language sql as $$
  update public.profiles set activity_visibility = value where id = pg_temp.uid('ana')
$$;

select pg_temp.act_as(ana) from ids;
insert into public.tasks (owner_id, title, status)
select ana, x, 'completed' from ids, unnest(array['Planta', 'Mesa', 'Sin foto']) x;
insert into public.tasks (owner_id, title, status, published)
select ana, 'Secreta', 'completed', false from ids;
reset role;
select pg_temp.act_as(sam) from ids;
insert into public.tasks (owner_id, title, status) select sam, 'Juntos', 'pending' from ids;
insert into public.shared_tasks (task_id, shared_by_id, shared_with_id)
select t.id, sam, ana from ids, public.tasks t where t.title = 'Juntos';
reset role;
select pg_temp.act_as(ana) from ids;
update public.tasks set status = 'completed' where title = 'Juntos';
reset role;
insert into public.task_photos (task_id, owner_id, path, thumb_path, width, height, taken_at)
select t.id, t.owner_id, t.owner_id || '/' || t.id || '/a.jpg',
       t.owner_id || '/' || t.id || '/a_t.jpg', 1200, 900, now()
from public.tasks t, ids
where t.owner_id in (ids.ana, ids.sam) and t.title in ('Planta', 'Mesa', 'Secreta', 'Juntos');

-- Who has a profile for whom -----------------------------------------------------

delete from public.friendships where requester_id = pg_temp.uid('old');
select pg_temp.act_as(ana) from ids;
select lives_ok($$select public.block_person((select bad from ids))$$, 'ana blocks someone');
reset role;
select is(pg_temp.profile('eve'), null, 'a stranger gets nothing');
select is(pg_temp.profile('old'), null, 'a former friend gets the same');
select is(pg_temp.profile('bad'), null, 'and so does someone blocked');
select is(array[pg_temp.photos('eve'), pg_temp.photos('old'), pg_temp.photos('bad')],
  array[null, null, null]::jsonb[], 'of the photos too');

-- Todo -----------------------------------------------------------------------------

select is(pg_temp.titles(pg_temp.profile('leo') -> 'items'), 'Mesa, Planta, Sin foto',
  'a friend sees what is published, without the tasks of others');
select is(pg_temp.titles(pg_temp.photos('leo')), 'Mesa, Planta', 'and only those photos');
select is(pg_temp.profile('leo') #>> '{totals,photos}', '2', 'counted the same');
select is(pg_temp.profile('leo') #> '{totals,last_photos}', pg_temp.photos('leo'),
  'and the last three are the first of them');
select is(pg_temp.titles(pg_temp.profile('sam') -> 'items'), 'Juntos, Mesa, Planta, Sin foto',
  'whose task ana completed sees that too');
select is(pg_temp.titles(pg_temp.photos('sam')), 'Mesa, Planta',
  'but the photo sam took is not one of ana''s');
select is(pg_temp.titles(pg_temp.photos('ana')), 'Mesa, Planta, Secreta',
  'mine are all of them');
select is(pg_temp.profile('ana') #>> '{totals,photos}', '3', 'and so is my number');

-- What my friends get of mine.
select is(
  (select string_agg(x ->> 'title', ', ')
   from jsonb_array_elements(pg_temp.profile('ana') -> 'items') x
   where not (x ->> 'shared')::boolean),
  'Secreta', 'mine say which one friends do not get');
select ok(
  (select bool_and(not x ? 'shared')
   from jsonb_array_elements(pg_temp.profile('leo') -> 'items') x),
  'a friend is never told that something is missing');

-- A photo that leo reported.
insert into private.reports (reporter_id, reported_id, kind, target_id, task_id, reason)
select ids.leo, ids.ana, 'photo', t.id, t.id, 'private'
from ids, public.tasks t where t.owner_id = ids.ana and t.title = 'Mesa';
select is(pg_temp.titles(pg_temp.photos('leo')), 'Planta', 'what I reported goes from the photos');
select is(pg_temp.profile('leo') #>> '{totals,photos}', '1', 'and from the number');
select is(pg_temp.profile('sam') #>> '{totals,photos}', '2', 'but not for others');

-- One that the review removed, from everyone but ana.
insert into private.removed_content (content_id, kind)
select t.id, 'activity' from ids, public.tasks t
where t.owner_id = ids.ana and t.title = 'Mesa';
select is(pg_temp.titles(pg_temp.photos('sam')), 'Planta', 'nobody gets a removed one');
select is(
  (select (x ->> 'shared')::boolean
   from jsonb_array_elements(pg_temp.profile('ana') -> 'items') x where x ->> 'title' = 'Mesa'),
  false, 'and ana knows that her friends do not see it');

-- Reactions ------------------------------------------------------------------------

select pg_temp.act_as(leo) from ids;
select lives_ok(
  $$select public.set_reaction('cheer',
    (select f.id from public.get_feed() f where f.title = 'Planta'))$$, 'a friend reacts');
reset role;
create function pg_temp.reactions(who text) returns text language sql as $$
  select concat_ws(' ', coalesce(x ->> 'my_reaction', '-'), x #>> '{reactions,others}',
    x #>> '{reactions,name}')
  from jsonb_array_elements(pg_temp.profile(who) -> 'items') x where x ->> 'title' = 'Planta'
$$;
select is(pg_temp.reactions('leo'), 'cheer', 'their profile has my reaction');
select is(pg_temp.reactions('ana'), '- 1 leo', 'and mine, who reacted');
select is(pg_temp.reactions('sam'), '- 1', 'someone I do not know is only a number');
select is(pg_temp.profile('leo') -> 'items', pg_temp.feed('leo'),
  'the profile and the Muro say the same of each card');

-- The week ---------------------------------------------------------------------------

select is(jsonb_array_length(pg_temp.profile('leo') #> '{totals,week_days}'), 7, 'seven days');
select is(pg_temp.profile('leo') #>> '{totals,week,tasks}', '4', 'a friend gets what is published');
select is(pg_temp.profile('ana') #>> '{totals,week,tasks}', '5', 'and mine is complete');
select is(
  (select sum((d ->> 'tasks')::int)::text
   from jsonb_array_elements(pg_temp.profile('leo') #> '{totals,week_days}') d),
  '4', 'the seven days add up to the week');
select is(
  extract(isodow from (pg_temp.profile('leo') #>> '{totals,week_days,0,day}')::date)::int,
  1, 'from Monday');

-- On Friday 1 January 2027, Monday to Thursday are of the year before.
create or replace function private.local_date(p_at timestamptz, p_user uuid) returns date
language sql stable as $$ select '2027-01-01'::date $$;
delete from public.activity_days where user_id = pg_temp.uid('ana');
insert into public.activity_days
  (user_id, day, tasks, goals, photos, published_tasks, published_goals, published_photos)
select ids.ana, d.day, d.n, 0, 0, d.n, 0, 0 from ids,
  (values ('2026-12-27'::date, 9), ('2026-12-28', 2), ('2026-12-31', 3)) d (day, n);
select is(
  (select string_agg(d ->> 'tasks', ' ' order by d ->> 'day')
   from jsonb_array_elements(pg_temp.profile('leo') #> '{totals,week_days}') d),
  '2 0 0 3 0 0 0', 'the first week of January has its days of December');
select is(pg_temp.profile('leo') #>> '{totals,week,tasks}', '5', 'and so does its total');
select is(pg_temp.profile('leo') #>> '{totals,year,tasks}', '0', 'but the year starts on the 1st');
select is(pg_temp.profile('leo') #>> '{totals,today}', '2027-01-01', 'it says which day is today');

-- Solo cuántas -----------------------------------------------------------------------

select pg_temp.share('counts');
select is(pg_temp.titles(pg_temp.profile('leo') -> 'items'), null, 'only how many: no titles');
select is(
  (select string_agg(distinct x ->> 'kind', ',')
   from jsonb_array_elements(pg_temp.profile('leo') -> 'items') x),
  null, 'nor a line for a day without a published time');
select is(pg_temp.photos('leo'), '[]'::jsonb, 'no photos');
select is(pg_temp.profile('leo') #>> '{totals,photos}', '0', 'nor how many there are');
select is(pg_temp.profile('leo') #> '{totals,last_photos}', '[]'::jsonb, 'nor the last ones');
select is(jsonb_array_length(pg_temp.profile('leo') #> '{totals,week_days}'), 7, 'the bars stay');
select is(pg_temp.profile('ana') #>> '{totals,photos}', '3', 'mine do not change');

-- Nada ---------------------------------------------------------------------------------

select pg_temp.share('none');
select is(pg_temp.profile('leo') -> 'items', '[]'::jsonb, 'nothing: no activity');
select is(
  (select string_agg(k, ' ' order by k)
   from jsonb_object_keys(pg_temp.profile('leo') -> 'totals') k),
  'streak week year', 'only totals, without days or photos');
select is(pg_temp.photos('leo'), '[]'::jsonb, 'and no photos');

-- Access ------------------------------------------------------------------------------

select ok(not has_function_privilege('anon',
  'public.get_profile_photos(uuid, timestamptz, uuid, int)', 'execute'),
  'no session, no photos');
select ok(not has_function_privilege('authenticated',
  'private.activity_items(uuid, uuid[], timestamptz, uuid, int, boolean, boolean)', 'execute'),
  'nobody chooses who is looking');
select is(pg_temp.profile('ana', now() + interval '1 day') -> 'totals', null,
  'the next pages have no totals');

select * from finish();
rollback;
