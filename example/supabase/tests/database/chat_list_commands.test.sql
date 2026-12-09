-- The chat list's commands: pin_chat (on top, the folder's limit) and
-- delete_chat per kind of chat (for me, for everyone, leave), what each
-- appends to the caller's log and what the list then shows.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(24);

-- Two users; a direct chat (9201), a group (9202), a channel (9203) and
-- five more groups to pin (9211..9215).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009201'),
  ('00000000-0000-0000-0000-000000009202');
insert into public.users (id, auth_id, first_name) values
  (9201, '00000000-0000-0000-0000-000000009201', 'Me'),
  (9202, '00000000-0000-0000-0000-000000009202', 'Ada');
insert into public.chats (id, kind, title) values
  (9201, 0, null), (9202, 1, 'Team'), (9203, 2, 'News'),
  (9211, 1, 'G1'), (9212, 1, 'G2'), (9213, 1, 'G3'), (9214, 1, 'G4'),
  (9215, 1, 'G5');
insert into public.chat_members (chat_id, user_id) values
  (9201, 9201), (9201, 9202), (9202, 9201), (9202, 9202), (9203, 9201),
  (9211, 9201), (9212, 9201), (9213, 9201), (9214, 9201), (9215, 9201);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values
  (9201, 1, 9202, now(), now(), 'hi'),
  (9201, 2, 9202, now(), now(), 'there'),
  (9202, 1, 9202, now(), now(), 'team');

delete from public.user_updates where user_id in (9201, 9202);
update public.user_sync_state set pts = 0 where user_id in (9201, 9202);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009201","role":"authenticated"}', true);
set local role authenticated;

-- --- pin_chat ---------------------------------------------------------------

select is(public.pin_chat(9211, true), '[9211]'::jsonb, 'a pin answers the order');
select is(public.pin_chat(9212, true), '[9212, 9211]'::jsonb, 'a later pin goes on top');
select is(public.pin_chat(9212, true), '[9212, 9211]'::jsonb, 'pinning a pinned chat changes nothing');
select is(
  (select count(*)::int from public.user_updates where user_id = 9201 and kind = 'pinned_order'),
  2,
  'each change appends one pinned_order'
);
select public.pin_chat(9213, true);
select public.pin_chat(9214, true);
select public.pin_chat(9215, true);
select throws_ok(
  $$select public.pin_chat(9202, true)$$,
  '22023',
  'pinned_limit',
  'a sixth pin in the main list is refused'
);
select is(public.pin_chat(9211, false), '[9215, 9214, 9213, 9212]'::jsonb, 'an unpin closes up the order');
select lives_ok($$select public.pin_chat(9202, true)$$, 'under the limit again, the pin goes');
select public.pin_chat(9202, false);

-- --- delete_chat: refusals ----------------------------------------------------

select throws_ok(
  $$select public.delete_chat(9201, 'leave')$$,
  '22023', null, 'a direct chat is not left'
);
select throws_ok(
  $$select public.delete_chat(9202, 'for_everyone')$$,
  '22023', null, 'a group is not deleted for everyone'
);
select throws_ok(
  $$select public.delete_chat(9201, 'whatever')$$,
  '22023', null, 'an unknown how is refused'
);

-- --- delete_chat: for me --------------------------------------------------------

select public.save_draft(9201, '{"text": "draft"}');
select is(
  public.delete_chat(9201, 'for_me'),
  '{"removed": true}'::jsonb,
  'for_me answers removed'
);
select is(
  (select kind from public.user_updates where user_id = 9201 order by pts desc limit 1),
  'chat_removed',
  'and the caller''s last update is chat_removed'
);
reset role; -- user_dialogs is the sync functions' own, not the API's
select ok(
  not exists (select 1 from public.user_dialogs(9201, array[9201])),
  'the chat is out of the caller''s list'
);
select ok(
  exists (select 1 from public.user_dialogs(9202, array[9201])),
  'and still in the other member''s'
);
select results_eq(
  $$select cleared_up_to, read_inbox_max_id, unread_count, draft is null
    from public.chat_members where chat_id = 9201 and user_id = 9201$$,
  $$values (2, 2, 0, true)$$,
  'the history is cleared and read for the caller, the draft gone'
);
select is(
  (select count(*)::int from public.messages where chat_id = 9201 and (flags & 2) = 0),
  2,
  'for_me deletes no message'
);
set local role authenticated;
select lives_ok(
  $$select public.delete_chat(9201, 'for_me')$$,
  'a chat gone already: nothing to do'
);

-- A new message brings the chat back, its top the new one, one unread.
reset role;
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values (9201, 3, 9202, now(), now(), 'back');
select results_eq(
  $$select (dialog -> 'top_message' ->> 'id')::int, (dialog ->> 'unread_count')::int
    from public.user_dialogs(9201, array[9201])$$,
  $$values (3, 1)$$,
  'a new message brings the chat back with only itself unread'
);
set local role authenticated;

-- --- delete_chat: for everyone ------------------------------------------------

select public.delete_chat(9201, 'for_everyone');
select is(
  (select count(*)::int from public.messages where chat_id = 9201 and (flags & 2) = 0),
  0,
  'for_everyone flags every message deleted'
);
reset role; -- another user's log
select ok(
  (select count(*) from public.user_updates
   where user_id = 9202 and chat_id = 9201 and kind = 'delete_messages') >= 3,
  'and the other member hears each delete'
);
set local role authenticated;

-- --- delete_chat: leave ---------------------------------------------------------

select public.delete_chat(9203, 'leave');
select ok(
  not exists (select 1 from public.chat_members where chat_id = 9203 and user_id = 9201),
  'leave removes the membership'
);
select is(
  (select kind from public.user_updates where user_id = 9201 and chat_id = 9203 order by pts desc limit 1),
  'chat_removed',
  'and tells the caller chat_removed'
);
select throws_ok(
  $$select public.delete_chat(9203, 'leave')$$,
  '42501', null, 'a chat left is no longer the caller''s'
);

reset role;
select ok(
  not has_function_privilege('anon', 'public.delete_chat(int4, text)', 'execute'),
  'anon cannot call delete_chat'
);

select * from finish();
rollback;
