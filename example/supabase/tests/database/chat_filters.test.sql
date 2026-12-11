-- Chat filters and contacts: save, delete, reorder, pin within a filter,
-- one filters update per change and none for a no-op, the limits, chats
-- the caller is not in passed over, a chat left leaving its filters; the
-- contact and bot flags of a direct chat's entry, a contact's change
-- logging that chat; RLS and grants.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(40);

-- Me (9401), a friend (9402), a bot (9403, flags BOT), a stranger (9404).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009401'),
  ('00000000-0000-0000-0000-000000009404');
insert into public.users (id, auth_id, first_name, flags) values
  (9401, '00000000-0000-0000-0000-000000009401', 'Me', 0),
  (9402, null, 'Friend', 0),
  (9403, null, 'Helper', 2),
  (9404, '00000000-0000-0000-0000-000000009404', 'Stranger', 0);
-- Direct chats with the friend (9411) and the bot (9412), two groups
-- (9413, 9414), a group I am not in (9415).
insert into public.chats (id, kind, title) values
  (9411, 0, null), (9412, 0, null), (9413, 1, 'G1'), (9414, 1, 'G2'),
  (9415, 1, 'Other');
insert into public.chat_members (chat_id, user_id) values
  (9411, 9401), (9411, 9402),
  (9412, 9401), (9412, 9403),
  (9413, 9401), (9414, 9401),
  (9415, 9404);

delete from public.user_updates where user_id = 9401;
update public.user_sync_state set pts = 0 where user_id = 9401;

create temp table seen (n int4);
grant all on seen to authenticated;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009401","role":"authenticated"}', true);
set local role authenticated;

-- --- Filters -------------------------------------------------------------------

select is(public.get_chat_filters(), '[]'::jsonb, 'no filters at first');

select is(
  public.save_chat_filter('{"id": 2, "title": " Work ", "include_kinds": ["groups"],
    "exclude_muted": true, "always": [9411, 9415], "never": [9413, 9411],
    "pinned": [9414, 9414]}'::jsonb),
  '[{"id": 2, "title": "Work", "include_kinds": ["groups"], "exclude_muted": true,
     "exclude_read": false, "exclude_archived": false, "always": [9411],
     "never": [9413], "pinned": [9414]}]'::jsonb,
  'a new filter: canonical sets, a chat I am not in passed over, the title trimmed'
);
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'filters'),
  1, 'the save logs one filters update'
);
select is(
  (select payload -> 'filters' from public.user_updates
   where user_id = 9401 and kind = 'filters' order by pts desc limit 1),
  public.get_chat_filters(),
  'the update carries the whole list'
);
select ok(
  (select chat_id is null from public.user_updates
   where user_id = 9401 and kind = 'filters' order by pts desc limit 1),
  'a filters update names no chat'
);

select public.save_chat_filter('{"id": 2, "title": "Work", "include_kinds": ["groups"],
  "exclude_muted": true, "always": [9411], "never": [9413], "pinned": [9414]}'::jsonb);
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'filters'),
  1, 'saving it as it is logs nothing'
);

select public.save_chat_filter('{"id": 5, "title": "Bots", "include_kinds": ["bots"]}'::jsonb);
select public.save_chat_filter('{"id": 3, "title": "People", "include_kinds": ["contacts", "non_contacts"]}'::jsonb);
select is(
  (select jsonb_agg(f -> 'id') from jsonb_array_elements(public.get_chat_filters()) f),
  '[2, 5, 3]'::jsonb, 'new filters go last'
);

select is(
  (select jsonb_agg(f -> 'id') from jsonb_array_elements(public.reorder_chat_filters(array[3, 2, 99])) f),
  '[5, 3, 2]'::jsonb, 'reorder: the unnamed first, the named in order, an unknown id passed over'
);
insert into seen select count(*) from public.user_updates where user_id = 9401 and kind = 'filters';
select public.reorder_chat_filters(array[3, 2]);
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'filters'),
  (select n from seen), 'the same order again logs nothing'
);

select is(
  (select jsonb_agg(f -> 'id') from jsonb_array_elements(public.delete_chat_filter(5)) f),
  '[3, 2]'::jsonb, 'delete'
);
select is(
  (select array_agg(position order by position) from public.chat_filters where user_id = 9401),
  array[0, 1], 'the others renumbered'
);
truncate seen;
insert into seen select count(*) from public.user_updates where user_id = 9401 and kind = 'filters';
select public.delete_chat_filter(5);
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'filters'),
  (select n from seen), 'deleting a deleted filter logs nothing'
);

-- --- Pins within a filter --------------------------------------------------------

select is(
  (select f -> 'pinned' from jsonb_array_elements(public.pin_in_filter(2, 9413, true)) f where (f ->> 'id')::int = 2),
  '[9413, 9414]'::jsonb, 'a pin goes on top'
);
select is(
  (select f -> 'never' from jsonb_array_elements(public.get_chat_filters()) f where (f ->> 'id')::int = 2),
  '[]'::jsonb, 'a pinned chat leaves never'
);
truncate seen;
insert into seen select count(*) from public.user_updates where user_id = 9401 and kind = 'filters';
select public.pin_in_filter(2, 9413, true);
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'filters'),
  (select n from seen), 'pinning a pinned chat logs nothing'
);
select is(
  (select f -> 'pinned' from jsonb_array_elements(public.reorder_filter_pinned(2, array[9414, 9411, 9413])) f where (f ->> 'id')::int = 2),
  '[9414, 9413]'::jsonb, 'reorder the pins; a chat not pinned is passed over'
);
select is(
  (select f from jsonb_array_elements(public.pin_in_filter(2, 9414, false)) f where (f ->> 'id')::int = 2)
    - 'title' - 'include_kinds' - 'exclude_muted' - 'exclude_read' - 'exclude_archived' - 'id',
  '{"always": [9411], "never": [], "pinned": [9413]}'::jsonb,
  'an unpin takes the chat out of the filter''s named chats'
);
select throws_ok(
  $$select public.pin_in_filter(42, 9413, true)$$,
  'P0002', 'filter_not_found', 'pinning in an unknown filter is refused'
);
select throws_ok(
  $$select public.pin_in_filter(2, 9415, true)$$,
  '42501', null, 'pinning a chat I am not in is refused'
);

-- --- Limits and malformed filters -----------------------------------------------------

select throws_ok(
  $$select public.save_chat_filter('{"id": 7, "title": "Much too long title"}'::jsonb)$$,
  '22023', null, 'a title past 12 characters is refused'
);
select throws_ok(
  $$select public.save_chat_filter('{"id": 1, "title": "One"}'::jsonb)$$,
  '22023', null, 'an id below 2 is refused'
);
select throws_ok(
  $$select public.save_chat_filter('{"id": 7, "title": "X", "include_kinds": ["robots"]}'::jsonb)$$,
  '22023', null, 'an unknown kind is refused'
);
select public.save_chat_filter(format('{"id": %s, "title": "F%s"}', i, i)::jsonb)
from generate_series(10, 17) i;
select is(
  (select count(*)::int from public.chat_filters where user_id = 9401), 10,
  'ten filters'
);
select throws_ok(
  $$select public.save_chat_filter('{"id": 30, "title": "Eleventh"}'::jsonb)$$,
  '22023', 'filter_limit', 'an eleventh is refused'
);
select lives_ok(
  $$select public.save_chat_filter('{"id": 10, "title": "Renamed"}'::jsonb)$$,
  'an edit at the limit lives'
);

-- --- Contacts ------------------------------------------------------------------------

-- user_dialogs is the server's own: read as the owner.
reset role;
select is(
  (select d.dialog -> 'contact' from public.user_dialogs(9401, array[9411]) d),
  'false'::jsonb, 'a direct chat with someone not a contact'
);
select is(
  (select d.dialog -> 'bot' from public.user_dialogs(9401, array[9412]) d),
  'true'::jsonb, 'a direct chat with a bot'
);
select is(
  (select d.dialog -> 'contact' from public.user_dialogs(9401, array[9413]) d),
  'false'::jsonb, 'a group is no contact'
);
set local role authenticated;

truncate seen;
insert into seen select count(*) from public.user_updates where user_id = 9401 and kind = 'chat_summary' and chat_id = 9411;
select ok(public.add_contact(9402), 'add a contact');
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'chat_summary' and chat_id = 9411),
  (select n + 1 from seen), 'the direct chat with them is logged'
);
select is(
  (select payload -> 'dialog' -> 'contact' from public.user_updates
   where user_id = 9401 and kind = 'chat_summary' and chat_id = 9411 order by pts desc limit 1),
  'true'::jsonb, 'its entry says contact'
);
select ok(not public.add_contact(9402), 'adding twice changes nothing');
select is(
  public.get_contacts() -> 0 -> 'user_id', '9402'::jsonb, 'get_contacts lists them'
);
select ok(public.remove_contact(9402), 'remove a contact');
reset role;
select is(
  (select d.dialog -> 'contact' from public.user_dialogs(9401, array[9411]) d),
  'false'::jsonb, 'no longer a contact'
);
set local role authenticated;
select throws_ok(
  $$select public.add_contact(9401)$$,
  'P0002', 'contact_not_found', 'I am not my own contact'
);

-- --- A chat left leaves the filters -----------------------------------------------------

reset role;
truncate seen;
insert into seen select count(*) from public.user_updates where user_id = 9401 and kind = 'filters';
delete from public.chat_members where chat_id = 9411 and user_id = 9401;
select is(
  (select count(*)::int from public.chat_filter_chats where user_id = 9401 and chat_id = 9411),
  0, 'the chat left is out of every filter'
);
select is(
  (select count(*)::int from public.user_updates where user_id = 9401 and kind = 'filters'),
  (select n + 1 from seen), 'and the filters are logged'
);

-- --- RLS and grants ----------------------------------------------------------------

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009404","role":"authenticated"}', true);
set local role authenticated;
select is(
  (select count(*)::int from public.chat_filters), 0,
  'another user sees none of my filters'
);
reset role;
select ok(
  not has_function_privilege('anon', 'public.save_chat_filter(jsonb)', 'execute'),
  'anon cannot call save_chat_filter'
);

select * from finish();
rollback;
