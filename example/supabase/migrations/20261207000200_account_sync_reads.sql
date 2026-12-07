-- Account sync, part 3: what a device reads to catch up.
--
-- get_state         where the caller's log is now
-- get_difference    the caller's updates after a pts, in slices
-- load_dialogs      the caller's chat list, a page at a time
-- get_peer_dialogs  the list entries of some chats
--
-- Each answers in one statement, so in one snapshot: the state it returns
-- and the rows it lists agree. A plpgsql function marked stable keeps the
-- snapshot of the statement that called it for every query inside (a
-- volatile one would take a new snapshot per query and could pair rows
-- from one moment with a pts from a later one).

create or replace function public.sync_state_json(p_user_id int4)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'pts', coalesce((select s.pts from public.user_sync_state s where s.user_id = p_user_id), 0),
    'date', public.unix_seconds(now())
  );
$$;

-- get_state — { user_id, pts, date }: the caller's newest pts (0 before any
-- update) and the server's time.
create or replace function public.get_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  return jsonb_build_object('user_id', me) || public.sync_state_json(me);
end;
$$;

-- get_difference — the caller's updates after [p_pts].
--
-- { updates, state, slice: false, too_long: false }  every update after
--   p_pts (none when p_pts is the present pts), oldest first; state is the
--   present one.
-- { updates, state, slice: true, too_long: false }    the first [p_limit]
--   of them; state.pts is the last one listed: apply, then ask again from it.
-- { updates: [], state, slice: false, too_long: true } the log cannot
--   answer: p_pts is behind the purge horizon (rows purged after 30 days),
--   more than [p_total_limit] updates follow it (when given: the first
--   difference after a launch), or it is ahead of the server's pts. state
--   is the present one; the device reloads its chat list and starts from it.
--
-- An update is a log row: { pts, pts_count, kind, chat_id, message_id,
-- payload, at }, the shape Realtime sends for an INSERT of user_updates
-- (less user_id).
create or replace function public.get_difference(
  p_pts int8,
  p_limit int4 default 200,
  p_total_limit int4 default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  present int8;
  purged int8;
  rows jsonb;
  listed int4;
  now_s int8 := public.unix_seconds(now());
begin
  if p_pts is null or p_pts < 0 then
    raise exception 'pts must be 0 or more' using errcode = '22023';
  end if;
  if p_limit is null or p_limit < 1 or p_limit > 1000 then
    raise exception 'limit must be 1 to 1000' using errcode = '22023';
  end if;
  if p_total_limit is not null and p_total_limit < 1 then
    raise exception 'total_limit must be 1 or more' using errcode = '22023';
  end if;

  select s.pts, s.purged_pts into present, purged
  from public.user_sync_state s where s.user_id = me;
  present := coalesce(present, 0);
  purged := coalesce(purged, 0);

  if p_pts > present or p_pts < purged
    or (p_total_limit is not null and present - p_pts > p_total_limit) then
    return jsonb_build_object(
      'updates', '[]'::jsonb,
      'state', jsonb_build_object('pts', present, 'date', now_s),
      'slice', false,
      'too_long', true
    );
  end if;

  select
    coalesce(jsonb_agg(to_jsonb(u) - 'user_id' order by u.pts), '[]'::jsonb),
    count(*)
  into rows, listed
  from (
    select *
    from public.user_updates uu
    where uu.user_id = me
      and uu.pts > p_pts
      and uu.pts <= present
    order by uu.pts
    limit p_limit
  ) u;

  if p_pts + listed < present then
    return jsonb_build_object(
      'updates', rows,
      'state', jsonb_build_object('pts', p_pts + listed, 'date', now_s),
      'slice', true,
      'too_long', false
    );
  end if;
  return jsonb_build_object(
    'updates', rows,
    'state', jsonb_build_object('pts', present, 'date', now_s),
    'slice', false,
    'too_long', false
  );
end;
$$;

-- load_dialogs — a page of at most [p_limit] entries of the caller's chat
-- list, in its order: pinned chats by rank, then the rest by order_date
-- (the newer of the top message's date and the draft's) descending, then
-- chat id descending.
--
-- The first page takes no token; a next page takes the next_page_token of
-- the one before. The token is the server's cursor, opaque to a client:
-- "p:<rank>" after a pinned chat, "d:<order_date>:<chat_id>" after another.
-- Answers { dialogs, next_page_token (null on the last page), state }:
-- state is the caller's pts in the same snapshot, so a device without a
-- sync state starts from it with this list.
--
-- A dialog: { chat_id, kind, parent_id, title, peer_id, avatar_url,
-- member_count, top_message: { id, sender_id, created_at, kind, flags,
-- content_preview } | null, unread_count, unread_mentions,
-- read_inbox_max_id, read_outbox_max_id, marked_unread, pinned_rank, folder,
-- muted_until, draft: { text, …, date } | null, order_date }; times in Unix
-- seconds.
create or replace function public.load_dialogs(
  p_limit int4 default 100,
  p_page_token text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  after_rank int4;
  after_date int8;
  after_chat int4;
  page jsonb;
  more boolean;
  last_entry jsonb;
begin
  if p_limit is null or p_limit < 1 or p_limit > 500 then
    raise exception 'limit must be 1 to 500' using errcode = '22023';
  end if;
  if p_page_token ~ '^p:\d{1,9}$' then
    after_rank := split_part(p_page_token, ':', 2)::int4;
  elsif p_page_token ~ '^d:-?\d{1,18}:\d{1,9}$' then
    after_date := split_part(p_page_token, ':', 2)::int8;
    after_chat := split_part(p_page_token, ':', 3)::int4;
  elsif p_page_token is not null then
    raise exception 'page_token is not one of this server''s' using errcode = '22023';
  end if;

  select
    coalesce(jsonb_agg(p.dialog order by p.pinned_rank nulls last, p.order_date desc, p.chat_id desc), '[]'::jsonb),
    count(*) > p_limit
  into page, more
  from (
    select d.dialog, d.pinned_rank, d.order_date, d.chat_id
    from public.user_dialogs(me) d
    where p_page_token is null
      or (after_rank is not null and (d.pinned_rank > after_rank or d.pinned_rank is null))
      or (after_date is not null and d.pinned_rank is null
        and (d.order_date, d.chat_id) < (after_date, after_chat))
    order by d.pinned_rank nulls last, d.order_date desc, d.chat_id desc
    limit p_limit + 1
  ) p;

  if more then
    page := page - p_limit;
    last_entry := page -> (p_limit - 1);
  end if;

  return jsonb_build_object(
    'dialogs', page,
    'next_page_token', case
      when not more then null
      when last_entry ->> 'pinned_rank' is not null then 'p:' || (last_entry ->> 'pinned_rank')
      else 'd:' || (last_entry ->> 'order_date') || ':' || (last_entry ->> 'chat_id')
    end,
    'state', public.sync_state_json(me)
  );
end;
$$;

-- get_peer_dialogs — the caller's list entries of [p_chat_ids] (1 to 100),
-- in the list's order; a chat the caller is not in is left out. Answers
-- { dialogs, state }.
create or replace function public.get_peer_dialogs(p_chat_ids int4[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  if p_chat_ids is null or cardinality(p_chat_ids) < 1 or cardinality(p_chat_ids) > 100 then
    raise exception 'chat_ids must hold 1 to 100 ids' using errcode = '22023';
  end if;
  return jsonb_build_object(
    'dialogs', (
      select coalesce(jsonb_agg(
        d.dialog
        order by d.pinned_rank nulls last, d.order_date desc, d.chat_id desc
      ), '[]'::jsonb)
      from public.user_dialogs(me, p_chat_ids) d
    ),
    'state', public.sync_state_json(me)
  );
end;
$$;

revoke execute on function public.sync_state_json(int4) from public, anon, authenticated;
revoke execute on function public.get_state() from public, anon;
revoke execute on function public.get_difference(int8, int4, int4) from public, anon;
revoke execute on function public.load_dialogs(int4, text) from public, anon;
revoke execute on function public.get_peer_dialogs(int4[]) from public, anon;
grant execute on function public.get_state() to authenticated;
grant execute on function public.get_difference(int8, int4, int4) to authenticated;
grant execute on function public.load_dialogs(int4, text) to authenticated;
grant execute on function public.get_peer_dialogs(int4[]) to authenticated;
