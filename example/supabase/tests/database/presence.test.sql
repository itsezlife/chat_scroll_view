-- Presence: chat actions and statuses broadcast on each user's private
-- topic, the fan-out limits, the one per second limit, last seen privacy,
-- the online count, and the Realtime policy on realtime.messages.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(37);

-- Ann (9401) shares a direct chat (9411) and a group (9412) with Bob
-- (9402), the group with Cid (9403), a channel (9413) with Dee (9404), and
-- a group of 202 members (9414) with 94201..94401. Eve (9405) shares only a
-- direct chat (9415) with Bob.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009401'),
  ('00000000-0000-0000-0000-000000009402'),
  ('00000000-0000-0000-0000-000000009405');
insert into public.users (id, auth_id, first_name) values
  (9401, '00000000-0000-0000-0000-000000009401', 'Ann'),
  (9402, '00000000-0000-0000-0000-000000009402', 'Bob'),
  (9403, null, 'Cid'),
  (9404, null, 'Dee'),
  (9405, '00000000-0000-0000-0000-000000009405', 'Eve');
insert into public.users (id, first_name)
select g, 'Member ' || g from generate_series(94201, 94401) g;
insert into public.chats (id, kind, title) values
  (9411, 0, null), (9412, 1, 'Group'), (9413, 2, 'Channel'),
  (9414, 1, 'Crowd'), (9415, 0, null);
insert into public.chat_members (chat_id, user_id) values
  (9411, 9401), (9411, 9402),
  (9412, 9401), (9412, 9402), (9412, 9403),
  (9413, 9401), (9413, 9404),
  (9414, 9401),
  (9415, 9402), (9415, 9405);
insert into public.chat_members (chat_id, user_id)
select 9414, g from generate_series(94201, 94401) g;

delete from realtime.messages;

-- --- Chat actions ----------------------------------------------------------

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009401","role":"authenticated"}', true);
set local role authenticated;

select throws_ok(
  $$select public.send_chat_action(9415, 'typing')$$,
  '42501', null, 'an action in a chat the caller is not in is refused'
);
select throws_ok(
  $$select public.send_chat_action(9413, 'typing')$$,
  '42501', null, 'an action in a channel is refused'
);
select throws_ok(
  $$select public.send_chat_action(9412, 'dancing')$$,
  '22023', null, 'an unknown kind is refused'
);
select is(public.send_chat_action(9412, 'typing'), true, 'an action is sent');

reset role;
select is(
  (select array_agg(topic order by topic) from realtime.messages where event = 'action'),
  array['user:9402', 'user:9403'],
  'it reaches every other member''s topic, not the sender''s'
);
select is(
  (select payload from realtime.messages where event = 'action' and topic = 'user:9402'),
  '{"chat_id": 9412, "user_id": 9401, "name": "Ann", "kind": "typing"}'::jsonb,
  'the action names the chat, the sender and the kind'
);
select ok(
  (select bool_and(private and extension = 'broadcast') from realtime.messages),
  'on private broadcast topics'
);

set local role authenticated;
select is(public.send_chat_action(9412, 'typing'), false, 'a second action within a second is dropped');
select is(public.send_chat_action(9412, null), true, 'a cancel passes');
select is(
  public.send_chat_action(9412, 'recording_voice'),
  false,
  'a cancel does not restart the second'
);
select is(public.send_chat_action(9414, 'typing'), false, 'a chat over 200 members sends nothing');

reset role;
select is(
  (select count(*)::int from realtime.messages where event = 'action'),
  4,
  'two actions and two cancels in all'
);
select is(
  (select count(*)::int from realtime.messages
   where event = 'action' and payload -> 'kind' = 'null'::jsonb),
  2,
  'a cancel carries a null kind'
);

-- --- Statuses --------------------------------------------------------------

delete from realtime.messages;
set local role authenticated;

select is(
  public.update_status(),
  jsonb_build_object('server_time', (extract(epoch from now()) * 1000)::int8),
  'update_status answers the server time'
);

reset role;
select is(
  (select online_until from public.user_status where user_id = 9401),
  now() + interval '70 seconds',
  'online for 70 seconds'
);
select is(
  (select array_agg(topic order by topic) from realtime.messages where event = 'status'),
  array['user:9402', 'user:9403'],
  'the status goes to co-members of the direct chat and the small group, not the channel or the crowd'
);
select is(
  (select payload from realtime.messages where event = 'status' and topic = 'user:9402'),
  jsonb_build_object(
    'user_id', 9401, 'kind', 'online',
    'until', (extract(epoch from now() + interval '70 seconds') * 1000)::int8
  ),
  'the status names the user and until'
);

set local role authenticated;
select public.update_status(true);
reset role;
select ok(
  (select last_seen_at = now() and online_until = now()
   from public.user_status where user_id = 9401),
  'offline sets last seen and ends the online window'
);
select is(
  public.presence_status(9401, 9402),
  jsonb_build_object(
    'user_id', 9401, 'kind', 'offline',
    'last_seen', (extract(epoch from now()) * 1000)::int8
  ),
  'others see the last seen time'
);

set local role authenticated;
select is(
  public.get_statuses(array[9402, 9405, 9402]),
  '[{"user_id": 9402, "kind": "long_ago"}]'::jsonb,
  'get_statuses leaves out a stranger; a user never seen is long ago'
);
select is(
  public.get_statuses(array[9401])->0->>'kind',
  'offline',
  'the caller''s own status'
);
select throws_ok(
  $$select public.get_statuses(array[9402, null])$$,
  '22023', null, 'a null id is refused'
);

-- --- Privacy ---------------------------------------------------------------

select is(public.get_last_seen_privacy(), 'everybody', 'everybody by default');
select public.update_status();
reset role;
delete from realtime.messages;
set local role authenticated;
select is(public.set_last_seen_privacy('nobody'), 'nobody', 'privacy set to nobody');
select is(public.get_last_seen_privacy(), 'nobody', 'and read back');
select throws_ok(
  $$select public.set_last_seen_privacy('friends')$$,
  '22023', null, 'an unknown privacy is refused'
);
select is(
  public.get_statuses(array[9401])->0->>'kind',
  'online',
  'the caller still sees their own exact status'
);

reset role;
select is(
  (select payload from realtime.messages where event = 'status' and topic = 'user:9402'),
  '{"user_id": 9401, "kind": "recently"}'::jsonb,
  'the audience gets the bucket at once'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009402","role":"authenticated"}', true);
set local role authenticated;
select is(
  public.get_statuses(array[9401]),
  '[{"user_id": 9401, "kind": "recently"}]'::jsonb,
  'others get recently just after being online'
);

reset role;
update public.user_status
set online_until = now() - interval '5 days', last_seen_at = null
where user_id = 9401;
select is(
  public.presence_status(9401, 9402)->>'kind',
  'within_week',
  'five days ago reads within a week'
);
update public.user_status
set online_until = now() - interval '40 days'
where user_id = 9401;
select is(
  public.presence_status(9401, 9402)->>'kind',
  'long_ago',
  'forty days ago reads long ago'
);

-- --- Online count ----------------------------------------------------------

update public.user_status set online_until = now() + interval '1 minute' where user_id = 9401;
insert into public.user_status (user_id, online_until) values (9403, now() + interval '1 minute');

set local role authenticated;
select is(
  public.get_chat_online(9412),
  '{"members": 3, "online": 1}'::jsonb,
  'a hidden member is not counted online for others'
);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009401","role":"authenticated"}', true);
select is(
  public.get_chat_online(9412),
  '{"members": 3, "online": 2}'::jsonb,
  'the caller counts themself'
);
select throws_ok(
  $$select public.get_chat_online(9415)$$,
  '42501', null, 'the count of a chat the caller is not in is refused'
);

-- --- Realtime authorization ------------------------------------------------

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009402","role":"authenticated"}', true);
select set_config('realtime.topic', 'user:9402', true);
select ok(
  (select count(*) from realtime.messages) > 0,
  'a user reads the broadcasts of their own topic'
);
select set_config('realtime.topic', 'user:9403', true);
select is(
  (select count(*)::int from realtime.messages),
  0,
  'and nothing on another user''s topic'
);

reset role;
select ok(
  not has_function_privilege('anon', 'public.update_status(boolean)', 'execute')
  and not has_function_privilege('anon', 'public.send_chat_action(int4, text)', 'execute')
  and not has_function_privilege('anon', 'public.get_statuses(int4[])', 'execute')
  and not has_function_privilege('anon', 'public.get_chat_online(int4)', 'execute')
  and not has_function_privilege('anon', 'public.set_last_seen_privacy(text)', 'execute')
  and not has_function_privilege('anon', 'public.get_last_seen_privacy()', 'execute')
  and not has_function_privilege('authenticated', 'public.presence_status(int4, int4)', 'execute')
  and not has_function_privilege('authenticated', 'public.presence_audience(int4)', 'execute'),
  'anon cannot call the RPCs, nor anyone the internal helpers'
);

select * from finish();
rollback;
