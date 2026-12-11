-- Push notifications: device registration, the notification settings and
-- their log kind, the queue the update log fills (incoming only, devices
-- only, the mute rule with mentions, reads and deletes as clears), the kick
-- through pg_net with Vault's secrets, what push_claim answers, retry,
-- dead devices, and who may call what.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(57);

-- Ann (9501), Bob (9502) and Cid (9503, no device): a direct chat of Ann
-- and Bob (9511), a group of all three (9512), a channel Ann posts in with
-- Bob subscribed (9513).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009501'),
  ('00000000-0000-0000-0000-000000009502'),
  ('00000000-0000-0000-0000-000000009503');
insert into public.users (id, auth_id, first_name, last_name, avatar_url) values
  (9501, '00000000-0000-0000-0000-000000009501', 'Ann', 'Lee', 'https://example.invalid/ann.png'),
  (9502, '00000000-0000-0000-0000-000000009502', 'Bob', null, null),
  (9503, '00000000-0000-0000-0000-000000009503', 'Cid', null, null);
insert into public.chats (id, kind, title) values
  (9511, 0, null), (9512, 1, 'Team'), (9513, 2, 'News');
insert into public.chat_members (chat_id, user_id) values
  (9511, 9501), (9511, 9502),
  (9512, 9501), (9512, 9502), (9512, 9503),
  (9513, 9501), (9513, 9502);

create temporary table ids (name text primary key, b64 text not null);
insert into ids values
  ('key', encode(decode(repeat('11', 32), 'hex'), 'base64')),
  ('key2', encode(decode(repeat('22', 32), 'hex'), 'base64')),
  ('kid', encode(decode(repeat('aa', 8), 'hex'), 'base64'));
grant select on ids to authenticated;

-- --- Row level security ----------------------------------------------------

select ok(
  (select bool_and(c.relrowsecurity) from pg_class c
   where c.oid in ('public.push_devices'::regclass, 'public.notify_settings'::regclass,
                   'public.push_queue'::regclass)),
  'row level security is on for push_devices, notify_settings and push_queue'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009502","role":"authenticated"}', true);
set local role authenticated;

select throws_ok($$select * from public.push_devices$$, '42501', null, 'a client cannot read push_devices');
select throws_ok($$select * from public.notify_settings$$, '42501', null, 'a client cannot read notify_settings');
select throws_ok($$select * from public.push_queue$$, '42501', null, 'a client cannot read push_queue');
select throws_ok($$select public.push_claim()$$, '42501', null, 'a client cannot claim pushes');
select throws_ok($$select public.push_kick()$$, '42501', null, 'a client cannot kick push_dispatch');

-- --- Registration ----------------------------------------------------------

select throws_ok(
  $$select public.register_push_device('bob-1', 'web', 't-bob', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'))$$,
  '22023', null, 'an unknown platform is refused'
);
select throws_ok(
  $$select public.register_push_device('bob-1', 'android', 't-bob', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'kid'))$$,
  '22023', null, 'a key that is not 32 bytes is refused'
);
select throws_ok(
  $$select public.register_push_device('bob-1', 'android', 't-bob', (select b64 from ids where name = 'kid'), '%%%')$$,
  '22023', null, 'a key that is not base64 is refused'
);
select lives_ok(
  $$select public.register_push_device('bob-1', 'android', 't-bob-old', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'), 'en-US', '1.0.0')$$,
  'Bob registers his phone'
);
select lives_ok(
  $$select public.register_push_device('bob-1', 'android', 't-bob', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key2'), 'ru', '1.0.1')$$,
  'Bob registers it again with a new token and key'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009501","role":"authenticated"}', true);
select lives_ok(
  $$select public.register_push_device('ann-1', 'ios', 't-ann', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'))$$,
  'Ann registers her phone'
);

reset role;
select results_eq(
  $$select user_id, device_id, platform, token, encode(key, 'hex'), locale, app_version
    from public.push_devices where user_id in (9501, 9502) order by user_id$$,
  $$values (9501, 'ann-1'::text, 'ios'::text, 't-ann'::text, repeat('11', 32), null::text, null::text),
           (9502, 'bob-1'::text, 'android'::text, 't-bob'::text, repeat('22', 32), 'ru'::text, '1.0.1'::text)$$,
  'one row per device; registering again replaces token, key, locale and version'
);

-- --- The queue: messages ---------------------------------------------------

delete from net.http_request_queue;

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9511, 1, 9501, now(), now(), 'Hi Bob');

select results_eq(
  $$select user_id, kind, chat_id, message_id, mention
    from public.push_queue order by id$$,
  $$values (9502, 'message'::text, 9511, 1, false)$$,
  'an incoming message queues a push for the recipient''s device, none for the sender''s'
);
select is(
  (select pts from public.push_queue where message_id = 1 and chat_id = 9511),
  (select pts from public.user_updates where user_id = 9502 and kind = 'new_message' and chat_id = 9511 and message_id = 1),
  'the push carries the update''s pts'
);
select is(
  (select count(*)::int from net.http_request_queue),
  0,
  'without Vault''s secrets no kick is made, and the send still goes'
);

select vault.create_secret('https://project.invalid/functions/v1/push_dispatch', 'push_dispatch_url');
select vault.create_secret('s3cret', 'push_dispatch_secret');

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9512, 1, 9501, now(), now(), 'Hello team');

select results_eq(
  $$select user_id, chat_id, message_id from public.push_queue
    where chat_id = 9512 order by id$$,
  $$values (9502, 9512, 1)$$,
  'a group message queues pushes only for members with a device'
);
select results_eq(
  $$select method, url, headers ->> 'Authorization' from net.http_request_queue$$,
  $$values ('POST'::text, 'https://project.invalid/functions/v1/push_dispatch'::text, 'Bearer s3cret'::text)$$,
  'one send kicks push_dispatch once, with the secret as the bearer token'
);

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9513, 1, 9501, now(), now(), 'Issue 1');
select is(
  (select count(*)::int from public.push_queue where chat_id = 9513),
  1,
  'a channel post queues a push for the subscriber'
);

-- --- The mute rule ---------------------------------------------------------

delete from public.push_queue;
delete from net.http_request_queue;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009502","role":"authenticated"}', true);
set local role authenticated;
select public.update_chat_settings(9512, '{"muted_until": 4102444800}');
reset role;

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9512, 2, 9501, now(), now(), 'Lunch?');
select is(
  (select count(*)::int from public.push_queue),
  0,
  'a message in a muted chat queues nothing'
);
select is(
  (select count(*)::int from net.http_request_queue),
  0,
  'and kicks nothing'
);

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, rich_content)
values (9512, 3, 9501, now(), now(), 'Bob, lunch?',
  '[{"text":"Bob","style":128,"meta":{"user_id":9502}},{"text":", lunch?","style":0}]');
select results_eq(
  $$select chat_id, message_id, mention from public.push_queue$$,
  $$values (9512, 3, true)$$,
  'a message that mentions the user in a muted chat goes through'
);

-- --- Settings --------------------------------------------------------------

delete from public.push_queue;
set local role authenticated;

select is(
  public.get_notify_settings(),
  '{"direct": {"muted_until": null, "preview": true},
    "group": {"muted_until": null, "preview": true},
    "channel": {"muted_until": null, "preview": true}}'::jsonb,
  'every kind is on with preview when never set'
);
select throws_ok(
  $$select public.set_notify_settings('secret', null, true)$$,
  '22023', null, 'an unknown kind is refused'
);
select is(
  public.set_notify_settings('direct', 4102444800, true) -> 'direct',
  '{"muted_until": 4102444800, "preview": true}'::jsonb,
  'set_notify_settings answers the settings stored'
);
select is(
  public.set_notify_settings('channel', null, false) -> 'channel',
  '{"muted_until": null, "preview": false}'::jsonb,
  'preview off for channels'
);

reset role;
select results_eq(
  $$select kind, chat_id, payload -> 'settings' -> 'direct' ->> 'muted_until'
    from public.user_updates where user_id = 9502 and kind = 'notify_settings' order by pts$$,
  $$values ('notify_settings'::text, null::int4, '4102444800'::text),
           ('notify_settings'::text, null::int4, '4102444800'::text)$$,
  'each change appends a notify_settings update with all the settings, no chat'
);
select is(
  (select payload -> 'settings' -> 'channel' from public.user_updates
   where user_id = 9502 and kind = 'notify_settings' order by pts desc limit 1),
  '{"muted_until": null, "preview": false}'::jsonb,
  'the last update holds the last change'
);

set local role authenticated;
select public.set_notify_settings('channel', null, false);
reset role;
select is(
  (select count(*)::int from public.user_updates where user_id = 9502 and kind = 'notify_settings'),
  2,
  'setting the same values again appends nothing'
);

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9511, 2, 9501, now(), now(), 'Are you there?');
select is(
  (select count(*)::int from public.push_queue),
  0,
  'a message in a chat whose kind is off queues nothing'
);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, reply_to_id)
values (9511, 3, 9501, now(), now(), 'Hey', null);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9511, 4, 9502, now(), now(), 'Yes');
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, reply_to_id, flags)
values (9511, 5, 9501, now(), now(), 'Answer me', 4, 128);
select results_eq(
  $$select chat_id, message_id, mention from public.push_queue where user_id = 9502$$,
  $$values (9511, 5, true)$$,
  'a reply to the user''s message counts as a mention and goes through a kind that is off'
);

set local role authenticated;
select is(
  public.reset_notify_settings(),
  '{"direct": {"muted_until": null, "preview": true},
    "group": {"muted_until": null, "preview": true},
    "channel": {"muted_until": null, "preview": true}}'::jsonb,
  'reset_notify_settings puts every kind back on with preview'
);
reset role;
select is(
  (select count(*)::int from public.user_updates where user_id = 9502 and kind = 'notify_settings'),
  3,
  'a reset appends one notify_settings update'
);

-- --- Reads and deletes -----------------------------------------------------

delete from public.push_queue;

set local role authenticated;
select public.read_history(9511, 3);
reset role;
select results_eq(
  $$select user_id, kind, chat_id, max_id from public.push_queue$$,
  $$values (9502, 'read'::text, 9511, 3)$$,
  'a read queues a clear push to the reader''s devices'
);

delete from public.push_queue;
update public.messages set flags = flags | 2 where chat_id = 9511 and id = 2;
select is(
  (select count(*)::int from public.push_queue),
  0,
  'deleting a message the user has read queues nothing'
);
update public.messages set flags = flags | 2 where chat_id = 9511 and id = 5;
select results_eq(
  $$select user_id, kind, chat_id, ids from public.push_queue$$,
  $$values (9502, 'delete'::text, 9511, array[5])$$,
  'deleting an unread incoming message queues a clear push'
);

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9511, 6, 9501, now(), now(), 'Edited later');
delete from public.push_queue;
update public.messages set content = 'Edited', flags = flags | 1 where chat_id = 9511 and id = 6;
select is(
  (select count(*)::int from public.push_queue),
  0,
  'an edit queues nothing'
);

-- --- What push_dispatch claims ---------------------------------------------

delete from public.push_queue;
-- Ann's channel preview off, Bob's on again: a direct message, a group
-- message, a silent channel post, then a read of the direct chat and a
-- message read before it is claimed.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009502","role":"authenticated"}', true);
set local role authenticated;
select public.set_notify_settings('channel', null, false);
select public.update_chat_settings(9512, '{"muted_until": null}');
reset role;
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9511, 7, 9501, to_timestamp(1800000000), to_timestamp(1800000000), 'See you');
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, kind)
values (9512, 5, 9501, now(), now(), 'A photo', 1);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, flags)
values (9513, 2, 9501, now(), now(), 'Quiet post', 16);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9512, 4, 9501, now(), now(), 'Read soon');
set local role authenticated;
select public.read_history(9512, 4);
reset role;

set local role service_role;
create temporary table claimed on commit drop as select public.push_claim(100) as items;
reset role;

select is(
  (select jsonb_array_length(items) from claimed),
  4,
  'the claim answers the direct, group and channel messages and the read; a message read since is left out'
);
select is(
  (select items -> 0 -> 'notice' from claimed),
  jsonb_build_object(
    'k', 'msg',
    'pts', (select pts from public.user_updates where user_id = 9502 and kind = 'new_message' and chat_id = 9511 and message_id = 7),
    'chat', 9511,
    'chat_kind', 0,
    'chat_title', 'Ann Lee',
    'msg', 7,
    'sender', 'Ann Lee',
    'sender_id', 9501,
    'avatar', 'https://example.invalid/ann.png',
    'text', 'See you',
    'mention', false,
    'silent', false,
    'date', 1800000000
  ),
  'a direct message''s notice: the sender names the chat, the text when preview is on'
);
select is(
  (select items -> 0 -> 'device' from claimed),
  jsonb_build_object(
    'id', (select id from public.push_devices where device_id = 'bob-1'),
    'platform', 'android',
    'token', 't-bob',
    'key_id', (select b64 from ids where name = 'kid'),
    'key', (select b64 from ids where name = 'key2'),
    'locale', 'ru'
  ),
  'each item names the device: token, platform, key id and key in base64, locale'
);
select results_eq(
  $$select n ->> 'chat_title', n ->> 'text', n ->> 'media'
    from claimed, jsonb_array_elements(items) i, lateral (select i -> 'notice' as n) x
    where n ->> 'chat' = '9512' and n ->> 'k' = 'msg'$$,
  $$values ('Team'::text, 'A photo'::text, 'photo'::text)$$,
  'a group message''s notice has the chat''s title, and media for a photo'
);
select results_eq(
  $$select n ? 'text', n ? 'media', (n ->> 'silent')::boolean
    from claimed, jsonb_array_elements(items) i, lateral (select i -> 'notice' as n) x
    where n ->> 'chat' = '9513'$$,
  $$values (false, false, true)$$,
  'preview off leaves the text out; a silent post is marked silent'
);
select results_eq(
  $$select n
    from claimed, jsonb_array_elements(items) i, lateral (select i -> 'notice' as n) x
    where n ->> 'k' = 'read'$$,
  $$select jsonb_build_object('k', 'read', 'pts', pts, 'chat', 9512, 'max_id', 4)
    from public.user_updates where user_id = 9502 and kind = 'read_inbox' and chat_id = 9512$$,
  'a read''s notice is {k, pts, chat, max_id}'
);
select is(
  (select count(*)::int from public.push_queue),
  4,
  'the row of the message read since is removed; the claimed ones stay, held'
);

set local role service_role;
select is(public.push_claim(100), '[]'::jsonb, 'held rows are not claimed again');

select public.push_retry(array[(select (items -> 0 ->> 'id')::int8 from claimed)]);
select public.push_done(array[(select (items -> 1 ->> 'id')::int8 from claimed)]);
reset role;
select results_eq(
  $$select attempts, not_before > now() from public.push_queue
    where id = (select (items -> 0 ->> 'id')::int8 from claimed)$$,
  $$values (1, true)$$,
  'a retry keeps the row, due later'
);
select is(
  (select count(*)::int from public.push_queue),
  3,
  'a done row is removed'
);

update public.push_queue set attempts = 8;
set local role service_role;
select is(public.push_claim(100), '[]'::jsonb, 'a row claimed 8 times is given up');
reset role;
select is((select count(*)::int from public.push_queue), 0, 'and removed');

-- --- Dead devices, moves, sign out -----------------------------------------

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9511, 8, 9501, now(), now(), 'Last one');
set local role service_role;
select public.push_drop_devices(array[(select id from public.push_devices where device_id = 'bob-1')]);
reset role;
select is(
  (select count(*)::int from public.push_devices where device_id = 'bob-1'),
  0,
  'a dead device is removed'
);
select is((select count(*)::int from public.push_queue), 0, 'with its waiting pushes');

set local role authenticated;
select public.register_push_device('bob-1', 'android', 't-bob', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'));
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009501","role":"authenticated"}', true);
select public.register_push_device('ann-2', 'android', 't-bob', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'));
reset role;
select results_eq(
  $$select user_id, device_id from public.push_devices where token = 't-bob'$$,
  $$values (9501, 'ann-2'::text)$$,
  'a token registered on another device moves to it'
);

set local role authenticated;
select public.register_push_device('bob-9', 'android', 't-bob-9', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'));
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009502","role":"authenticated"}', true);
set local role authenticated;
select public.register_push_device('bob-9', 'android', 't-bob-9', (select b64 from ids where name = 'kid'), (select b64 from ids where name = 'key'));
reset role;
select results_eq(
  $$select user_id from public.push_devices where device_id = 'bob-9'$$,
  $$values (9502)$$,
  'a device signed in as another user moves to that user'
);

set local role authenticated;
select is(public.unregister_push_device('t-ann'), false, 'unregister removes only the caller''s own devices');
select is(public.unregister_push_device('t-bob-9'), true, 'unregister removes the caller''s device');
reset role;

-- --- The drain job ---------------------------------------------------------

delete from net.http_request_queue;
select is(public.push_kick_due(), null::int8, 'the drain job kicks nothing while no row is due');
update public.push_devices set last_registered_at = now() - interval '91 days' where device_id = 'ann-2';
select public.push_kick_due();
select is(
  (select count(*)::int from public.push_devices where device_id = 'ann-2'),
  0,
  'the drain job drops a device not registered for 90 days'
);

select * from finish();
rollback;
