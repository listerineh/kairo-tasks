-- Reactions: who may leave one, what each viewer learns, and how the author
-- hears about it (docs/specs/groups-goals/SPEC-reactions.md).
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

-- ana: the author. leo and kim: her friends, and friends with each other.
-- sam: her friend, who knows nobody else. eve: a stranger.
create temp table ids as
select pg_temp.new_user('ana') as ana, pg_temp.new_user('leo') as leo,
       pg_temp.new_user('sam') as sam, pg_temp.new_user('kim') as kim,
       pg_temp.new_user('eve') as eve;
grant select on ids to authenticated, anon;
insert into public.friendships (requester_id, addressee_id, status)
select ana, leo, 'accepted' from ids
union all select sam, ana, 'accepted' from ids
union all select kim, ana, 'accepted' from ids
union all select leo, kim, 'accepted' from ids;
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);

create function pg_temp.uid(who text) returns uuid language sql as
$$ select value::uuid from ids, jsonb_each_text(to_jsonb(ids)) where key = who $$;
-- A card of ana's by its title, and its id.
create function pg_temp.card(name text) returns uuid language sql security definer as $$
  select a.id from public.activities a
  left join public.tasks t on t.id = a.task_id
  left join public.goals g on g.id = a.goal_id
  where coalesce(t.title, g.title) = name
$$;
create function pg_temp.react(who text, kind text, name text) returns void
language plpgsql as $$
declare card uuid := pg_temp.card(name);
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  perform public.set_reaction(kind, card);
  reset role;
end $$;
create function pg_temp.undo(who text, name text) returns void
language plpgsql as $$
declare card uuid := pg_temp.card(name);
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  perform public.remove_reaction(card);
  reset role;
end $$;
-- `mine | others, name, kinds`, as the Muro gets it.
create function pg_temp.seen(who text, name text) returns text
language plpgsql as $$
declare r text; card uuid := pg_temp.card(name);
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  select concat_ws(' | ', coalesce(f.my_reaction, '-'),
    concat_ws(', ', f.reactions ->> 'others', coalesce(f.reactions ->> 'name', '?'),
      (select string_agg(k, '+') from jsonb_array_elements_text(f.reactions -> 'kinds') k)))
  into r from public.get_feed() f where f.id = card;
  reset role;
  return r;
end $$;
create function pg_temp.status(name text, value text, day date default null) returns void
language plpgsql as $$
begin
  perform pg_temp.act_as(pg_temp.uid('ana'));
  update public.tasks t set status = value,
    completed_at = case when value = 'completed' and day is not null
      then day + time '12:00' end,
    completed_day = case when value = 'completed' then day end
  where t.title = name;
  reset role;
end $$;
-- The unread lines of ana's inbox about reactions: who, how many, about what.
create function pg_temp.inbox() returns text language sql as $$
  select string_agg(concat_ws(' ', p.username, n.data ->> 'count', n.data ->> 'about',
    n.data ->> 'task_title', n.data ->> 'days'), '; ' order by n.data ->> 'about', n.data ->> 'task_title')
  from public.notifications n left join public.profiles p on p.id = n.actor_id
  where n.type = 'reaction' and n.read_at is null and n.user_id = pg_temp.uid('ana')
$$;
create function pg_temp.queued() returns int language sql as $$
  select count(*)::int from pgmq.q_push q
  join public.notifications n on n.id::text = q.message ->> 'notification_id'
  where n.type = 'reaction'
$$;

select pg_temp.act_as(ana) from ids;
insert into public.tasks (owner_id, title, status) select ana, x, 'completed'
from ids, unnest(array['Uno', 'Dos', 'Tres']) x;
insert into public.tasks (owner_id, title, status, published)
select ana, 'Secreta', 'completed', false from ids;
insert into public.goals (owner_id, title, completed_at) select ana, 'Casa', now() from ids;
reset role;

-- Who may react ----------------------------------------------------------------

select lives_ok($$select pg_temp.react('leo', 'paw', 'Uno')$$, 'a friend reacts');
select is(pg_temp.seen('leo', 'Uno'), 'paw | ?', 'and sees their own');
select pg_temp.react('leo', 'love', 'Uno');
select is((select count(*) || ' ' || min(kind) from public.activity_reactions),
  '1 love', 'choosing another one replaces it');
select lives_ok($$select pg_temp.react('leo', 'cheer', 'Casa')$$, 'to a goal too');
select throws_ok($$select pg_temp.react('leo', 'angry', 'Uno')$$, '23514', null,
  'only the five');
reset role;
select throws_ok($$select pg_temp.react('ana', 'paw', 'Uno')$$, 'KR002', null, 'not to my own');
reset role;
select throws_ok($$select pg_temp.react('eve', 'paw', 'Uno')$$, 'KR002', null, 'not a stranger');
reset role;
select throws_ok($$select pg_temp.react('leo', 'paw', 'Secreta')$$, 'KR002', null,
  'not to what is not published');
reset role;
select pg_temp.act_as(leo) from ids;
select throws_ok($$select public.set_reaction('paw', gen_random_uuid())$$, 'KR002', null,
  'not to nothing');
select throws_ok($$select public.set_reaction('paw')$$, 'KR002', null, 'nor without a card');
select throws_ok($$select * from public.activity_reactions$$, '42501', null,
  'nobody reads the table');
select throws_ok(
  $$insert into public.activity_reactions (user_id, actor_id, day, kind)
    select eve, ana, current_date, 'paw' from ids$$, '42501', null, 'nor writes on it');
select throws_ok($$select private.card_reactions(ana, null, ana, current_date) from ids$$,
  '42501', null, 'nor asks as someone else');
reset role;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
set local role anon;
select throws_ok($$select public.set_reaction('paw')$$, '42501', null, 'not without an account');
select throws_ok($$select public.remove_reaction()$$, '42501', null, 'nor removes');
select throws_ok($$select public.get_reactions()$$, '42501', null, 'nor asks who');
select throws_ok($$select * from public.get_feed()$$, '42501', null, 'nor reads the Muro');
reset role;

-- Who sees what ----------------------------------------------------------------

update public.activity_reactions set created_at = now() - interval '3 minutes';
select pg_temp.react('kim', 'paw', 'Uno');
update public.activity_reactions set created_at = now() - interval '2 minutes'
where user_id = (select kim from ids);
select pg_temp.react('sam', 'paw', 'Uno');
select is(pg_temp.seen('leo', 'Uno'), 'love | 2, kim, paw', 'the name of a friend, the rest as a number');
select is(pg_temp.seen('sam', 'Uno'), 'paw | 2, ?, love+paw', 'nobody I know: no name');
select is(pg_temp.seen('ana', 'Uno'), '- | 3, sam, paw+love', 'the author sees names, most used first');

create function pg_temp.who(viewer text, name text) returns text
language plpgsql as $$
declare r jsonb; card uuid := pg_temp.card(name);
begin
  perform pg_temp.act_as(pg_temp.uid(viewer));
  r := public.get_reactions(card);
  reset role;
  return concat((select string_agg(concat(p ->> 'username', ' ', p ->> 'kind'), ', ')
                 from jsonb_array_elements(r -> 'people') p), ' +', r ->> 'more');
end $$;
select is(pg_temp.who('ana', 'Uno'), 'sam paw, kim paw, leo love +0', 'the author: everyone');
select is(pg_temp.who('sam', 'Uno'), 'sam paw +2', 'a reader: only who they know');
select is(pg_temp.who('leo', 'Uno'), 'kim paw, leo love +1', 'and how many more');
select throws_ok($$select pg_temp.who('eve', 'Uno')$$, 'KR002', null, 'a stranger: nothing');
reset role;

-- No id of a person the reader does not know, anywhere.
select pg_temp.act_as(sam) from ids;
select ok(not exists (select 1 from public.get_feed() f, ids
  where f.reactions::text like '%' || ids.leo || '%'
     or f.reactions::text like '%leo%' or f.reactions::text like '%kim%')
  and public.get_reactions(pg_temp.card('Uno'))::text not like '%leo%',
  'neither names nor ids of strangers are sent');
reset role;

-- What they belong to -----------------------------------------------------------

select pg_temp.status('Uno', 'pending');
select is(pg_temp.seen('leo', 'Uno'), null, 'unchecked: the card goes');
select pg_temp.status('Uno', 'completed');
select is(pg_temp.seen('leo', 'Uno'), 'love | 2, kim, paw', 'checked the same day: it returns with them');
select pg_temp.status('Uno', 'pending');
select pg_temp.status('Uno', 'completed', current_date - 3);
select is(pg_temp.seen('leo', 'Uno'), '- | ?', 'on another day it starts from zero');

select pg_temp.react('sam', 'paw', 'Dos');
select pg_temp.react('kim', 'rest', 'Dos');
delete from public.friendships f using ids where f.requester_id = ids.sam;
select is(pg_temp.seen('ana', 'Dos'), '- | 1, kim, rest', 'a former friend stops counting');
insert into public.friendships (requester_id, addressee_id, status)
select sam, ana, 'accepted' from ids;
select pg_temp.act_as(kim) from ids;
select public.block_person((select sam from ids));
reset role;
select is(pg_temp.seen('kim', 'Dos'), 'rest | ?', 'who I blocked is not even counted');
select is(pg_temp.seen('sam', 'Dos'), 'paw | ?', 'nor who blocked me');
select is(pg_temp.seen('ana', 'Dos'), '- | 2, ' || case when (select kim < sam from ids)
  then 'kim' else 'sam' end || ', paw+rest', 'the author still has both');
select pg_temp.act_as(ana) from ids;
select public.block_person((select sam from ids));
reset role;
select is((select count(*) from public.activity_reactions r, ids where r.user_id = ids.sam)::int, 0,
  'a block deletes what was between both');
select throws_ok($$select pg_temp.react('sam', 'paw', 'Dos')$$, 'KR002', null, 'and no more can be left');
reset role;
delete from public.blocks;
insert into public.friendships (requester_id, addressee_id, status)
select sam, ana, 'accepted' from ids;
select pg_temp.undo('kim', 'Dos');
select is(pg_temp.seen('kim', 'Dos'), '- | ?', 'mine goes when I take it back');

-- A day -------------------------------------------------------------------------

update public.profiles set activity_visibility = 'counts' where id = (select ana from ids);
create function pg_temp.react_day(who text, kind text, day date) returns void
language plpgsql as $$
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  perform public.set_reaction(kind, p_actor => pg_temp.uid('ana'), p_day => day);
  reset role;
end $$;
grant execute on function pg_temp.uid(text) to authenticated;
create function pg_temp.seen_days(who text) returns text
language plpgsql as $$
declare r text;
begin
  perform pg_temp.act_as(pg_temp.uid(who));
  select string_agg(concat_ws(' ', f.kind, coalesce(f.my_reaction, '-'), f.reactions ->> 'others'),
    ', ' order by f.day desc)
  into r from public.get_feed() f where f.actor_id = pg_temp.uid('ana');
  reset role;
  return r;
end $$;
create temp table today as select max(day) as day from public.activity_days
  where user_id = (select ana from ids);
select lives_ok($$select pg_temp.react_day('leo', 'power', day) from today$$, 'to a day too');
select pg_temp.react_day('kim', 'paw', day) from today;
select is(pg_temp.seen_days('leo'), 'day power 1, day -', 'only to that day');
select throws_ok($$select pg_temp.react_day('leo', 'paw', day - 20) from today$$, 'KR002', null,
  'not to a day without a card');
reset role;
select throws_ok($$select pg_temp.react_day('eve', 'paw', day) from today$$, 'KR002', null,
  'nor a stranger');
reset role;
select throws_ok($$select pg_temp.react('leo', 'paw', 'Dos')$$, 'KR002', null,
  'nor to a task that is now only a number');
reset role;
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);
select is(pg_temp.seen('leo', 'Dos'), '- | ?', 'they never move to its tasks');
update public.profiles set activity_visibility = 'none' where id = (select ana from ids);
select throws_ok($$select pg_temp.react_day('leo', 'paw', day) from today$$, 'KR002', null,
  'nor when nothing is shared');
reset role;
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);

-- The author hears --------------------------------------------------------------

delete from public.activity_reactions;
delete from public.notifications;
delete from private.reaction_pushes;
delete from pgmq.q_push;
select pg_temp.act_as(ana) from ids;
select public.register_push_device('ana-phone', 'ios', 'es', 'UTC', '2.16.0');
insert into public.notification_preferences (user_id, quiet_hours) select ana, false from ids;
reset role;

select pg_temp.react('leo', 'paw', 'Dos');
select is(pg_temp.inbox(), 'leo 1 task Dos', 'one line, with the task');
select is(pg_temp.queued(), 1, 'and one push');
select is((select extract(epoch from vt - enqueued_at)::int from pgmq.q_push), 120,
  'in two minutes');
select pg_temp.react('leo', 'love', 'Dos');
select is(pg_temp.inbox(), 'leo 1 task Dos', 'changing it tells nothing new');
update public.activity_reactions set created_at = created_at - interval '1 second';
update public.notifications set data = data || jsonb_build_object('since', now() - interval '1 second');
select pg_temp.react('kim', 'paw', 'Dos');
select is(pg_temp.inbox(), 'kim 2 task Dos', 'the next person joins the line');
select pg_temp.react('sam', 'paw', 'Tres');
select is(pg_temp.inbox(), 'kim 2 task Dos; sam 1 task Tres', 'another card, another line');
select is(pg_temp.queued(), 1, 'but no other push in the hour');
select pg_temp.undo('kim', 'Dos');
select is(pg_temp.inbox(), 'leo 1 task Dos; sam 1 task Tres', 'taking it back takes the name back');
select pg_temp.undo('leo', 'Dos');
select is(pg_temp.inbox(), 'sam 1 task Tres', 'without any, no line');
select is((select count(*) from public.push_batch(50, 0) b where b.notification is not null)::int, 0,
  'and its push says nothing');
select pg_temp.react('leo', 'paw', 'Dos');
select is(pg_temp.queued(), 1, 'what was never sent does not use up the hour');
update private.reaction_pushes set due_at = now() - interval '59 minutes';
select pg_temp.react('leo', 'paw', 'Tres');
select is(pg_temp.queued(), 1, '59 minutes later, still none');
update private.reaction_pushes set due_at = now() - interval '61 minutes';
select pg_temp.react('leo', 'paw', 'Casa');
select is(pg_temp.queued(), 2, 'after an hour, another');
select is(pg_temp.inbox() like '%leo 1 goal Casa%', true, 'a goal by its name');

-- Read: the next ones start a new line.
update public.notifications set read_at = now(), data = data || jsonb_build_object('since', now() - interval '1 day');
update public.activity_reactions set created_at = now() - interval '1 hour';
select pg_temp.react('kim', 'paw', 'Dos');
select is(pg_temp.inbox(), 'kim 1 task Dos', 'once read, only who came after');

-- A streak and a day.
insert into public.streak_days (user_id, day)
select ana, (now() at time zone 'utc')::date - n from ids, generate_series(6, 0, -1) n;
update public.notifications set read_at = now();
create temp table streak as select id from public.activities where kind = 'streak';
grant select on streak, today to authenticated;
select pg_temp.act_as(leo) from ids;
select public.set_reaction('paw', id) from streak;
reset role;
select is(pg_temp.inbox(), 'leo 1 streak 7', 'a streak, with its days');
update public.profiles set activity_visibility = 'counts' where id = (select ana from ids);
update public.notifications set read_at = now();
select pg_temp.react_day('leo', 'paw', day) from today;
select is(pg_temp.inbox(), 'leo 1 day', 'a day, without naming its tasks');

-- What she chose.
update public.profiles set activity_visibility = 'details' where id = (select ana from ids);
delete from public.activity_reactions;
delete from public.notifications;
delete from private.reaction_pushes;
delete from pgmq.q_push;
update public.notification_preferences set social = 'in_app';
select pg_temp.react('leo', 'paw', 'Dos');
select is(pg_temp.inbox() || ' ' || pg_temp.queued(), 'leo 1 task Dos 0', 'only inside the app: no push');
update public.notification_preferences set social = 'none';
select pg_temp.react('leo', 'paw', 'Tres');
select is(pg_temp.inbox(), 'leo 1 task Dos', 'nothing: nothing');
update public.notification_preferences set social = 'all', quiet_hours = true,
  quiet_start = (now() at time zone 'utc')::time - interval '1 hour',
  quiet_end = (now() at time zone 'utc')::time + interval '1 hour';
select pg_temp.react('leo', 'paw', 'Casa');
select ok((select extract(epoch from vt - enqueued_at) between 3595 and 3605 from pgmq.q_push),
  'in quiet hours it waits for them to end');

-- Someone blocked leaves the line to the others.
select pg_temp.react('kim', 'paw', 'Dos');
select pg_temp.act_as(ana) from ids;
select public.block_person((select kim from ids));
reset role;
select is(pg_temp.inbox() like '%leo 1 task Dos%' and pg_temp.inbox() not like '%kim%', true,
  'a block takes the name and keeps the line');

-- A failure to tell never stops the reaction.
alter table public.notifications add constraint broken check (type <> 'reaction') not valid;
delete from public.activity_reactions;
select lives_ok($$select pg_temp.react('leo', 'paw', 'Dos')$$, 'it is saved even when nobody can be told');
select is((select count(*) from public.activity_reactions)::int, 1, 'and there it is');
alter table public.notifications drop constraint broken;

-- Going away ---------------------------------------------------------------------

select lives_ok($$delete from public.tasks where title = 'Dos'$$, 'deleting the task');
select is((select count(*) from public.activity_reactions)::int, 0, 'deletes them');
select pg_temp.react('leo', 'paw', 'Tres');
select lives_ok($$delete from auth.users where id = (select leo from ids)$$, 'so does their account');
select is((select count(*) from public.activity_reactions)::int, 0, 'whoever left them');

select * from finish();
rollback;
