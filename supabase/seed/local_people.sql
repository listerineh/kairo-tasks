-- People, tasks, goals and friends to see the whole app with data, on the
-- LOCAL database only. Run it with tool/seed_local.sh.
--
-- It deletes every @kairo.test account and builds them again around today, so
-- it can run as often as needed. It refuses to run where any other account
-- exists, so it cannot touch production.
--
-- Everyone signs in with the password `kairo-local`, which opens nothing outside your
-- machine. Start with vale@kairo.test.
--
--   vale   me: tasks for today, overdue, this week and someday; goals; a
--          6-day streak, so the first task completed today makes it 7
--   ana    friend who shares everything, with photos and a shared task
--   leo    friend who shares everything, with a reached goal
--   marta  friend with a 30-day streak
--   luis   friend who shares only how many
--   noa    friend who shares nothing
--   mateo  asked to be a friend
--   ines   a stranger, to try the search
--
-- Groups: Casa (mine, with ana as admin, leo and ines), Tesis (marta's) and an
-- invitation from ana to Coro.

begin;

do $$
begin
  if exists (select 1 from auth.users where email is null or email not like '%@kairo.test') then
    raise exception 'there are accounts that are not @kairo.test: this seed is only for a local database';
  end if;
end;
$$;

delete from auth.users where email like '%@kairo.test';

create temp table person on commit drop as
select format('00000000-0000-4000-a000-%s', lpad(n::text, 12, '0'))::uuid as id, *
from (values
  (1, 'vale', 'Valentina Ríos', 'counts', '#1E5B45'),
  (2, 'ana', 'Ana Torres', 'details', '#B4532A'),
  (3, 'leo', 'Leo Vega', 'details', '#3F6FA8'),
  (4, 'marta', 'Marta Ruiz', 'details', '#7A5AA6'),
  (5, 'luis', 'Luis Mora', 'counts', '#8A6D1F'),
  (6, 'noa', 'Noa Prieto', 'none', '#3E8A62'),
  (7, 'mateo', 'Mateo Gil', 'counts', '#6B8FA3'),
  (8, 'ines', 'Inés Cano', 'counts', '#A6455B')
) v (n, username, name, shares, color);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change,
  email_change_token_current, phone_change, phone_change_token,
  reauthentication_token)
select '00000000-0000-0000-0000-000000000000', id, 'authenticated', 'authenticated',
       username || '@kairo.test',
       extensions.crypt('kairo-local', extensions.gen_salt('bf')), now(),
       '{"provider":"email","providers":["email"]}',
       jsonb_build_object('username', username, 'display_name', name),
       now() - interval '60 days', now(), '', '', '', '', '', '', '', ''
from person;

insert into auth.identities (
  id, user_id, provider_id, identity_data, provider, created_at, updated_at)
select gen_random_uuid(), id, id::text,
       jsonb_build_object('sub', id, 'email', username || '@kairo.test', 'email_verified', true),
       'email', now(), now()
from person;

update public.profiles p
set activity_visibility = s.shares, calendar_visibility = 'public', color = s.color
from person s where s.id = p.id;

create function pg_temp.who(p_username text) returns uuid language sql as
$$ select id from person where username = p_username $$;

-- `p_days` from today at `p_time`, where the machine is.
create function pg_temp.at(p_days int, p_time time) returns timestamptz language sql as
$$ select (current_date + p_days + p_time)::timestamptz $$;

insert into public.friendships (requester_id, addressee_id, status)
select pg_temp.who(f), pg_temp.who('vale'), 'accepted'
from unnest(array['ana', 'leo', 'marta', 'luis', 'noa']) f;
insert into public.friendships (requester_id, addressee_id, status)
values (pg_temp.who('mateo'), pg_temp.who('vale'), 'pending');

-- Ana's own friends; I do not know Ines.
insert into public.friendships (requester_id, addressee_id, status)
select pg_temp.who(f), pg_temp.who('ana'), 'accepted'
from unnest(array['leo', 'marta', 'ines']) f;

-- Groups ----------------------------------------------------------------------------------

create temp table team on commit drop as
select format('00000000-0000-4000-c000-%s', lpad(n::text, 12, '0'))::uuid as id, *
from (values
  (1, 'Casa', 'sage', array['vale', 'ana', 'leo', 'ines']),
  (2, 'Tesis', 'blue', array['marta', 'vale', 'luis']),
  (3, 'Coro', 'iris', array['ana', 'leo', 'marta', 'ines'])
) v (n, name, tone, people);

insert into public.groups (id, name, tone) select id, name, tone from team;

-- The first one of each is in charge.
insert into public.group_members (group_id, user_id, role, joined_at)
select t.id, pg_temp.who(p.name),
       case when p.place = 1 then 'owner' when t.n = 1 and p.place = 2 then 'admin' else 'member' end,
       now() - interval '30 days' + p.place * interval '1 day'
from team t, unnest(t.people) with ordinality p (name, place);

insert into private.group_invites (group_id, user_id, invited_by)
select id, pg_temp.who('vale'), pg_temp.who('ana') from team where n = 3;

-- Goals -----------------------------------------------------------------------------------

create temp table goal on commit drop as
select format('00000000-0000-4000-b000-%s', lpad(n::text, 12, '0'))::uuid as id, *
from (values
  (1, 'vale', 'Mudarme en marzo', 'Piso nuevo, sin prisas.', 'blue', 60, null::int),
  (2, 'vale', 'Leer 6 libros', null, 'iris', 150, null),
  (3, 'vale', 'Ordenar las finanzas', null, 'sand', null, -4),
  (4, 'ana', 'Casa bonita', null, 'sage', 30, null),
  (5, 'leo', 'Correr 5K', null, 'clay', null, -1)
) v (n, owner, title, description, tone, due, done);

-- Finished below, after their tasks.
insert into public.goals (id, owner_id, title, description, tone, due_date)
select id, pg_temp.who(owner), title, description, tone, current_date + due from goal;

-- Tasks -----------------------------------------------------------------------------------

-- Mine, still to do.
insert into public.tasks
  (owner_id, title, description, priority, status, start_date, due_date, goal_id)
select pg_temp.who('vale'), v.title, v.description, v.priority, v.status,
       v.starts, v.due, (select id from goal where n = v.goal)
from (values
  ('Enviar el informe trimestral', 'Ventas, gastos y próximos pasos.', 'urgent', 'in_progress',
     pg_temp.at(0, '09:00'), pg_temp.at(0, '11:00'), null::int),
  ('Pedir cajas para la mudanza', null, 'high', 'pending', null, pg_temp.at(0, '17:00'), 1),
  ('Sacar a pasear a Lola', null, 'medium', 'pending', pg_temp.at(0, '19:00'), pg_temp.at(0, '19:30'), null),
  ('Leer 20 páginas', null, 'low', 'pending', null, pg_temp.at(0, '22:00'), 2),
  ('Renovar el carnet', 'Llevar foto y el formulario.', 'high', 'pending', null, pg_temp.at(-2, '12:00'), null),
  ('Cita con la doctora', null, 'high', 'pending', pg_temp.at(1, '10:00'), pg_temp.at(1, '10:45'), null),
  ('Comprar regalo para mamá', null, 'medium', 'pending', null, pg_temp.at(2, '18:00'), null),
  ('Cambiar el contrato de luz', null, 'medium', 'pending', null, pg_temp.at(3, '13:00'), 1),
  ('Cena con el equipo', null, 'low', 'pending', pg_temp.at(5, '20:30'), pg_temp.at(5, '23:00'), null),
  ('Aprender a hacer pan', null, 'low', 'pending', null, null, null),
  ('Organizar fotos del viaje', null, 'low', 'pending', null, null, null),
  ('Arreglar la bicicleta', 'Frenos y rueda trasera.', 'medium', 'pending', null, null, null)
) v (title, description, priority, status, starts, due, goal);

-- Completed, by everyone. None of mine is from today.
create temp table done on commit drop as
select format('00000000-0000-4000-9000-%s', lpad(n::text, 12, '0'))::uuid as id, *
from (values
  (1, 'vale', 'Visitar tres pisos', -6, '18:20'::time, 1, true),
  (2, 'vale', 'Firmar el contrato', -5, '12:05', 1, true),
  (3, 'vale', 'Terminar «El infinito en un junco»', -4, '22:40', 2, true),
  (4, 'vale', 'Abrir la cuenta de ahorro', -4, '10:15', 3, true),
  (5, 'vale', 'Revisar las suscripciones', -3, '19:30', 3, true),
  (6, 'vale', 'Llamar al dentista', -2, '09:12', null, false),
  (7, 'vale', 'Hacer inventario de muebles', -1, '17:45', 1, true),
  (8, 'vale', 'Regar las plantas', -1, '08:30', null, true),
  (11, 'ana', 'Trasplantar la monstera', 0, '00:20', 4, true),
  (12, 'ana', 'Pintar el pasillo', -1, '19:10', 4, true),
  (13, 'ana', 'Ordenar el escritorio', -2, '11:25', 4, true),
  (14, 'ana', 'Cita privada', -1, '16:00', null, false),
  (21, 'leo', 'Entrenar con series', -3, '07:40', 5, true),
  (22, 'leo', 'Correr 5 km sin parar', -1, '08:05', 5, true),
  (23, 'leo', 'Preparar la comida de la semana', 0, '00:10', null, true),
  (31, 'marta', 'Estudiar francés', 0, '00:15', null, true),
  (32, 'marta', 'Entregar el capítulo 3', -2, '20:50', null, true),
  (41, 'luis', 'Pagar el alquiler', 0, '00:05', null, true),
  (42, 'luis', 'Ir al banco', -1, '10:30', null, true),
  (43, 'luis', 'Arreglar la ducha', -1, '12:10', null, true),
  (44, 'luis', 'Llamar a su hermana', -1, '21:00', null, true),
  (51, 'noa', 'Algo que nadie ve', -1, '13:00', null, true)
) v (n, owner, title, day, at, goal, published);

insert into public.tasks
  (id, owner_id, title, status, due_date, completed_at, completed_day, goal_id, published)
select d.id, pg_temp.who(d.owner), d.title, 'completed', pg_temp.at(d.day, d.at),
       -- Never in the future, whatever the hour is.
       least(pg_temp.at(d.day, d.at), now()), current_date + d.day,
       (select g.id from goal g where g.n = d.goal), d.published
from done d
order by d.day, d.at;

update public.goals g
set completed_at = pg_temp.at(s.done, '19:45'), completed_day = current_date + s.done
from goal s where s.id = g.id and s.done is not null;

-- Photos of Ana's tasks. tool/seed_local.sh uploads the files.
insert into public.task_photos
  (id, task_id, owner_id, path, thumb_path, width, height, taken_at)
select d.id, d.id, pg_temp.who('ana'),
       format('%s/%s/%s.jpg', pg_temp.who('ana'), d.id, d.id),
       format('%s/%s/%s_thumb.jpg', pg_temp.who('ana'), d.id, d.id),
       1200, 900, t.completed_at
from done d join public.tasks t on t.id = d.id
where d.n in (11, 13);

-- Doing together ---------------------------------------------------------------------------

insert into public.tasks (id, owner_id, title, description, priority, due_date) values
  ('00000000-0000-4000-9000-000000000061', pg_temp.who('ana'), 'Mudanza del sábado',
   'Cajas, cinta y la furgoneta a las 9.', 'high', pg_temp.at(4, '09:00')),
  ('00000000-0000-4000-9000-000000000062', pg_temp.who('vale'), 'Comprar entradas del concierto',
   null, 'medium', pg_temp.at(1, '20:00'));
insert into public.shared_tasks (task_id, shared_with_id, shared_by_id) values
  ('00000000-0000-4000-9000-000000000061', pg_temp.who('vale'), pg_temp.who('ana')),
  ('00000000-0000-4000-9000-000000000062', pg_temp.who('leo'), pg_temp.who('vale'));
insert into public.nudges (sender_id, recipient_id, task_id) values
  (pg_temp.who('ana'), pg_temp.who('vale'), '00000000-0000-4000-9000-000000000061');

-- Streaks ------------------------------------------------------------------------------------

-- Mine: a best of 15 days, a gap, and 6 that end yesterday.
insert into public.streak_days (user_id, day)
select pg_temp.who('vale'), current_date - n
from generate_series(1, 25) n where n <= 6 or n >= 11;
insert into public.streak_days (user_id, day)
select pg_temp.who('marta'), current_date - n from generate_series(0, 29) n;
insert into public.streak_days (user_id, day)
select pg_temp.who('ana'), current_date - n from generate_series(0, 2) n;

-- Reactions ----------------------------------------------------------------------------------

-- On Ana's photo: two friends of mine and one person I do not know.
insert into public.activity_reactions (user_id, activity_id, actor_id, day, kind, created_at)
select pg_temp.who(r.name), a.id, a.actor_id, a.day, r.kind, now() - r.ago
from (values
  ('leo', 'cheer', interval '9 minutes'),
  ('marta', 'paw', interval '5 minutes'),
  ('ines', 'love', interval '2 minutes')
) r (name, kind, ago)
join public.activities a on a.task_id = '00000000-0000-4000-9000-000000000011';
-- On my last day, which also puts them in my inbox.
insert into public.activity_reactions (user_id, actor_id, day, kind)
select pg_temp.who(r.name), d.user_id, d.day, r.kind
from (values ('ana', 'power'), ('leo', 'rest')) r (name, kind)
join lateral (select user_id, day from public.activity_days
  where user_id = pg_temp.who('vale') order by day desc limit 1) d on true;

commit;

-- What was built, to compare with the list above.
select p.username,
       (select count(*) from public.tasks t where t.owner_id = p.id) as tasks,
       (select count(*) from public.goals g where g.owner_id = p.id) as goals,
       (select count(*) from public.activities a where a.actor_id = p.id) as activities,
       (select count(*) from public.streak_days s where s.user_id = p.id) as streak_days
from public.profiles p order by p.id;
