-- Message reactions: who may react with what, the limits, the picture each
-- member is told, the author's unread count, and the list of reactors.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(64);

-- A (9601), B (9602) and C (9603) in a group (9601) and a channel (9602);
-- D (9604) in neither. The calls run as the user the claims name; the role
-- is switched only where the grants are what is tested.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009601'),
  ('00000000-0000-0000-0000-000000009602'),
  ('00000000-0000-0000-0000-000000009603'),
  ('00000000-0000-0000-0000-000000009604');
insert into public.users (id, auth_id) values
  (9601, '00000000-0000-0000-0000-000000009601'),
  (9602, '00000000-0000-0000-0000-000000009602'),
  (9603, '00000000-0000-0000-0000-000000009603'),
  (9604, '00000000-0000-0000-0000-000000009604');
insert into public.chats (id, kind, title) values (9601, 1, 'Group'), (9602, 2, 'Channel');
insert into public.chat_members (chat_id, user_id) values
  (9601, 9601), (9601, 9602), (9601, 9603), (9602, 9601), (9602, 9602);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, client_message_id) values
  (9601, 1, 9601, now(), now(), 'by A', 'a-1'),
  (9601, 2, 9601, now(), now(), 'by A too', null),
  (9601, 3, 9602, now(), now(), 'by B', null),
  (9601, 4, 9601, now(), now(), 'gone', null),
  (9602, 1, 9601, now(), now(), 'post', null);
update public.messages set flags = 2 where chat_id = 9601 and id = 4;

create function pg_temp.act_as(p_user int4) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object(
    'sub', '00000000-0000-0000-0000-00000000' || p_user, 'role', 'authenticated'
  )::text, true);
$$;

-- The rows a user's log took since the last call of forget().
create function pg_temp.forget() returns void language sql as $$
  delete from public.user_updates where user_id between 9601 and 9604;
$$;

-- --- Setting and the picture -------------------------------------------------

select pg_temp.forget();
select pg_temp.act_as(9602);

select is(
  public.set_message_reactions(9601, array['unicode:1F44D'], 1)
    -> 'reactions' -> 'counts',
  '[{"reaction": "unicode:1F44D", "count": 1, "chosen_order": 0}]'::jsonb,
  'a reaction set is answered as the caller sees it'
);

select results_eq(
  $$select user_id, kind, message_id, payload #>> '{reactions,counts,0,chosen_order}',
      (payload #>> '{reactions,recent,0,unread}')::boolean,
      (payload #>> '{reactions,recent,0,mine}')::boolean
    from public.user_updates
    where user_id between 9601 and 9604 and kind = 'message_reactions' order by user_id$$,
  $$values (9601, 'message_reactions'::text, 1, null::text, true, false),
           (9602, 'message_reactions'::text, 1, '0'::text, false, true),
           (9603, 'message_reactions'::text, 1, null::text, false, false)$$,
  'every member is told their own picture: theirs, or unread, or neither'
);

select results_eq(
  $$select user_id, payload #>> '{dialog,unread_reactions}' from public.user_updates
    where user_id between 9601 and 9604 and kind = 'chat_summary' order by user_id$$,
  $$values (9601, '1'::text)$$,
  'the author alone hears one more message with unread reactions'
);

select is(
  (select count(*) from public.user_updates
   where user_id between 9601 and 9604 and kind = 'edit_message'),
  0::int8,
  'a reaction is not an edit'
);

select pg_temp.forget();
select public.set_message_reactions(9601, array['unicode:1F44D'], 1);

select is(
  (select count(*) from public.user_updates where user_id between 9601 and 9604),
  0::int8,
  'the set the caller has already writes nothing'
);

select is(
  public.set_message_reactions(9601, array['unicode:1F44D', 'unicode:2764'], 1)
    -> 'reactions' -> 'counts',
  '[{"reaction": "unicode:2764", "count": 1, "chosen_order": 0}]'::jsonb,
  'past the own limit of 1 the oldest is pushed out'
);

update public.chats set reactions_own_limit = 2 where id = 9601;

select is(
  public.set_message_reactions(
    9601, array['unicode:1F44D', 'unicode:2764', 'unicode:1F525'], 1
  ) -> 'reactions' -> 'counts' @> '[{"reaction": "unicode:1F44D"}]'::jsonb,
  false,
  'and with a limit of 2, the oldest of three'
);

select results_eq(
  $$select reaction, chosen_order from public.message_reactions
    where chat_id = 9601 and message_id = 1 and user_id = 9602 order by chosen_order$$,
  $$values ('unicode:2764'::text, 0), ('unicode:1F525'::text, 1)$$,
  'the ones left keep the order chosen'
);

update public.chats set reactions_own_limit = 1 where id = 9601;
select public.set_message_reactions(9601, array['unicode:1F44D'], 1);
select pg_temp.act_as(9603);
select public.set_message_reactions(9601, array['unicode:1F44D'], 1);

select is(
  (public.get_message_reactions(9601, array[1, 2, 3]) -> '1' -> 'counts'),
  '[{"reaction": "unicode:1F44D", "count": 2, "chosen_order": 0}]'::jsonb,
  'the same reaction of two users is one count'
);

select results_eq(
  $$select jsonb_object_keys(public.get_message_reactions(9601, array[1, 2, 3]))$$,
  $$values ('1'::text)$$,
  'a message without reactions has no picture'
);

select is(
  jsonb_path_query_array(
    public.get_message_reactions(9601, array[1]), '$."1".recent[*].user_id'
  ),
  '[9602, 9603]'::jsonb,
  'the recent reactors come newest last'
);

select pg_temp.act_as(9601);

select is(
  public.set_message_reactions(9601, array['unicode:1F44D'], null, 'a-1')
    #>> '{reactions,counts,0,count}',
  '3',
  'the caller''s own message can be named by its client id'
);

select is(
  jsonb_path_query_array(
    public.get_message_reactions(9601, array[1]), '$."1".recent[*].unread'
  ),
  '[true, true, false]'::jsonb,
  'the author''s own reaction is never unread to them'
);

-- --- What is refused ------------------------------------------------------------

select pg_temp.act_as(9604);

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 1)$$,
  '42501', 'not_chat_member', 'who is not in the chat cannot react'
);
select throws_ok(
  $$select public.get_message_reactors(9601, 1)$$,
  '42501', 'not_chat_member', 'nor read who did'
);
select throws_ok(
  $$select public.get_message_reactions(9601, array[1])$$,
  '42501', 'not_chat_member', 'nor read the pictures'
);
select throws_ok(
  $$select public.read_all_reactions(9601)$$,
  '42501', 'not_chat_member', 'nor read all'
);

select pg_temp.act_as(9602);

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 99)$$,
  'P0002', 'message_not_found', 'a message that is not there'
);
select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 4)$$,
  'P0002', 'message_not_found', 'a deleted message takes none'
);
select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], null, 'a-1')$$,
  'P0002', 'message_not_found', 'another user''s client id names nothing'
);
select throws_ok(
  $$select public.set_message_reactions(9601, array['+1'], 1)$$,
  '22023', null, 'a reaction that is not an encoded key'
);
select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'])$$,
  '22023', null, 'no message named'
);

-- A custom one, without the capability.
update public.chats set reactions_custom = false where id = 9601;

select throws_ok(
  $$select public.set_message_reactions(9601, array['document:77'], 1)$$,
  'RX001', 'custom_reaction_unavailable',
  'a custom reaction is refused where the chat takes none'
);

update public.chats set reactions_custom = true where id = 9601;
select pg_temp.act_as(9603);
select public.set_message_reactions(9601, array['document:77'], 1);
update public.chats set reactions_custom = false where id = 9601;
select pg_temp.act_as(9602);

select lives_ok(
  $$select public.set_message_reactions(9601, array['document:77'], 1)$$,
  'a custom one already on the message is open to every member'
);

-- A list.
update public.chats
set reactions_mode = 'list', reactions_list = array['unicode:1F525', 'document:88']
where id = 9601;

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F389'], 1)$$,
  'RX001', 'reaction_not_in_list', 'a reaction the list has not'
);
select lives_ok(
  $$select public.set_message_reactions(9601, array['document:88'], 1)$$,
  'a custom one on the list is open to every member'
);
select lives_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 1)$$,
  'one on the message is, listed or not'
);

-- The distinct limit: the message holds two (the thumb of A and B, C's
-- custom one).
update public.chats
set reactions_mode = 'all', reactions_custom = true, reactions_distinct_limit = 2
where id = 9601;

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F389'], 1)$$,
  'RX001', 'reaction_limit', 'one more kind than the message takes'
);
select lives_ok(
  $$select public.set_message_reactions(9601, array['document:77'], 1)$$,
  'one it holds is still open'
);

update public.chats set reactions_distinct_limit = null where id = 9601;

-- The right to react.
update public.chat_members set can_react = false where chat_id = 9601 and user_id = 9602;

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 1)$$,
  'RX001', 'reaction_not_allowed', 'a member without the right'
);

-- Off, and taking one's own off.
update public.chats set reactions_mode = 'none' where id = 9601;

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 1)$$,
  'RX001', 'reactions_off', 'reactions are off'
);
select lives_ok(
  $$select public.set_message_reactions(9601, '{}', 1)$$,
  'taking one''s own off is allowed while they are, and without the right'
);
select is(
  (select count(*) from public.message_reactions
   where chat_id = 9601 and message_id = 1 and user_id = 9602),
  0::int8,
  'and it is gone'
);

select is(
  public.get_reaction_rules(9601),
  '{"mode": "none", "list": ["unicode:1F525", "document:88"], "own_limit": 1,
    "distinct_limit": 11, "custom": true, "can_react": false}'::jsonb,
  'the chat''s rules, the defaults filled in'
);

update public.chats set reactions_mode = 'all' where id = 9601;
update public.chat_members set can_react = true where chat_id = 9601 and user_id = 9602;

-- --- The author's unread reactions ---------------------------------------------

-- C's reaction on message 1 is unread; now B's on 2, both A's.
select public.set_message_reactions(9601, array['unicode:1F44D'], 2);
select pg_temp.act_as(9603);
select public.set_message_reactions(9601, array['unicode:2764'], 2);
select pg_temp.act_as(9601);

select is(
  (select dialog ->> 'unread_reactions' from public.user_dialogs(9601, array[9601])),
  '2',
  'the list entry counts the messages, not the reactions'
);
select is(public.get_oldest_unread_reaction(9601), 1, 'the oldest message of them');

select pg_temp.forget();

select is(
  public.read_reactions(9601, array[1, 3]),
  '{"unread_reactions": 1}'::jsonb,
  'reading one lowers the count; an id with nothing unread is passed over'
);
select results_eq(
  $$select user_id, kind, message_id from public.user_updates
    where user_id between 9601 and 9604 order by user_id, pts$$,
  $$values (9601, 'message_reactions'::text, 1), (9601, 'chat_summary'::text, null::int4)$$,
  'the reader alone is told: the message''s picture, then the list entry'
);
select is(
  (select payload #>> '{dialog,unread_reactions}' from public.user_updates
   where user_id = 9601 and kind = 'chat_summary'),
  '1',
  'with the count left'
);
select is(public.get_oldest_unread_reaction(9601), 2, 'the next one is the oldest now');

select pg_temp.forget();
select public.read_reactions(9601, array[1]);

select is(
  (select count(*) from public.user_updates where user_id = 9601),
  0::int8,
  'reading them again writes nothing'
);

select is(
  public.read_all_reactions(9601),
  '{"unread_reactions": 0}'::jsonb,
  'read all leaves none'
);
select is(
  public.get_oldest_unread_reaction(9601), null::int4, 'and no oldest'
);

-- One taken back before it is seen.
select pg_temp.act_as(9602);
select public.set_message_reactions(9601, array['unicode:1F525'], 2);
select pg_temp.forget();
select public.set_message_reactions(9601, '{}', 2);

select is(
  (select payload #>> '{dialog,unread_reactions}' from public.user_updates
   where user_id = 9601 and kind = 'chat_summary'),
  '0',
  'a reaction taken back before it is seen leaves the count'
);

-- --- Edits, deletes and the catch-up -----------------------------------------

select pg_temp.forget();
update public.messages set content = 'edited', flags = flags | 1
where chat_id = 9601 and id = 2;

select results_eq(
  $$select user_id, payload #>> '{reactions,counts,0,reaction}',
      payload #>> '{reactions,counts,0,chosen_order}'
    from public.user_updates
    where kind = 'edit_message' and user_id between 9601 and 9604 order by user_id$$,
  $$values (9601, 'unicode:2764'::text, null::text),
           (9602, 'unicode:2764'::text, null::text),
           (9603, 'unicode:2764'::text, '0'::text)$$,
  'an edit carries each member''s picture of the message'
);

create temp table changed_before as
  select changed_at, updated_at from public.messages where chat_id = 9601 and id = 2;
select public.set_message_reactions(9601, array['unicode:1F525'], 2);

select results_eq(
  $$select m.changed_at > b.changed_at, m.updated_at = b.updated_at
    from public.messages m, changed_before b where m.chat_id = 9601 and m.id = 2$$,
  $$values (true, true)$$,
  'a reaction moves changed_at, which the catch-up lists by, not the edit time'
);

select pg_temp.forget();
update public.messages set flags = flags | 2 where chat_id = 9601 and id = 2;

select results_eq(
  $$select kind, payload #>> '{dialog,unread_reactions}' from public.user_updates
    where user_id = 9601 order by pts$$,
  $$values ('chat_summary'::text, '0'::text), ('delete_messages'::text, null::text)$$,
  'a deleted message takes its unread reactions out of the count'
);
select is(
  (select count(*) from public.message_reactions where chat_id = 9601 and message_id = 2),
  0::int8,
  'and its reactions with it'
);

select pg_temp.act_as(9601);
select public.set_message_reactions(9601, array['unicode:2764'], 3);

select lives_ok(
  $$delete from public.messages where chat_id = 9601 and id = 3$$,
  'a message with reactions can be removed'
);

-- --- Who reacted ---------------------------------------------------------------

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9601, 5, 9601, now(), now(), 'read who');
select public.set_message_reactions(9601, array['unicode:1F44D'], 5);
select pg_temp.act_as(9602);
select public.set_message_reactions(9601, array['unicode:2764'], 5);
select pg_temp.act_as(9603);
select public.set_message_reactions(9601, array['unicode:1F44D'], 5);

create temp table page_1 as select public.get_message_reactors(9601, 5, 2) as p;

select is(
  jsonb_path_query_array((select p from page_1), '$.reactors[*].user_id'),
  '[9603, 9602]'::jsonb,
  'the newest reactors first'
);
select is((select p ->> 'total' from page_1), '3', 'of all there are');

create temp table page_2 as
  select public.get_message_reactors(
    9601, 5, 2, null, (select p ->> 'next_cursor' from page_1)
  ) as p;

select is(
  jsonb_path_query_array((select p from page_2), '$.reactors[*].user_id'),
  '[9601]'::jsonb,
  'the next page goes on after the first'
);
select is((select p -> 'next_cursor' from page_2), 'null'::jsonb, 'and is the last');

select is(
  public.get_message_reactors(9601, 5, 1, 'unicode:1F44D') ->> 'total',
  '2',
  'under a filter, the total is the filter''s'
);
select is(
  jsonb_path_query_array(
    public.get_message_reactors(9601, 5, 1, 'unicode:1F44D',
      public.get_message_reactors(9601, 5, 1, 'unicode:1F44D') ->> 'next_cursor'),
    '$.reactors[*].user_id'
  ),
  '[9601]'::jsonb,
  'and so are the pages'
);
select is(
  public.get_message_reactors(9601, 5, 10, 'document:none'),
  '{"reactors": [], "total": 0, "next_cursor": null}'::jsonb,
  'a reaction nobody chose is an empty page'
);
select throws_ok(
  $$select public.get_message_reactors(9601, 5, 10, null, 'x')$$,
  '22023', null, 'a cursor that is not one'
);

-- --- A channel ---------------------------------------------------------------

select pg_temp.act_as(9602);

select is(
  public.set_message_reactions(9602, array['unicode:1F44D'], 1) -> 'reactions',
  '{"counts": [{"reaction": "unicode:1F44D", "count": 1, "chosen_order": 0}],
    "recent": [], "can_see_list": false}'::jsonb,
  'a channel shows the counts and nobody''s name'
);
select is(
  public.get_message_reactors(9602, 1, 10),
  '{"reactors": [], "total": 0, "next_cursor": null}'::jsonb,
  'its list of reactors is empty'
);
select is(
  (select dialog ->> 'unread_reactions' from public.user_dialogs(9601, array[9602])),
  '0',
  'and nothing in it is unread'
);

-- --- Access -------------------------------------------------------------------

set local role authenticated;

select throws_ok(
  $$select * from public.message_reactions$$,
  '42501', null, 'the table is not read directly'
);
select throws_ok(
  $$select public.message_reactions_json(9601, 5, 9601)$$,
  '42501', null, 'nor is another user''s picture'
);
select lives_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 5)$$,
  'a signed-in member reacts'
);

reset role;
set local role anon;

select throws_ok(
  $$select public.set_message_reactions(9601, array['unicode:1F44D'], 5)$$,
  '42501', null, 'the publishable key alone does not'
);

reset role;

select * from finish();
rollback;
