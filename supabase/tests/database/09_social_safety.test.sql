-- Blocking and reporting, from both sides and in every place where two people
-- can meet (docs/specs/groups-goals/SPEC-social-safety.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(77);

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

-- ana and leo: friends who share. cal: a friend of both, who shares one task
-- with both. eve: a stranger. mod: reviews reports.
create temp table ids as
select pg_temp.new_user('ana') as ana, pg_temp.new_user('leo') as leo,
       pg_temp.new_user('cal') as cal, pg_temp.new_user('eve') as eve,
       pg_temp.new_user('mod') as mod,
       gen_random_uuid() as plants, gen_random_uuid() as moving,
       gen_random_uuid() as party, gen_random_uuid() as home,
       gen_random_uuid() as secret;
grant select on ids to authenticated;

insert into public.friendships (requester_id, addressee_id, status)
select ana, leo, 'accepted' from ids
union all select cal, ana, 'accepted' from ids
union all select cal, leo, 'accepted' from ids;
update public.profiles set activity_visibility = 'details', calendar_visibility = 'public';

-- ana: `plants` (done, with a photo, not shared), `moving` (shared with leo,
-- with a photo), `home` (a finished goal), `secret` ("No publicar", done).
insert into public.goals (id, owner_id, title) select home, ana, 'Casa bonita' from ids;
insert into public.tasks (id, owner_id, title, due_date)
select plants, ana, 'Regar las plantas', now() from ids
union all select moving, ana, 'Mudanza', now() from ids
union all select party, cal, 'Fiesta', now() from ids;
insert into public.tasks (id, owner_id, title, published) select secret, ana, 'Cita', false from ids;
insert into public.shared_tasks (task_id, shared_with_id, shared_by_id)
select moving, leo, ana from ids
union all select party, ana, cal from ids
union all select party, leo, cal from ids;
insert into public.task_photos (task_id, owner_id, path, thumb_path, width, height, taken_at)
select t, ana, ana || '/' || t || '/p.jpg', ana || '/' || t || '/t.jpg', 10, 10, now()
from ids, unnest(array[plants, moving]) t;
update public.tasks set status = 'completed' where id in (select plants from ids union select secret from ids);
update public.goals set completed_at = now() where id = (select home from ids);
insert into public.nudges (sender_id, recipient_id, task_id) select ana, leo, moving from ids;

-- What each one gets of the other, asked with the app's own role ---------------------
create function pg_temp.sees(viewer uuid, other uuid) returns text
language plpgsql as $$
declare r text;
begin
  perform pg_temp.act_as(viewer);
  select concat_ws(' ',
    case when exists (select 1 from public.profiles p where p.id = other) then 'profile' end,
    case when exists (select 1 from public.friendships f where other in (f.requester_id, f.addressee_id)) then 'friend' end,
    case when exists (select 1 from public.get_public_friend_tasks() t where t.owner_id = other) then 'calendar' end,
    case when private.are_friends(viewer, other) then 'focus' end,
    case when exists (select 1 from public.get_feed() f where f.actor_id = other) then 'feed' end,
    case when public.get_profile_activity(other) is not null then 'activity' end,
    case when exists (select 1 from public.tasks t where t.owner_id = other) then 'shared' end,
    case when exists (select 1 from public.task_photos t where t.owner_id = other) then 'photo' end,
    case when exists (select 1 from public.nudges n where other in (n.sender_id, n.recipient_id)) then 'nudge' end,
    case when exists (select 1 from public.notifications n where n.actor_id = other) then 'notice' end
  ) into r;
  reset role;
  return r;
end $$;
create function pg_temp.file(viewer uuid, task uuid) returns boolean
language plpgsql as $$
declare r boolean; f text := (select ana from ids) || '/' || task || '/p.jpg';
begin
  perform pg_temp.act_as(viewer);
  r := private.can_see_task_photo_file(f) or private.can_see_activity_photo(f);
  reset role;
  return r;
end $$;
create function pg_temp.has(uid uuid, kind text) returns int
language sql security definer as $$
  select count(*)::int from public.notifications where user_id = uid and type = kind;
$$;

-- Before -----------------------------------------------------------------------------

select is(pg_temp.sees((select leo from ids), (select ana from ids)),
  'profile friend calendar focus feed activity shared photo nudge notice',
  'a friend sees everything they should');
select ok(pg_temp.file((select leo from ids), (select plants from ids)),
  'a friend loads the photo of an activity they see in detail');
select ok(not pg_temp.file((select eve from ids), (select plants from ids)),
  'a stranger does not');
select is(pg_temp.sees((select eve from ids), (select ana from ids)), 'profile',
  'a stranger sees only the profile');
set local role anon;
select throws_ok($$select * from public.get_feed()$$, '42501', null, 'signed out: no feed');
select throws_ok($$select public.block_person(gen_random_uuid())$$, '42501', null, 'signed out: no blocking');
select throws_ok($$select public.report_content('profile', gen_random_uuid(), 'spam')$$, '42501', null, 'signed out: no reports');
reset role;

-- Blocking ---------------------------------------------------------------------------

select pg_temp.act_as((select leo from ids));
select throws_ok($$insert into public.blocks (blocker_id, blocked_id) select leo, ana from ids$$,
  '42501', null, 'a block goes only through its function');
select lives_ok($$select public.block_person((select ana from ids))$$, 'leo blocks ana');
select lives_ok($$select public.block_person((select ana from ids))$$, 'twice is the same');
select lives_ok($$select public.block_person((select leo from ids))$$, 'blocking myself does nothing');
select is((select count(*) from public.blocks)::int, 1, 'one block');
select is((select username from public.blocked_people()), 'ana', 'my list still has the name');
reset role;

select is(pg_temp.sees((select leo from ids), (select ana from ids)), '', 'leo gets nothing of ana');
select is(pg_temp.sees((select ana from ids), (select leo from ids)), '', 'and ana nothing of leo');
select ok(not pg_temp.file((select leo from ids), (select plants from ids)), 'no activity photo');
select ok(not pg_temp.file((select leo from ids), (select moving from ids)), 'no shared photo');
select is(pg_temp.has((select leo from ids), 'task_unshared'), 0, 'no notice that the sharing ended (leo)');
select is(pg_temp.has((select ana from ids), 'task_unshared'), 0, 'nor to ana');
select is((select count(*) from public.tasks where id = (select moving from ids))::int, 1,
  'ana keeps her task');

select pg_temp.act_as((select ana from ids));
select is((select count(*) from public.blocks)::int, 0, 'ana cannot find out that she was blocked');
select is((select count(*) from public.blocked_people())::int, 0, 'not in her list either');
select throws_ok(
  $$insert into public.friendships (requester_id, addressee_id) select ana, leo from ids$$,
  '42501', null, 'ana cannot ask leo');
select throws_ok(
  $$insert into public.shared_tasks (task_id, shared_with_id, shared_by_id) select plants, leo, ana from ids$$,
  '42501', null, 'nor share with him');
select throws_ok(
  $$insert into public.nudges (sender_id, recipient_id, task_id) select ana, leo, party from ids$$,
  '42501', null, 'nor nudge him about a task both see');
select throws_ok($$select public.report_content('profile', (select leo from ids), 'spam')$$,
  '42501', null, 'nor report who she cannot see');
select lives_ok($$select public.unblock_person((select leo from ids))$$, 'she cannot undo it');
reset role;
select ok(private.is_blocked((select ana from ids), (select leo from ids)), 'the block is still there');

select pg_temp.act_as((select leo from ids));
select throws_ok(
  $$insert into public.friendships (requester_id, addressee_id) select leo, ana from ids$$,
  '42501', null, 'leo cannot ask her while the block lasts');
reset role;

-- A third person's task stays with both, in silence between them.
select is((select count(*) from public.shared_tasks where task_id = (select party from ids))::int, 2,
  'cal still shares with both');
delete from public.notifications;
select pg_temp.act_as((select ana from ids));
update public.tasks set status = 'completed' where id = (select party from ids);
reset role;
select is(pg_temp.has((select cal from ids), 'task_completed'), 1, 'cal hears that ana finished it');
select is(pg_temp.has((select leo from ids), 'task_completed'), 0, 'leo does not');
select is(pg_temp.sees((select cal from ids), (select ana from ids)) like 'profile friend%', true,
  'nothing changes for cal');

-- Unblocking
select pg_temp.act_as((select leo from ids));
select public.unblock_person((select ana from ids));
select is((select count(*) from public.blocked_people())::int, 0, 'the list is empty');
reset role;
select is(pg_temp.sees((select leo from ids), (select ana from ids)), 'profile',
  'the profile is back, the friendship and the shares are not');
select pg_temp.act_as((select ana from ids));
select lives_ok(
  $$insert into public.friendships (requester_id, addressee_id) select ana, leo from ids$$,
  'she can ask again');
select pg_temp.act_as((select leo from ids));
update public.friendships set status = 'accepted' where requester_id = (select ana from ids);
reset role;
insert into public.shared_tasks (task_id, shared_with_id, shared_by_id) select moving, leo, ana from ids;

-- Reporting --------------------------------------------------------------------------

insert into private.moderators select mod from ids;
create function pg_temp.act_id(task uuid) returns uuid
language sql security definer as $$ select id from public.activities where task_id = task $$;
create function pg_temp.titles(viewer uuid) returns text
language plpgsql as $$
declare r text;
begin
  perform pg_temp.act_as(viewer);
  select string_agg(coalesce(f.title, f.goal_title), ',' order by coalesce(f.title, f.goal_title))
  into r from (
    select f.title, f.goal_title, f.task_id, f.kind, f.actor_id
    from public.get_feed() f where f.actor_id <> viewer
    union all
    -- Mine, from my profile: it keeps my complete record.
    select p.title, p.goal_title, p.task_id, p.kind, p.actor_id
    from jsonb_to_recordset(public.get_profile_activity(viewer) -> 'items')
      as p(title text, goal_title text, task_id uuid, kind text, actor_id uuid)
  ) f
  where f.actor_id = (select ana from ids) and f.kind <> 'day'
    -- Cal's task, which ana finished.
    and f.task_id is distinct from (select party from ids);
  reset role;
  return r;
end $$;

select is(pg_temp.titles((select leo from ids)), 'Casa bonita,Regar las plantas', 'what leo sees before');

select pg_temp.act_as((select eve from ids));
select throws_ok($$select public.report_content('activity', pg_temp.act_id((select plants from ids)), 'spam')$$,
  '42501', null, 'a stranger cannot report an activity');
select throws_ok($$select public.report_content('photo', (select plants from ids), 'spam')$$,
  '42501', null, 'nor a photo');
select pg_temp.act_as((select leo from ids));
select throws_ok($$select public.report_content('activity', pg_temp.act_id((select secret from ids)), 'spam')$$,
  '42501', null, 'nobody can report, or confirm, a "No publicar" task');
select throws_ok($$select public.report_content('profile', (select leo from ids), 'spam')$$,
  '42501', null, 'nor themselves');
select throws_ok($$select public.report_content('profile', (select ana from ids), 'bored')$$,
  '23514', null, 'only the four reasons exist');
select throws_ok($$select * from private.reports$$, '42501', null, 'the app cannot read reports');
select throws_ok($$select * from private.open_reports$$, '42501', null, 'nor the review list');
select throws_ok($$select private.resolve_report(gen_random_uuid(), 'removed')$$, '42501', null, 'nor resolve them');

select lives_ok(
  $$select public.report_content('activity', pg_temp.act_id((select plants from ids)), 'other', '  Es mi casa  ')$$,
  'leo reports an activity');
select lives_ok(
  $$select public.report_content('activity', pg_temp.act_id((select plants from ids)), 'private', 'Es mi casa')$$,
  'and corrects himself');
reset role;
select is((select concat_ws('|', count(*), min(reason), min(note), min(seen_text)) from private.reports),
  '1|private|Es mi casa|Regar las plantas', 'one report, the newest words, the title he saw');
select is(pg_temp.titles((select leo from ids)), 'Casa bonita', 'it is gone for leo');
select is(pg_temp.titles((select cal from ids)), 'Casa bonita,Regar las plantas', 'not for cal');
select is(pg_temp.titles((select ana from ids)), 'Casa bonita,Cita,Regar las plantas', 'nor for ana');
select ok(not pg_temp.file((select leo from ids), (select plants from ids)), 'its photo is gone for leo');
select ok(pg_temp.file((select cal from ids), (select plants from ids)), 'not for cal');
select is(pg_temp.has((select mod from ids), 'system'), 1, 'the reviewer hears once');
select ok((select data::text || coalesce(actor_id::text, '') from public.notifications
           where user_id = (select mod from ids)) !~* 'ana|leo|plantas', 'without names or titles');
select is(pg_temp.has((select ana from ids), 'system'), 0, 'ana hears nothing');

update public.tasks set title = 'Otra cosa' where id = (select plants from ids);
select is((select seen_text from private.open_reports), 'Regar las plantas', 'renaming it does not hide it');

-- The photo of a shared task
select pg_temp.act_as((select leo from ids));
select lives_ok($$select public.report_content('photo', (select moving from ids), 'offensive')$$,
  'a shared photo can be reported');
select is((select count(*) from public.task_photos)::int, 0, 'and it is gone for leo');
select is((select count(*) from public.tasks where id = (select moving from ids))::int, 1,
  'but the task is still shared');
reset role;
select ok(pg_temp.file((select ana from ids), (select moving from ids)), 'ana still sees her photo');

-- Reviewing
select private.resolve_report((select id from private.open_reports where kind = 'activity'), 'removed');
select is(pg_temp.titles((select cal from ids)), 'Casa bonita', 'removed: gone for every friend');
select ok(not pg_temp.file((select cal from ids), (select plants from ids)), 'with its photo');
select is(pg_temp.titles((select ana from ids)), 'Casa bonita,Cita,Otra cosa', 'ana keeps it');
select ok(pg_temp.file((select ana from ids), (select plants from ids)), 'and her photo');
update public.tasks set status = 'pending' where id = (select plants from ids);
update public.tasks set status = 'completed' where id = (select plants from ids);
select is(pg_temp.titles((select cal from ids)), 'Casa bonita', 'checking it again does not bring it back');
select private.resolve_report((select id from private.open_reports where kind = 'photo'), 'dismissed');
select is((select count(*) from private.open_reports)::int, 0, 'nothing left to review');
select throws_ok($$select private.resolve_report((select id from private.reports limit 1), 'maybe')$$,
  'P0001', null, 'only two outcomes');

-- Reporting and blocking in one step
select pg_temp.act_as((select cal from ids));
select lives_ok($$select public.report_content('profile', (select ana from ids), 'spam', null, true)$$,
  'cal reports ana and blocks her');
reset role;
select is(pg_temp.sees((select cal from ids), (select ana from ids)), '', 'both happened');
select is((select seen_text from private.open_reports), 'ana · @ana', 'with the name he saw');

-- Limits and cleaning
insert into private.reports (reporter_id, reported_id, kind, target_id, reason)
select leo, ana, 'activity', gen_random_uuid(), 'spam' from ids, generate_series(1, 18);
select pg_temp.act_as((select leo from ids));
select throws_ok($$select public.report_content('profile', (select ana from ids), 'spam')$$,
  'KR001', null, 'at most 20 a day');
reset role;
update private.reports set resolved_at = now() - interval '91 days' where status <> 'open';
select private.run_reports_retention();
select is((select count(*) from private.reports where status <> 'open')::int, 0, 'closed ones go after 90 days');
select is((select count(*) from private.removed_content)::int, 1, 'what was removed stays removed');

delete from auth.users where id = (select cal from ids);
select is((select count(*) from private.open_reports where kind = 'profile' and reporter is null)::int, 1,
  'a report outlives who sent it');
delete from auth.users where id = (select ana from ids);
select is((select count(*) from private.reports)::int, 0, 'but not who it is about');
select is((select count(*) from public.blocks)::int, 0, 'and the blocks go with the accounts');

select * from finish();
rollback;
