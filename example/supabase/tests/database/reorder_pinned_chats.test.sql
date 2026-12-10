-- reorder_pinned_chats: one folder's pinned chats put in a new order, the
-- other folder's ranks kept, chats it does not hold passed over, one
-- pinned_order update per change.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

-- One user; four groups in the main list (9311..9314), one archived (9315).
insert into auth.users (id) values ('00000000-0000-0000-0000-000000009301');
insert into public.users (id, auth_id, first_name) values
  (9301, '00000000-0000-0000-0000-000000009301', 'Me');
insert into public.chats (id, kind, title) values
  (9311, 1, 'G1'), (9312, 1, 'G2'), (9313, 1, 'G3'), (9314, 1, 'G4'),
  (9315, 1, 'G5');
insert into public.chat_members (chat_id, user_id) values
  (9311, 9301), (9312, 9301), (9313, 9301), (9314, 9301), (9315, 9301);
update public.chat_members set folder = 1 where chat_id = 9315 and user_id = 9301;

delete from public.user_updates where user_id = 9301;
update public.user_sync_state set pts = 0 where user_id = 9301;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009301","role":"authenticated"}', true);
set local role authenticated;

select public.pin_chat(9311, true);
select public.pin_chat(9315, true);
select public.pin_chat(9312, true);
select public.pin_chat(9313, true);
-- Pinned now, every folder: 9313, 9312, 9315 (archive), 9311.

select is(
  public.reorder_pinned_chats(0::int2, array[9311, 9313, 9312]),
  '[9311, 9313, 9315, 9312]'::jsonb,
  'the main list takes the order; the archived pin keeps its rank'
);
select is(
  (select count(*)::int from public.user_updates where user_id = 9301 and kind = 'pinned_order'),
  5,
  'the move appends one pinned_order'
);
select is(
  public.reorder_pinned_chats(0::int2, array[9311, 9313, 9312]),
  '[9311, 9313, 9315, 9312]'::jsonb,
  'the same order again changes nothing'
);
select is(
  (select count(*)::int from public.user_updates where user_id = 9301 and kind = 'pinned_order'),
  5,
  'and appends nothing'
);
select is(
  public.reorder_pinned_chats(0::int2, array[9312, 9314, 9311]),
  '[9313, 9312, 9315, 9311]'::jsonb,
  'a pinned chat it does not name goes first; one not pinned is passed over'
);
select ok(
  (select pinned_rank is null from public.chat_members where chat_id = 9314 and user_id = 9301),
  'a move never pins'
);
select is(
  public.reorder_pinned_chats(1::int2, array[9315]),
  '[9313, 9312, 9315, 9311]'::jsonb,
  'the archive alone'
);
select throws_ok(
  $$select public.reorder_pinned_chats(2::int2, array[9311])$$,
  '22023', null, 'an unknown folder is refused'
);

reset role;
select ok(
  not has_function_privilege('anon', 'public.reorder_pinned_chats(int2, int4[])', 'execute'),
  'anon cannot call reorder_pinned_chats'
);

select * from finish();
rollback;
