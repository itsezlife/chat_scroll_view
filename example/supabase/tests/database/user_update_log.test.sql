-- The per-user update log: what each write appends, to whom, with which
-- counters; the counter stays gapless; who may read and write what.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(50);

-- Three users; a group of all three (9101) and a direct chat of two (9102).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009101'),
  ('00000000-0000-0000-0000-000000009102'),
  ('00000000-0000-0000-0000-000000009103'),
  ('00000000-0000-0000-0000-000000009109');
insert into public.users (id, auth_id) values
  (9101, '00000000-0000-0000-0000-000000009101'),
  (9102, '00000000-0000-0000-0000-000000009102'),
  (9103, '00000000-0000-0000-0000-000000009103');
insert into public.chats (id, kind, title) values (9101, 1, 'Group'), (9102, 0, null);
insert into public.chat_members (chat_id, user_id) values
  (9101, 9101), (9101, 9102), (9101, 9103), (9102, 9101), (9102, 9102);

-- --- Joining --------------------------------------------------------------

select results_eq(
  $$select kind, chat_id, payload -> 'dialog' ->> 'title'
    from public.user_updates where user_id = 9103 order by pts$$,
  $$values ('chat_summary'::text, 9101, 'Group'::text)$$,
  'joining a chat tells the member its list entry'
);

select is(
  (select member_count from public.chats where id = 9101),
  3,
  'joining counts the member'
);

select results_eq(
  $$select user_id, pts from public.user_sync_state
    where user_id between 9101 and 9103 order by user_id$$,
  $$values (9101, 2::int8), (9102, 2::int8), (9103, 1::int8)$$,
  'each update moves its user''s counter by one'
);

-- Start the rest from empty logs.
delete from public.user_updates where user_id between 9101 and 9103;
update public.user_sync_state set pts = 0 where user_id between 9101 and 9103;

-- --- A message sent -------------------------------------------------------

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, rich_content, client_message_id)
values (9101, 1, 9101, now(), now(), 'Hi C',
  '[{"text":"Hi ","style":0},{"text":"C","style":128,"meta":{"user_id":9103}}]', 'c-1');

select results_eq(
  $$select user_id, pts, kind, message_id from public.user_updates
    where user_id between 9101 and 9103 order by user_id$$,
  $$values (9101, 1::int8, 'new_message'::text, 1),
           (9102, 1::int8, 'new_message'::text, 1),
           (9103, 1::int8, 'new_message'::text, 1)$$,
  'a message sent is a new_message for every member, the sender too'
);

select results_eq(
  $$select user_id, (payload ->> 'outgoing')::boolean, (payload ->> 'mentions_me')::boolean
    from public.user_updates where user_id between 9101 and 9103 order by user_id$$,
  $$values (9101, true, false), (9102, false, false), (9103, false, true)$$,
  'outgoing for the sender, mentions_me for the member a MENTION span names'
);

select is(
  (select payload -> 'message' ->> 'client_message_id' from public.user_updates
   where user_id = 9101 and pts = 1),
  'c-1',
  'the message carries its client_message_id (the sender''s echo)'
);

select results_eq(
  $$select user_id, unread_count, unread_mentions from public.chat_members
    where chat_id = 9101 order by user_id$$,
  $$values (9101, 0, 0), (9102, 1, 0), (9103, 1, 1)$$,
  'incoming messages count as unread for the others, mentions for the mentioned'
);

select results_eq(
  $$select user_id, (payload -> 'counters' ->> 'unread_count')::int4,
      (payload -> 'counters' ->> 'unread_mentions')::int4
    from public.user_updates where user_id between 9101 and 9103 order by user_id$$,
  $$values (9101, 0, 0), (9102, 1, 0), (9103, 1, 1)$$,
  'each new_message carries its member''s counters after it'
);

-- A reply mentions the sender of the message it replies to.
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, reply_to_id, flags)
values (9101, 2, 9102, now(), now(), 'Reply to A', 1, 128);

select results_eq(
  $$select (payload ->> 'mentions_me')::boolean, (payload -> 'counters' ->> 'unread_mentions')::int4
    from public.user_updates where user_id = 9101 and pts = 2$$,
  $$values (true, 1)$$,
  'a reply mentions the replied message''s sender'
);

-- --- Edits ----------------------------------------------------------------

update public.messages set content = 'Hi C!', flags = flags | 1
where chat_id = 9101 and id = 1;

select results_eq(
  $$select user_id, kind, payload -> 'message' ->> 'content' from public.user_updates
    where user_id between 9101 and 9103 and kind = 'edit_message' order by user_id$$,
  $$values (9101, 'edit_message'::text, 'Hi C!'::text),
           (9102, 'edit_message'::text, 'Hi C!'::text),
           (9103, 'edit_message'::text, 'Hi C!'::text)$$,
  'an edit is an edit_message for every member'
);

update public.messages set last_edit_id = 'e-1' where chat_id = 9101 and id = 1;

select is(
  (select count(*) from public.user_updates where user_id = 9102 and kind = 'edit_message'),
  1::int8,
  'an update that changes nothing shown appends nothing'
);

-- --- Deletes --------------------------------------------------------------

update public.messages set flags = flags | 2, content = '' where chat_id = 9101 and id = 2;

select results_eq(
  $$select user_id, payload -> 'ids', (payload ->> 'top_changed')::boolean,
      (payload -> 'new_top' ->> 'id')::int4
    from public.user_updates where kind = 'delete_messages' and user_id between 9101 and 9103
    order by user_id$$,
  $$values (9101, '[2]'::jsonb, true, 1), (9102, '[2]'::jsonb, true, 1),
           (9103, '[2]'::jsonb, true, 1)$$,
  'a soft delete of the top is a delete_messages for every member, with the new top'
);

select results_eq(
  $$select user_id, unread_count, unread_mentions from public.chat_members
    where chat_id = 9101 order by user_id$$,
  $$values (9101, 0, 0), (9102, 1, 0), (9103, 1, 1)$$,
  'a deleted unread message leaves the counters (the reply''s mention too)'
);

update public.messages set content = 'still gone' where chat_id = 9101 and id = 2;

select is(
  (select count(*) from public.user_updates where user_id = 9101 and kind in ('delete_messages', 'edit_message') and message_id = 2),
  1::int8,
  'a message deleted already appends nothing more'
);

-- A removed row (not a soft delete) is a delete too, its mention uncounted.
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, rich_content)
values (9101, 3, 9102, now(), now(), 'C again',
  '[{"text":"C","style":128,"meta":{"user_id":9103}}]');

select is(
  (select unread_mentions from public.chat_members where chat_id = 9101 and user_id = 9103),
  2,
  'a second mention counts'
);

delete from public.messages where chat_id = 9101 and id = 3;

select results_eq(
  $$select u.kind, cm.unread_count, cm.unread_mentions
    from public.user_updates u
    join public.chat_members cm on cm.chat_id = u.chat_id and cm.user_id = u.user_id
    where u.user_id = 9103 and u.message_id = 3 and u.kind = 'delete_messages'$$,
  $$values ('delete_messages'::text, 1, 1)$$,
  'a removed message is a delete_messages and leaves the counters'
);

-- --- Read marks -----------------------------------------------------------

-- As update_read_state writes it.
insert into public.chat_read_state (chat_id, user_id, last_read_message_id, write_tag)
values (9101, 9103, 1, 'tag');

select results_eq(
  $$select kind, (payload ->> 'max_id')::int4, (payload ->> 'still_unread_count')::int4,
      (payload -> 'counters' ->> 'unread_mentions')::int4
    from public.user_updates where user_id = 9103 order by pts desc limit 1$$,
  $$values ('read_inbox'::text, 1, 0, 0)$$,
  'a read mark is a read_inbox for the reader, with the unread left'
);

select results_eq(
  $$select user_id, kind, (payload ->> 'max_id')::int4 from public.user_updates
    where kind = 'read_outbox' and user_id between 9101 and 9103 order by user_id$$,
  $$values (9101, 'read_outbox'::text, 1)$$,
  'only a member with a message of theirs newly read hears read_outbox'
);

select results_eq(
  $$select user_id, read_inbox_max_id, read_outbox_max_id from public.chat_members
    where chat_id = 9101 order by user_id$$,
  $$values (9101, 0, 1), (9102, 0, 1), (9103, 1, 0)$$,
  'the reader''s inbox mark and the others'' outbox marks rise'
);

update public.chat_read_state set last_read_message_id = 1, write_tag = 'again'
where chat_id = 9101 and user_id = 9103;

select is(
  (select count(*) from public.user_updates where user_id = 9103 and kind = 'read_inbox'),
  1::int8,
  'a read mark that does not rise appends nothing'
);

-- --- The counter ----------------------------------------------------------

select ok(
  (select bool_and(pts = n) from (
    select pts, row_number() over (partition by user_id order by pts) as n
    from public.user_updates where user_id between 9101 and 9103
  ) t),
  'each user''s log runs 1, 2, 3, … without a hole'
);

savepoint lost_write;
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9102, 1, 9101, now(), now(), 'never sent');
rollback to savepoint lost_write;
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9102, 1, 9101, now(), now(), 'sent');

select ok(
  (select bool_and(pts = n) from (
    select pts, row_number() over (partition by user_id order by pts) as n
    from public.user_updates where user_id between 9101 and 9103
  ) t)
  and (select pts from public.user_sync_state where user_id = 9101)
    = (select max(pts) from public.user_updates where user_id = 9101),
  'a write rolled back leaves no hole'
);

-- --- As a signed-in user --------------------------------------------------

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009102","role":"authenticated"}', true);
set local role authenticated;

select is(
  (select count(distinct user_id) from public.user_updates),
  1::int8,
  'a user reads only their own log'
);

select is(
  (select count(*) from public.chat_members),
  2::int8,
  'a user reads only their own memberships'
);

select throws_ok(
  $$insert into public.user_updates (user_id, pts, kind) values (9102, 999, 'draft')$$,
  '42501', null,
  'a user cannot write the log'
);

select throws_ok(
  $$update public.chat_members set unread_count = 0 where user_id = 9102$$,
  '42501', null,
  'a user cannot write the counters'
);

select throws_ok(
  $$select public.append_user_update(array[9102], 'draft', 9101, null, '{}')$$,
  '42501', null,
  'a user cannot call the log''s writer'
);

select is(
  public.save_draft(9101, '{"text":"later"}') ->> 'text',
  'later',
  'save_draft answers the draft'
);

select results_eq(
  $$select kind, payload -> 'draft' ->> 'text', (payload -> 'draft' ->> 'date') is not null
    from public.user_updates order by pts desc limit 1$$,
  $$values ('draft'::text, 'later'::text, true)$$,
  'save_draft appends a draft with its server date'
);

select is(
  public.save_draft(9101, null),
  null::jsonb,
  'save_draft(null) clears the draft'
);

select results_eq(
  $$select kind, payload -> 'draft' from public.user_updates order by pts desc limit 1$$,
  $$values ('draft'::text, 'null'::jsonb)$$,
  'a cleared draft is a draft update with null'
);

select throws_ok(
  $$select public.save_draft(9101, '{"text": 5}')$$,
  '22023', null,
  'a draft without a text is refused'
);

select is(
  public.update_chat_settings(9101, '{"folder": 1, "muted_until": 2000000000}') ->> 'folder',
  '1',
  'update_chat_settings answers the list entry'
);

select results_eq(
  $$select kind, (payload -> 'dialog' ->> 'folder')::int4, (payload -> 'dialog' ->> 'muted_until')::int8
    from public.user_updates order by pts desc limit 1$$,
  $$values ('chat_summary'::text, 1, 2000000000::int8)$$,
  'a settings change is a chat_summary with the entry'
);

select throws_ok(
  $$select public.update_chat_settings(9101, '{"colour": 1}')$$,
  '22023', null,
  'an unknown setting is refused'
);

select is(
  public.set_pinned_chats(array[9102, 9101]),
  '[9102, 9101]'::jsonb,
  'set_pinned_chats answers the order'
);

select results_eq(
  $$select kind, payload -> 'chat_ids' from public.user_updates
    where kind = 'pinned_order'$$,
  $$values ('pinned_order'::text, '[9102, 9101]'::jsonb)$$,
  'pinning two chats in one call appends one pinned_order'
);

select throws_ok(
  $$select public.set_pinned_chats(array[1])$$,
  '42501', null,
  'pinning a chat the user is not in is refused'
);

select is(
  public.read_history(9101, 99) ->> 'read_inbox_max_id',
  '2',
  'read_history clamps the mark to the newest message'
);

reset role;

select is(
  (select last_read_message_id from public.chat_read_state where chat_id = 9101 and user_id = 9102),
  2,
  'read_history writes chat_read_state too'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009102","role":"authenticated"}', true);
set local role authenticated;

select throws_ok(
  $$select public.read_history(1, 1)$$,
  '42501', null,
  'reading a chat the user is not in is refused'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009109","role":"authenticated"}', true);

select throws_ok(
  $$select public.save_draft(9101, null)$$,
  '28000', null,
  'a signed-in caller bound to no user is not_registered'
);

reset role;

insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9102, 2, 9102, now(), now(), 'newer');
update public.messages set flags = flags | 2 where chat_id = 9102 and id = 1;

select results_eq(
  $$select (payload ->> 'top_changed')::boolean, (payload -> 'new_top' ->> 'id')::int4
    from public.user_updates where user_id = 9102 and chat_id = 9102 and kind = 'delete_messages'$$,
  $$values (false, 2)$$,
  'deleting a message below the top leaves the top'
);

-- --- Chats and membership -------------------------------------------------

update public.chats set title = 'Renamed' where id = 9101;

select results_eq(
  $$select user_id, payload -> 'dialog' ->> 'title' from public.user_updates
    where kind = 'chat_summary' and payload -> 'dialog' ->> 'title' = 'Renamed'
    order by user_id$$,
  $$values (9101, 'Renamed'::text), (9102, 'Renamed'::text), (9103, 'Renamed'::text)$$,
  'a new title is a chat_summary for every member'
);

delete from public.chat_members where chat_id = 9101 and user_id = 9103;

select results_eq(
  $$select kind, chat_id, payload -> 'counters' from public.user_updates
    where user_id = 9103 order by pts desc limit 1$$,
  $$values ('chat_removed'::text, 9101, 'null'::jsonb)$$,
  'leaving a chat is a chat_removed'
);

select is(
  (select member_count from public.chats where id = 9101),
  2,
  'leaving uncounts the member'
);

-- --- Retention ------------------------------------------------------------

update public.user_updates set at = now() - interval '31 days'
where user_id = 9101 and pts <= 3;

select is(
  public.purge_user_updates(interval '30 days'),
  3::int8,
  'purge_user_updates drops the rows older than the window'
);

select is(
  (select purged_pts from public.user_sync_state where user_id = 9101),
  3::int8,
  'and moves the user''s horizon to the newest pts it dropped'
);

select ok(
  exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'user_updates'
  ),
  'user_updates is in the supabase_realtime publication'
);

select ok(
  not has_function_privilege('anon', 'public.join_demo(int4)', 'execute'),
  'anon cannot call join_demo'
);

select * from finish();
rollback;
