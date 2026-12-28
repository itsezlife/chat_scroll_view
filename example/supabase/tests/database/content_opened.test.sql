-- What was opened: who marks it, who is told, and what a member reads back.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(19);

-- A (9701), B (9702) and C (9703) in a group (9701); D (9704) not in it.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009701'),
  ('00000000-0000-0000-0000-000000009702'),
  ('00000000-0000-0000-0000-000000009703'),
  ('00000000-0000-0000-0000-000000009704');
insert into public.users (id, auth_id) values
  (9701, '00000000-0000-0000-0000-000000009701'),
  (9702, '00000000-0000-0000-0000-000000009702'),
  (9703, '00000000-0000-0000-0000-000000009703'),
  (9704, '00000000-0000-0000-0000-000000009704');
insert into public.chats (id, kind, title) values (9701, 1, 'Group');
insert into public.chat_members (chat_id, user_id) values
  (9701, 9701), (9701, 9702), (9701, 9703);
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content) values
  (9701, 1, 9701, now(), now(), 'by A'),
  (9701, 2, 9701, now(), now(), 'by A too'),
  (9701, 3, 9703, now(), now(), 'by C'),
  (9701, 4, 9702, now(), now(), 'by B'),
  (9701, 5, 9701, now(), now(), 'gone');
update public.messages set flags = 2 where chat_id = 9701 and id = 5;

create function pg_temp.act_as(p_user int4) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object(
    'sub', '00000000-0000-0000-0000-00000000' || p_user, 'role', 'authenticated'
  )::text, true);
$$;

create function pg_temp.forget() returns void language sql as $$
  delete from public.user_updates where user_id between 9701 and 9704;
$$;

-- --- Opening -----------------------------------------------------------------

select pg_temp.forget();
select pg_temp.act_as(9702);
create temp table before_it as
  select id, changed_at from public.messages where chat_id = 9701;

select is(
  public.open_content(9701, array[3, 2, 1, 4, 5, 99]),
  '{"ids": [1, 2, 3]}'::jsonb,
  'the messages of others that are there are opened; one''s own, a deleted and an unknown one are not'
);

select results_eq(
  $$select user_id, kind, chat_id, payload -> 'ids' from public.user_updates
    where user_id between 9701 and 9704 order by user_id$$,
  $$values (9701, 'content_opened'::text, 9701, '[1, 2]'::jsonb),
           (9702, 'content_opened'::text, 9701, '[1, 2, 3]'::jsonb),
           (9703, 'content_opened'::text, 9701, '[3]'::jsonb)$$,
  'the opener is told of all, each sender of their own'
);

select results_eq(
  $$select m.id from public.messages m join before_it b using (id)
    where m.chat_id = 9701 and m.changed_at > b.changed_at order by m.id$$,
  $$values (1), (2), (3)$$,
  'a client without the log catches up on them by the chat'
);

select is(
  (select count(*) from public.messages m
   where m.chat_id = 9701 and m.id in (1, 2, 3) and m.updated_at <> m.created_at),
  0::int8,
  'opening is no edit'
);

select pg_temp.forget();

select is(
  public.open_content(9701, array[1, 2]),
  '{"ids": []}'::jsonb,
  'what was opened before is not opened again'
);

select is(
  (select count(*) from public.user_updates where user_id between 9701 and 9704),
  0::int8,
  'and nobody is told of it'
);

-- --- Reading it back ---------------------------------------------------------

select is(
  public.get_opened_content(9701, array[1, 2, 3, 4]),
  '[1, 2, 3]'::jsonb,
  'the opener reads what they opened'
);

select pg_temp.act_as(9701);
select is(
  public.get_opened_content(9701, array[1, 2, 3, 4]),
  '[1, 2]'::jsonb,
  'a sender reads which of theirs somebody opened'
);

select pg_temp.act_as(9703);
select is(
  public.get_opened_content(9701, array[1, 2, 3, 4]),
  '[3]'::jsonb,
  'another member has not opened what one of them did'
);

select is(
  public.open_content(9701, array[1]),
  '{"ids": [1]}'::jsonb,
  'and opens it for themselves'
);

select results_eq(
  $$select user_id, payload -> 'ids' from public.user_updates
    where user_id between 9701 and 9704 order by user_id$$,
  $$values (9703, '[1]'::jsonb)$$,
  'the sender, told already, is not told twice'
);

-- --- An edit, a delete -------------------------------------------------------

select pg_temp.forget();
update public.messages set content = 'edited' where chat_id = 9701 and id = 2;

select results_eq(
  $$select user_id, (payload -> 'content_opened')::boolean, payload ? 'reactions'
    from public.user_updates
    where user_id between 9701 and 9704 and kind = 'edit_message' order by user_id$$,
  $$values (9701, true, true), (9702, true, true), (9703, false, true)$$,
  'an edited message says to each member whether it is opened'
);

update public.messages set flags = 2 where chat_id = 9701 and id = 1;
select is(
  (select count(*) from public.message_opens where chat_id = 9701 and message_id = 1),
  0::int8,
  'a deleted message keeps nothing of it'
);

-- --- Refusals ----------------------------------------------------------------

select throws_ok(
  $$select public.open_content(9701, array[]::int4[])$$,
  '22023', null, 'no ids'
);
select throws_ok(
  $$select public.open_content(9701, array[1, null])$$,
  '22023', null, 'an id that is null'
);

select pg_temp.act_as(9704);
select throws_ok(
  $$select public.open_content(9701, array[1])$$,
  '42501', null, 'not a member: nothing to open'
);
select throws_ok(
  $$select public.get_opened_content(9701, array[1])$$,
  '42501', null, 'nor to read'
);

set local role authenticated;
select throws_ok(
  $$select * from public.message_opens$$,
  '42501', null, 'the table is no client''s'
);
reset role;
set local role anon;
select throws_ok(
  $$select public.open_content(9701, array[1])$$,
  '42501', null, 'nobody signed in opens nothing'
);
reset role;

select * from finish();
rollback;
