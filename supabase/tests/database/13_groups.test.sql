-- Groups, from every role and from outside (docs/specs/groups-goals/SPEC-groups.md).
begin;
create extension if not exists pgtap with schema extensions;
select * from no_plan();

create function pg_temp.new_user(name text) returns uuid
language plpgsql as $$
declare uid uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data)
  values (uid, name || '@test.local', 'authenticated', 'authenticated',
          jsonb_build_object('username', name, 'display_name', initcap(name)));
  return uid;
end $$;

create function pg_temp.act_as(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

-- Runs one statement with the app's own role: its answer, or its error code.
create function pg_temp.try(who uuid, sql text) returns text
language plpgsql as $$
declare r text;
begin
  perform pg_temp.act_as(who);
  begin
    execute sql into r;
  exception when others then
    r := 'error ' || sqlstate;
  end;
  reset role;
  return r;
end $$;

-- ana owns; bea is an admin; cam and dan are members; eve is a stranger;
-- fay is ana's friend; gil a stranger with the link.
create temp table ids as
select pg_temp.new_user('ana') as ana, pg_temp.new_user('bea') as bea,
       pg_temp.new_user('cam') as cam, pg_temp.new_user('dan') as dan,
       pg_temp.new_user('eve') as eve, pg_temp.new_user('fay') as fay,
       pg_temp.new_user('gil') as gil, null::uuid as casa;
insert into public.friendships (requester_id, addressee_id, status)
select ana, fay, 'accepted' from ids union all select bea, fay, 'accepted' from ids
union all select ana, bea, 'accepted' from ids;

create function pg_temp.me(name text) returns uuid language sql as
$$ select (to_jsonb(ids) ->> name)::uuid from ids $$;
create function pg_temp.code() returns text language sql security definer as
$$ select code from private.group_links where group_id = (select casa from ids) $$;
-- The names in the group, as `who` gets them.
create function pg_temp.people(who text) returns text language sql as $$
  select string_agg(coalesce(m ->> 'username', 'blocked') || ':' || left(m ->> 'role', 1), ' ' order by n)
  from jsonb_array_elements(pg_temp.try(pg_temp.me(who),
    format('select public.get_group(%L)', (select casa from ids)))::jsonb -> 'members')
    with ordinality x (m, n)
$$;
create function pg_temp.call(who text, fn text, args text default '') returns text language sql as $$
  select pg_temp.try(pg_temp.me(who), format('select public.%s(%L%s)', fn, (select casa from ids), args))
$$;
create function pg_temp.arg(name text) returns text language sql as
$$ select format(', %L', pg_temp.me(name)) $$;

-- Creating ----------------------------------------------------------------------------------

update ids set casa = pg_temp.try(ana, $q$select public.create_group('  Casa ', 'blue')$q$)::uuid;
select is((select name || ' ' || tone from public.groups where id = pg_temp.me('casa')), 'Casa blue', 'a group keeps its name, trimmed');
select is(pg_temp.people('ana'), 'ana:o', 'whoever creates it owns it');
select is(pg_temp.try(pg_temp.me('ana'), $q$select public.create_group('   ', 'blue')$q$), 'error 23514', 'a blank name is refused');
select is(pg_temp.try(pg_temp.me('ana'), format($q$select public.create_group(%L, 'blue')$q$, repeat('a', 41))), 'error 23514', 'so is a long one');
select is(pg_temp.try(pg_temp.me('ana'), $q$select public.create_group('Casa', 'red')$q$), 'error 23514', 'and a tone that does not exist');

-- Links ---------------------------------------------------------------------------------------

select matches(pg_temp.call('ana', 'share_group')::jsonb ->> 'code', '^[0-9a-f]{32}$', 'the code has 128 random bits');
select is(pg_temp.call('ana', 'share_group')::jsonb ->> 'code', pg_temp.code(), 'asking again gives the same link');
select ok((select expires_at between now() + interval '6 days 23 hours' and now() + interval '7 days 1 minute' from private.group_links), 'it works for 7 days');

create function pg_temp.preview(who text, code text) returns jsonb language sql as
$$ select pg_temp.try(pg_temp.me(who), format('select public.preview_group(%L)', code))::jsonb $$;
create function pg_temp.join(who text, code text) returns text language sql as
$$ select pg_temp.try(pg_temp.me(who), format('select public.join_group(%L)', code)) $$;

select is(pg_temp.preview('fay', pg_temp.code()),
  '{"id": null, "name": "Casa", "tone": "blue", "people": 1, "friends": ["Ana"]}'::jsonb,
  'the preview says which group it is and which friends are in it');
select is(pg_temp.preview('eve', pg_temp.code()) -> 'friends', '[]'::jsonb, 'and names nobody else');
select is(pg_temp.join('bea', pg_temp.code()), pg_temp.me('casa')::text, 'joining gives the group');
select pg_temp.join('cam', pg_temp.code());
select pg_temp.join('dan', pg_temp.code());
select pg_temp.join('dan', pg_temp.code());
select is(pg_temp.people('dan'), 'ana:o bea:m cam:m dan:m', 'joining twice changes nothing');
select is(pg_temp.preview('cam', pg_temp.code()) ->> 'id', pg_temp.me('casa')::text, 'a member gets the way to the group');
select is((select count(*)::int from public.notifications where type = 'group_joined' and user_id = pg_temp.me('ana')), 3, 'the owner hears about each one');
select is((select count(*)::int from public.notifications where type = 'group_joined' and user_id <> pg_temp.me('ana')), 0, 'the members do not');

select is(pg_temp.preview('eve', 'made-up'), null, 'a made-up link says nothing');
select is(pg_temp.join('eve', 'made-up'), 'error KR005', 'and does not let anyone in');
update private.group_links set expires_at = now() - interval '1 second';
select is(pg_temp.preview('eve', pg_temp.code()), null, 'an expired one neither');
select is(pg_temp.join('eve', pg_temp.code()), 'error KR005', 'nor lets in');
create temp table old_link as select pg_temp.code() as code;
select pg_temp.call('ana', 'share_group');
select isnt(pg_temp.code(), (select code from old_link), 'sharing an expired link makes another');
update old_link set code = pg_temp.code();
select pg_temp.call('ana', 'share_group', ', true');
select is(pg_temp.join('eve', (select code from old_link)), 'error KR005', 'a changed link stops working at once');

-- Roles ---------------------------------------------------------------------------------------

select pg_temp.call('ana', 'set_group_role', pg_temp.arg('bea') || $q$, 'admin'$q$);
select is(pg_temp.people('cam'), 'ana:o bea:a cam:m dan:m', 'the owner names an admin');

create function pg_temp.all_of(who text) returns text language sql as $$
  select string_agg(r, ' ') from (values
    (pg_temp.call(who, 'edit_group', $q$, 'Casa', 'blue'$q$)),
    (pg_temp.call(who, 'share_group')::text),
    (pg_temp.call(who, 'invite_to_group', pg_temp.arg('fay'))),
    (pg_temp.call(who, 'remove_from_group', pg_temp.arg('dan'))),
    (pg_temp.call(who, 'set_group_role', pg_temp.arg('dan') || $q$, 'admin'$q$)),
    (pg_temp.call(who, 'delete_group'))) v (r)
$$;
select is(pg_temp.all_of('cam'), repeat('error 42501 ', 5) || 'error 42501', 'a member manages nothing');
select is(pg_temp.all_of('eve'), repeat('error 42501 ', 5) || 'error 42501', 'nor does a stranger');
select is(pg_temp.call('bea', 'edit_group', $q$, 'Hogar', 'sand'$q$), null, 'an admin changes the name');
select is(pg_temp.call('bea', 'set_group_role', pg_temp.arg('dan') || $q$, 'admin'$q$), 'error 42501', 'but names nobody');
select is(pg_temp.call('bea', 'delete_group'), 'error 42501', 'and does not delete the group');
select is(pg_temp.call('bea', 'remove_from_group', pg_temp.arg('ana')), 'error 42501', 'nor removes the owner');
select is(pg_temp.call('ana', 'remove_from_group', pg_temp.arg('ana')), 'error 42501', 'the owner leaves, and is not removed');
select is(pg_temp.call('ana', 'set_group_role', pg_temp.arg('ana') || $q$, 'member'$q$), 'error 42501', 'nor stops being the owner alone');

select is(pg_temp.call('eve', 'get_group'), null, 'a stranger gets nothing of a group');
select is(pg_temp.try(pg_temp.me('eve'), format('select public.get_group(%L)', gen_random_uuid())), null, 'the same as of one that does not exist');
select is(pg_temp.try(pg_temp.me('eve'), 'select public.get_groups()')::jsonb, '{"groups": [], "invites": []}'::jsonb, 'and has no groups');
select is(pg_temp.try(pg_temp.me('ana'), 'select count(*) from public.groups'), 'error 42501', 'the app does not read the groups table');
select is(pg_temp.try(pg_temp.me('ana'), 'select count(*) from public.group_members'), 'error 42501', 'nor the members table');
select is(pg_temp.try(pg_temp.me('ana'), 'select count(*) from private.group_links'), 'error 42501', 'nor the links');
select ok(not (pg_temp.call('cam', 'get_group')::jsonb ?| array['invited', 'heir']), 'a member is not told who was invited');

-- Invitations -----------------------------------------------------------------------------------

select is(pg_temp.call('bea', 'invite_to_group', pg_temp.arg('eve')), 'error 42501', 'only a friend can be invited');
select pg_temp.call('bea', 'invite_to_group', pg_temp.arg('fay'));
select pg_temp.call('ana', 'invite_to_group', pg_temp.arg('fay'));
select is((select count(*)::int from public.notifications where user_id = pg_temp.me('fay') and type = 'group_invite'), 1, 'two invitations are one');
select is(pg_temp.try(pg_temp.me('fay'), 'select public.get_groups()')::jsonb #>> '{invites,0,invited_by}', 'Bea', 'it says who invites');
select is(pg_temp.call('fay', 'get_group'), null, 'an invitation does not open the group');
select is(pg_temp.call('bea', 'get_group')::jsonb -> 'invited', to_jsonb(array[pg_temp.me('fay')]), 'an admin sees who was invited');
select pg_temp.call('fay', 'answer_group_invite', ', false');
select is((select count(*)::int from public.notifications where user_id = pg_temp.me('fay')), 0, 'a no takes the notice away');
select pg_temp.call('ana', 'invite_to_group', pg_temp.arg('fay'));
select is((select count(*)::int from public.notifications where user_id = pg_temp.me('fay')), 0, 'and nobody insists');
select is(pg_temp.call('ana', 'get_group')::jsonb -> 'invited', to_jsonb(array[pg_temp.me('fay')]), 'without saying that they said no');
select is(pg_temp.call('fay', 'answer_group_invite', ', true'), 'error KR005', 'a no cannot be turned into a yes alone');
update private.group_invites set declined_at = now() - interval '31 days';
select pg_temp.call('ana', 'invite_to_group', pg_temp.arg('fay'));
select is(pg_temp.call('fay', 'answer_group_invite', ', true'), null, 'a month later they can be asked again');
select is(pg_temp.people('fay'), 'ana:o bea:a cam:m dan:m fay:m', 'and join');
select is((select count(*)::int from private.group_invites), 0, 'the invitation is used up');

-- Removing ---------------------------------------------------------------------------------------

select pg_temp.call('ana', 'share_group');
update old_link set code = pg_temp.code();
select is(pg_temp.call('bea', 'remove_from_group', pg_temp.arg('dan')), null, 'an admin removes a member');
select is(pg_temp.call('dan', 'get_group'), null, 'who no longer sees the group');
select is(pg_temp.join('dan', (select code from old_link)), 'error KR005', 'nor walks back in with the link');
select is((select count(*)::int from public.notifications where user_id = pg_temp.me('dan')), 0, 'and is not told');

-- Blocks ------------------------------------------------------------------------------------------

select pg_temp.try(pg_temp.me('cam'), format('select public.block_person(%L)', pg_temp.me('ana')));
select is(pg_temp.people('cam'), 'bea:a cam:m fay:m', 'whoever blocks no longer sees them');
select is(pg_temp.people('ana'), 'ana:o bea:a fay:m', 'nor the other way around, even for the owner');
select is(pg_temp.call('ana', 'get_group')::jsonb ->> 'people', '3', 'the count does not give it away');
select is(pg_temp.call('cam', 'get_group')::jsonb ->> 'people', '3', 'on either side');
select is(pg_temp.people('bea'), 'ana:o bea:a cam:m fay:m', 'the others see everyone');
select pg_temp.try(pg_temp.me('ana'), format('select public.block_person(%L)', pg_temp.me('cam')));
select is(pg_temp.people('ana'), 'ana:o bea:a blocked:m fay:m', 'an owner sees without a name someone they blocked');
select is(pg_temp.call('ana', 'remove_from_group', pg_temp.arg('cam')), null, 'and can take them out');
select is((pg_temp.preview('cam', pg_temp.call('ana', 'share_group')::jsonb ->> 'code')) ->> 'people', '2', 'the preview does not count them either');
select pg_temp.join('cam', pg_temp.code());
select is((select count(*)::int from public.notifications where type = 'group_joined' and user_id = pg_temp.me('ana') and actor_id = pg_temp.me('cam')), 0, 'nobody hears about someone they blocked');
select pg_temp.call('bea', 'remove_from_group', pg_temp.arg('cam'));

-- An invitation between two people ends with a block.
select pg_temp.call('fay', 'leave_group');
select pg_temp.call('ana', 'invite_to_group', pg_temp.arg('fay'));
select pg_temp.try(pg_temp.me('fay'), format('select public.block_person(%L)', pg_temp.me('ana')));
select is((select count(*)::int from private.group_invites), 0, 'a block takes back the invitation');

-- The owner goes -----------------------------------------------------------------------------------

select pg_temp.call('ana', 'share_group');
select pg_temp.join('gil', pg_temp.code());
select is(pg_temp.call('ana', 'get_group')::jsonb ->> 'heir', 'Bea', 'the owner knows who takes over');
select pg_temp.call('ana', 'set_group_role', pg_temp.arg('bea') || $q$, 'member'$q$);
update public.group_members set joined_at = now() - interval '1 day' where user_id = pg_temp.me('gil');
select is(pg_temp.call('ana', 'get_group')::jsonb ->> 'heir', 'Gil', 'without admins, whoever joined first');
select pg_temp.call('ana', 'set_group_role', pg_temp.arg('bea') || $q$, 'admin'$q$);
select pg_temp.call('ana', 'set_group_role', pg_temp.arg('bea') || $q$, 'owner'$q$);
select is(pg_temp.people('gil'), 'bea:o ana:a gil:m', 'handing it over leaves the old owner as admin');
select is((select count(*)::int from public.notifications where type = 'group_owner' and user_id = pg_temp.me('bea')), 1, 'the new one is told');
select pg_temp.call('bea', 'leave_group');
select is(pg_temp.people('gil'), 'ana:o gil:m', 'an owner who leaves is replaced by an admin');
select public.delete_account(pg_temp.me('ana'));
select is(pg_temp.people('gil'), 'gil:o', 'so is one who deletes their account');
select pg_temp.call('gil', 'leave_group');
select is((select count(*)::int from public.groups where id = pg_temp.me('casa')), 0, 'the last one takes the group with them');
select is((select count(*)::int from public.notifications where group_id = pg_temp.me('casa')), 0, 'and its notices');

-- Limits --------------------------------------------------------------------------------------------

update ids set casa = pg_temp.try(bea, $q$select public.create_group('Coro', 'iris')$q$)::uuid;
insert into public.group_members (group_id, user_id)
select pg_temp.me('casa'), pg_temp.new_user('p' || n) from generate_series(1, 18) n;
select pg_temp.call('bea', 'share_group');
select is(pg_temp.join('gil', pg_temp.code()), pg_temp.me('casa')::text, 'the twentieth person fits');
select is(pg_temp.join('eve', pg_temp.code()), 'error KR003', 'the next one does not');
select pg_temp.try(pg_temp.me('eve'), format('select public.create_group(%L, %L)', 'G' || n, 'sage')) from generate_series(1, 20) n;
select is(pg_temp.try(pg_temp.me('eve'), $q$select public.create_group('G21', 'sage')$q$), 'error KR004', 'nobody is in more than 20 groups');
select is((select count(*)::int from public.groups where name = 'G21'), 0, 'and no empty group stays behind');

-- Reports --------------------------------------------------------------------------------------------

select is(pg_temp.try(pg_temp.me('dan'), format($q$select public.report_content('group', %L, 'offensive')$q$, pg_temp.me('casa'))), 'error 42501', 'a stranger cannot report a group');
select pg_temp.try(pg_temp.me('gil'), format($q$select public.report_content('group', %L, 'offensive', null, true)$q$, pg_temp.me('casa')));
select is((select seen_text || ' ' || (reported_id = pg_temp.me('bea')) from private.reports), 'Coro true', 'a member can, against its owner');
select is((select count(*)::int from public.blocks where blocker_id = pg_temp.me('gil')), 0, 'without blocking anyone');
select private.resolve_report(id, 'removed') from private.reports;
select is((select name from public.groups where id = pg_temp.me('casa')), 'Grupo', 'the review takes the name away');

-- Access ------------------------------------------------------------------------------------------------

select is((select string_agg(p.proname, ' ' order by p.proname) from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private') and p.proname ~ 'group'
    and has_function_privilege('anon', p.oid, 'execute')), null, 'without a session nothing runs');
select is((select string_agg(p.proname, ' ' order by p.proname) from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'private' and p.proname ~ 'group'
    and has_function_privilege('authenticated', p.oid, 'execute')),
  'answer_my_group_invite create_my_group delete_my_group edit_my_group get_my_group get_my_groups '
  || 'join_group_by_link leave_my_group preview_group_link remove_group_person set_group_role share_my_group',
  'the helpers are for the server only');

select * from finish();
rollback;
