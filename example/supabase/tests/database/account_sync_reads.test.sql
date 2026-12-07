-- What a device reads to catch up: get_state, get_difference (complete,
-- slices, too long), load_dialogs (order, pages), get_peer_dialogs.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(31);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009201'),
  ('00000000-0000-0000-0000-000000009209');
insert into public.users (id, auth_id, first_name, last_name) values
  (9201, '00000000-0000-0000-0000-000000009201', 'Sam', null),
  (9202, null, 'Pat', 'Lee');
insert into public.chats (id, kind, title, created_at) values
  (9201, 1, 'A', now()), (9202, 1, 'B', now()), (9203, 1, 'Pinned', now()),
  (9204, 1, 'Drafted', now()), (9205, 1, 'E', now()),
  (9206, 0, null, now() - interval '10 hours');
insert into public.chat_members (chat_id, user_id)
select c, u from unnest(array[9201, 9202, 9203, 9204, 9205, 9206]) c, unnest(array[9201, 9202]) u;

-- Top messages an hour apart: A newest, then B, E, Pinned, Drafted; the
-- direct chat (9206) has none and dates from its creation, oldest.
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
values
  (9201, 1, 9202, now() - interval '1 hour', now(), 'a'),
  (9202, 1, 9202, now() - interval '2 hours', now(), 'b'),
  (9205, 1, 9202, now() - interval '3 hours', now(), 'e'),
  (9203, 1, 9202, now() - interval '5 hours', now(), 'p'),
  (9204, 1, 9202, now() - interval '6 hours', now(), 'd');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009201","role":"authenticated"}', true);
set local role authenticated;

select public.set_pinned_chats(array[9203]);
select public.save_draft(9204, '{"text":"soon"}');

-- --- get_state ------------------------------------------------------------

select results_eq(
  $$select (s ->> 'user_id')::int4, (s ->> 'pts')::int8, (s ->> 'date') is not null
    from (select public.get_state() s) t$$,
  $$select 9201, (select max(pts) from public.user_updates), true$$,
  'get_state answers the caller''s id, newest pts and the server time'
);

-- --- load_dialogs ---------------------------------------------------------

select is(
  (select jsonb_agg(d -> 'chat_id') from jsonb_array_elements(public.load_dialogs(10) -> 'dialogs') d),
  '[9203, 9204, 9201, 9202, 9205, 9206]'::jsonb,
  'the list: pinned first, then the newest (a fresh draft counts), then by chat id'
);

create temp table pages (n int4, token text, ids jsonb) on commit drop;
grant all on pages to public;
insert into pages
select 1, p ->> 'next_page_token', (select jsonb_agg(d -> 'chat_id') from jsonb_array_elements(p -> 'dialogs') d)
from (select public.load_dialogs(2) p) t;
insert into pages
select 2, p ->> 'next_page_token', (select jsonb_agg(d -> 'chat_id') from jsonb_array_elements(p -> 'dialogs') d)
from (select public.load_dialogs(2, (select token from pages where n = 1)) p) t;
insert into pages
select 3, p ->> 'next_page_token', (select jsonb_agg(d -> 'chat_id') from jsonb_array_elements(p -> 'dialogs') d)
from (select public.load_dialogs(2, (select token from pages where n = 2)) p) t;

select results_eq(
  $$select n, ids, token is null from pages order by n$$,
  $$values (1, '[9203, 9204]'::jsonb, false), (2, '[9201, 9202]'::jsonb, false),
           (3, '[9205, 9206]'::jsonb, true)$$,
  'pages of at most the limit follow each other by their tokens; the last has none'
);

select is(
  (select jsonb_agg(d -> 'chat_id') from jsonb_array_elements(
    public.load_dialogs(1, public.load_dialogs(1) ->> 'next_page_token') -> 'dialogs') d),
  '[9204]'::jsonb,
  'a page that ends among the pinned chats goes on past them'
);

select is(
  (public.load_dialogs(10) -> 'state' ->> 'pts')::int8,
  (public.get_state() ->> 'pts')::int8,
  'load_dialogs answers the state in the same snapshot'
);

select results_eq(
  $$select d ->> 'title', (d ->> 'unread_count')::int4, (d -> 'top_message' ->> 'content_preview'),
      (d ->> 'pinned_rank')::int4, d -> 'draft' ->> 'text', (d ->> 'order_date')::int8 > 0
    from jsonb_array_elements(public.load_dialogs(10) -> 'dialogs') d
    where (d ->> 'chat_id')::int4 in (9203, 9204)
    order by d ->> 'chat_id'$$,
  $$values ('Pinned'::text, 1, 'p'::text, 1, null::text, true),
           ('Drafted'::text, 1, 'd'::text, null::int4, 'soon'::text, true)$$,
  'a dialog has the chat, its top message, the counters, pinned rank and draft'
);

select results_eq(
  $$select d ->> 'title', (d ->> 'peer_id')::int4
    from jsonb_array_elements(public.load_dialogs(10) -> 'dialogs') d
    where (d ->> 'chat_id')::int4 = 9206$$,
  $$values ('Pat Lee'::text, 9202)$$,
  'a direct chat without a title takes its other member''s name'
);

select throws_ok(
  $$select public.load_dialogs(10, 'x:1')$$,
  '22023', null,
  'a token this server did not make is refused'
);

select throws_ok(
  $$select public.load_dialogs(0)$$,
  '22023', null,
  'a page holds 1 to 500 dialogs'
);

-- --- get_peer_dialogs -----------------------------------------------------

select is(
  (select jsonb_agg(d -> 'chat_id') from jsonb_array_elements(
    public.get_peer_dialogs(array[9205, 9201, 1]) -> 'dialogs') d),
  '[9201, 9205]'::jsonb,
  'get_peer_dialogs answers the caller''s chats among them, in list order'
);

select ok(
  public.get_peer_dialogs(array[9201]) ? 'state',
  'get_peer_dialogs answers the state too'
);

select throws_ok(
  $$select public.get_peer_dialogs(array[]::int4[])$$,
  '22023', null,
  'get_peer_dialogs needs 1 to 100 chats'
);

-- --- get_difference -------------------------------------------------------

reset role;
delete from public.user_updates where user_id = 9201;
update public.user_sync_state set pts = 0, purged_pts = 0 where user_id = 9201;
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)
select 9201, i, 9202, now() - interval '1 hour', now(), 'm' || i
from generate_series(2, 6) i;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009201","role":"authenticated"}', true);
set local role authenticated;

select is(
  public.get_difference(5) - 'state',
  '{"updates": [], "slice": false, "too_long": false}'::jsonb,
  'from the present pts: no updates'
);

select results_eq(
  $$select (u ->> 'pts')::int8, u ->> 'kind', (u ->> 'message_id')::int4
    from jsonb_array_elements(public.get_difference(0) -> 'updates') u$$,
  $$values (1::int8, 'new_message'::text, 2), (2::int8, 'new_message'::text, 3),
           (3::int8, 'new_message'::text, 4), (4::int8, 'new_message'::text, 5),
           (5::int8, 'new_message'::text, 6)$$,
  'every update after the pts, oldest first'
);

select is(
  public.get_difference(0) -> 'state' -> 'pts',
  '5'::jsonb,
  'a complete difference answers the present pts'
);

select is(
  (select array_agg(k order by k) from jsonb_object_keys(public.get_difference(0) -> 'updates' -> 0) k),
  array['at', 'chat_id', 'kind', 'message_id', 'payload', 'pts', 'pts_count'],
  'an update is the log row as Realtime sends it, without user_id'
);

select results_eq(
  $$select (d -> 'state' ->> 'pts')::int8, (d ->> 'slice')::boolean, jsonb_array_length(d -> 'updates')
    from (select public.get_difference(0, 2) d) t$$,
  $$values (2::int8, true, 2)$$,
  'past the limit: a slice up to its last update'
);

select results_eq(
  $$select (d -> 'state' ->> 'pts')::int8, (d ->> 'slice')::boolean
    from (select public.get_difference(2, 2) d) t
    union all
    select (d -> 'state' ->> 'pts')::int8, (d ->> 'slice')::boolean
    from (select public.get_difference(4, 2) d) t$$,
  $$values (4::int8, true), (5::int8, false)$$,
  'slices go on from the state each answered until the last'
);

select results_eq(
  $$select (d ->> 'too_long')::boolean, d -> 'updates', (d -> 'state' ->> 'pts')::int8
    from (select public.get_difference(0, 200, 4) d) t$$,
  $$values (true, '[]'::jsonb, 5::int8)$$,
  'more updates than the total limit: too long, with the present state'
);

select is(
  (public.get_difference(0, 200, 5) ->> 'too_long')::boolean,
  false,
  'as many as the total limit: listed'
);

select is(
  (public.get_difference(6) ->> 'too_long')::boolean,
  true,
  'a pts ahead of the server''s: too long'
);

reset role;
update public.user_sync_state set purged_pts = 3 where user_id = 9201;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009201","role":"authenticated"}', true);
set local role authenticated;

select is(
  (public.get_difference(2) ->> 'too_long')::boolean,
  true,
  'a pts behind the purge horizon: too long'
);

select is(
  jsonb_array_length(public.get_difference(3) -> 'updates'),
  2,
  'a pts at the horizon: still listed'
);

select throws_ok(
  $$select public.get_difference(-1)$$,
  '22023', null,
  'a negative pts is refused'
);

select throws_ok(
  $$select public.get_difference(0, 0)$$,
  '22023', null,
  'a limit below 1 is refused'
);

select throws_ok(
  $$select public.get_difference(0, 1001)$$,
  '22023', null,
  'a limit above 1000 is refused'
);

select throws_ok(
  $$select public.get_difference(0, 10, 0)$$,
  '22023', null,
  'a total limit below 1 is refused'
);

-- --- Who may call ---------------------------------------------------------

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009209","role":"authenticated"}', true);

select throws_ok(
  $$select public.get_difference(0)$$,
  '28000', null,
  'a caller bound to no user is not_registered'
);

select ok(
  (public.join_demo() ->> 'user_id')::int4 >= 1000,
  'join_demo makes a new user for a new sign-in'
);

select ok(
  exists (select 1 from public.chat_members where chat_id = 9201)
    and (select unread_count from public.chat_members where chat_id = 9201) = 0,
  'a new user joins the group chats, read up to their newest message'
);

reset role;

select ok(
  not has_function_privilege('anon', 'public.get_difference(int8, int4, int4)', 'execute'),
  'anon cannot call get_difference'
);

select * from finish();
rollback;
