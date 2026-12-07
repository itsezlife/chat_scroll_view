-- Account sync, part 2: each user's ordered update log.
--
-- Every change a user must see (a message sent, edited or deleted in one of
-- their chats, a read mark, a chat's settings, the pinned order, a draft)
-- is appended to that user's log, user_updates, under the next value of the
-- user's counter, user_sync_state.pts. A device keeps the pts it has applied
-- and asks get_difference for what follows (next migration); the live feed
-- is the same rows over Realtime.
--
-- The counter is gapless and in commit order: a writer bumps it with an
-- UPDATE inside its own transaction, so the row lock it takes serialises
-- that user's writers until commit. A later writer reads the committed
-- value and goes on from it; a writer that rolls back takes its bump with
-- it. A reader that sees pts = n therefore sees every row up to n. (A
-- sequence would give neither: its values are handed out before commit
-- and never returned.)
--
-- A change for several users locks their counters in user id order, and
-- every writer takes those locks before it touches chat_members, so two
-- writers never wait on each other in a cycle.
--
-- Users present when this runs start at pts 0 with an empty log: their
-- clients have no sync state and begin from get_state.

-- --- The counter and the log ---------------------------------------------

create table if not exists public.user_sync_state (
  user_id int4 primary key references public.users (id) on delete cascade,
  -- The pts of the user's newest update (0: none yet).
  pts int8 not null default 0 check (pts >= 0),
  -- The newest pts purge_user_updates removed (0: none): a device behind
  -- it may have missed updates and is answered too long.
  purged_pts int8 not null default 0 check (purged_pts >= 0),
  updated_at timestamptz not null default now()
);

comment on table public.user_sync_state is
  'Per-user update counter (pts, gapless, commit-ordered) and the purge horizon of the user''s log (purged_pts).';

insert into public.user_sync_state (user_id)
select u.id from public.users u
on conflict (user_id) do nothing;

create table if not exists public.user_updates (
  user_id int4 not null references public.users (id) on delete cascade,
  -- The counter value this update moved the user to.
  pts int8 not null,
  -- How far it moved it; always 1 here (one row, one step).
  pts_count int4 not null default 1 check (pts_count = 1),
  -- What changed; a client skips a kind it does not know (and still moves
  -- its pts).
  kind text not null check (kind in (
    'new_message', 'edit_message', 'delete_messages',
    'read_inbox', 'read_outbox',
    'chat_summary', 'chat_removed', 'pinned_order', 'draft'
  )),
  chat_id int4,
  message_id int4,
  payload jsonb not null default '{}'::jsonb,
  at timestamptz not null default now(),
  primary key (user_id, pts)
);

create index if not exists user_updates_at_idx on public.user_updates (at);

comment on table public.user_updates is
  'Per-user update log: one row per change the user must see, keyed by (user_id, pts); served by get_difference and Realtime.';
comment on column public.user_updates.payload is
  'Kind-specific fields (see the README); every update of a chat the user is in carries counters {unread_count, unread_mentions, read_inbox_max_id, read_outbox_max_id} after it.';

-- Locks the counters of [p_user_ids] in user id order, creating any
-- missing. Every writer calls it before touching chat_members; a second
-- call in the same transaction is free (the locks are held already).
create or replace function public.lock_user_sync(p_user_ids int4[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_sync_state (user_id)
  select distinct u from unnest(p_user_ids) u where u is not null order by u
  on conflict (user_id) do nothing;
  perform 1
  from public.user_sync_state s
  where s.user_id = any (p_user_ids)
  order by s.user_id
  for update;
end;
$$;

-- A member's counters as an update carries them, or null for a non-member.
create or replace function public.member_counters(p_chat_id int4, p_user_id int4)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'unread_count', cm.unread_count,
    'unread_mentions', cm.unread_mentions,
    'read_inbox_max_id', cm.read_inbox_max_id,
    'read_outbox_max_id', cm.read_outbox_max_id
  )
  from public.chat_members cm
  where cm.chat_id = p_chat_id and cm.user_id = p_user_id;
$$;

-- Appends one update to the log of each of [p_user_ids]: bumps each
-- counter by one (locked in user id order) and writes the row under the
-- new value. Each row's payload is [p_payload], merged with
-- [p_per_user]->'<user id>' when given (what differs per user), and, for
-- an update of a chat, the user's counters after it.
create or replace function public.append_user_update(
  p_user_ids int4[],
  p_kind text,
  p_chat_id int4,
  p_message_id int4,
  p_payload jsonb,
  p_per_user jsonb default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(cardinality(p_user_ids), 0) = 0 then
    return;
  end if;
  perform public.lock_user_sync(p_user_ids);
  with bumped as (
    update public.user_sync_state s
    set pts = s.pts + 1, updated_at = now()
    where s.user_id = any (p_user_ids)
    returning s.user_id, s.pts
  )
  insert into public.user_updates (user_id, pts, kind, chat_id, message_id, payload)
  select
    b.user_id,
    b.pts,
    p_kind,
    p_chat_id,
    p_message_id,
    coalesce(p_payload, '{}'::jsonb)
      || coalesce(p_per_user -> b.user_id::text, '{}'::jsonb)
      || case when p_chat_id is null then '{}'::jsonb
        else jsonb_build_object('counters', public.member_counters(p_chat_id, b.user_id))
      end
  from bumped b;
end;
$$;

comment on function public.append_user_update(int4[], text, int4, int4, jsonb, jsonb) is
  'Appends one update per user under the next pts of each (counters locked in user id order); payload + per-user part + the user''s counters for a chat update.';

-- --- Shapes the updates carry ---------------------------------------------

create or replace function public.unix_seconds(p_at timestamptz)
returns int8
language sql
immutable
as $$
  select floor(extract(epoch from p_at))::int8;
$$;

-- A message as the Edge Functions send it (rowToMessageJson): times in
-- Unix seconds, no text when deleted, no server-only columns.
create or replace function public.message_json(m public.messages)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', m.id,
    'chat_id', m.chat_id,
    'sender_id', m.sender_id,
    'created_at', public.unix_seconds(m.created_at),
    'updated_at', public.unix_seconds(m.updated_at),
    'kind', m.kind,
    'flags', m.flags,
    'reply_to_id', m.reply_to_id,
    'content', case when (m.flags & 2) <> 0 then '' else m.content end,
    'rich_content', m.rich_content,
    'extra', m.extra,
    'client_message_id', m.client_message_id
  );
$$;

-- A chat's preview (LastMessagePreview: id, sender_id, created_at, kind,
-- flags, content_preview) from chat_last_message, or null.
create or replace function public.chat_top_json(p_chat_id int4)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', clm.message_id,
    'sender_id', clm.sender_id,
    'created_at', public.unix_seconds(clm.created_at),
    'kind', clm.kind,
    'flags', clm.flags,
    'content_preview', clm.content_preview
  )
  from public.chat_last_message clm
  where clm.chat_id = p_chat_id;
$$;

-- The chat list's entries of a user (of the chats in [p_chat_ids], or all),
-- each with the key the list is ordered by: pinned rank first, then
-- order_date descending (the newer of the top message and the draft), then
-- chat id descending. A direct chat names its other member (peer_id) and,
-- without a title of its own, takes theirs.
create or replace function public.user_dialogs(p_user_id int4, p_chat_ids int4[] default null)
returns table (chat_id int4, pinned_rank int4, order_date int8, dialog jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  select
    d.chat_id,
    d.pinned_rank,
    d.order_date,
    jsonb_build_object(
      'chat_id', d.chat_id,
      'kind', d.kind,
      'parent_id', d.parent_id,
      'title', coalesce(d.title, d.peer_name),
      'peer_id', d.peer_id,
      'avatar_url', coalesce(d.avatar_url, d.peer_avatar_url),
      'member_count', d.member_count,
      'top_message', public.chat_top_json(d.chat_id),
      'unread_count', d.unread_count,
      'unread_mentions', d.unread_mentions,
      'read_inbox_max_id', d.read_inbox_max_id,
      'read_outbox_max_id', d.read_outbox_max_id,
      'marked_unread', d.marked_unread,
      'pinned_rank', d.pinned_rank,
      'folder', d.folder,
      'muted_until', public.unix_seconds(d.muted_until),
      'draft', case when d.draft is null then null
        else d.draft || jsonb_build_object('date', public.unix_seconds(d.draft_at)) end,
      'order_date', d.order_date
    )
  from (
    select
      cm.*,
      c.kind,
      c.parent_id,
      c.title,
      c.avatar_url,
      c.member_count,
      public.unix_seconds(greatest(
        coalesce(clm.created_at, c.created_at),
        coalesce(cm.draft_at, '-infinity'::timestamptz)
      )) as order_date,
      peer.id as peer_id,
      nullif(coalesce(
        nullif(trim(concat_ws(' ', peer.first_name, peer.last_name)), ''),
        peer.username
      ), '') as peer_name,
      peer.avatar_url as peer_avatar_url
    from public.chat_members cm
    join public.chats c on c.id = cm.chat_id
    left join public.chat_last_message clm on clm.chat_id = cm.chat_id
    left join lateral (
      select u.id, u.first_name, u.last_name, u.username, u.avatar_url
      from public.chat_members o
      join public.users u on u.id = o.user_id
      where c.kind = 0 and o.chat_id = cm.chat_id and o.user_id <> cm.user_id
      order by o.user_id
      limit 1
    ) peer on true
    where cm.user_id = p_user_id
      and (p_chat_ids is null or cm.chat_id = any (p_chat_ids))
  ) d;
$$;

-- --- Messages -----------------------------------------------------------
-- new_message   { message, outgoing, mentions_me }  to every member
-- edit_message  { message }                         to every member
-- delete_messages { ids, top_changed, new_top }     to every member
-- Each also carries the member's counters after it. A message sent, or
-- deleted, moves the counters of the members it is unread for: incoming,
-- above their read mark. The sender's other devices hear their own message
-- like everyone else (its client_message_id names the echo).
--
-- The trigger is named to fire after the messages_sync_chat_last_message*
-- triggers (Postgres fires a table's triggers of one event in name order),
-- so new_top is the preview they just moved.

create or replace function public.messages_write_user_updates()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  members int4[];
  mentioned int4[];
  gone public.messages;
  new_top jsonb;
begin
  if tg_op = 'INSERT' then
    if (new.flags & 2) <> 0 then
      return null;
    end if;
    select array_agg(cm.user_id order by cm.user_id) into members
    from public.chat_members cm
    where cm.chat_id = new.chat_id;
    if members is null then
      return null;
    end if;
    perform public.lock_user_sync(members);

    mentioned := array(
      select u from unnest(public.message_mentioned_users(new)) u
      where u = any (members)
    );
    insert into public.message_mentions (chat_id, message_id, user_id)
    select new.chat_id, new.id, u from unnest(mentioned) u
    on conflict do nothing;

    update public.chat_members cm
    set
      unread_count = cm.unread_count + 1,
      unread_mentions = cm.unread_mentions
        + case when cm.user_id = any (mentioned) then 1 else 0 end
    where cm.chat_id = new.chat_id
      and cm.user_id <> new.sender_id
      and new.id > cm.read_inbox_max_id;

    perform public.append_user_update(
      members, 'new_message', new.chat_id, new.id,
      jsonb_build_object('message', public.message_json(new)),
      (
        select jsonb_object_agg(u::text, jsonb_build_object(
          'outgoing', u = new.sender_id,
          'mentions_me', u = any (mentioned)
        ))
        from unnest(members) u
      )
    );
    return null;
  end if;

  if tg_op = 'UPDATE' then
    if (old.flags & 2) <> 0 then
      -- Deleted already: reported then; nothing it does now is shown.
      return null;
    end if;
    if (new.flags & 2) = 0 then
      if (new.content, new.rich_content, new.extra, new.kind, new.flags, new.reply_to_id)
        is not distinct from
        (old.content, old.rich_content, old.extra, old.kind, old.flags, old.reply_to_id) then
        return null;
      end if;
      select array_agg(cm.user_id order by cm.user_id) into members
      from public.chat_members cm
      where cm.chat_id = new.chat_id;
      if members is null then
        return null;
      end if;
      perform public.append_user_update(
        members, 'edit_message', new.chat_id, new.id,
        jsonb_build_object('message', public.message_json(new))
      );
      return null;
    end if;
    gone := old;
  else
    if (old.flags & 2) <> 0 then
      return null;
    end if;
    gone := old;
  end if;

  -- A delete: flagged DELETED, or the row removed.
  select array_agg(cm.user_id order by cm.user_id) into members
  from public.chat_members cm
  where cm.chat_id = gone.chat_id;
  if members is null then
    return null;
  end if;
  perform public.lock_user_sync(members);

  -- Counted again rather than decremented: a removed row's mentions are
  -- gone already (the foreign key's cascade fires before this trigger), so
  -- only a recount knows whether it was one.
  perform public.recount_chat_member(cm.chat_id, cm.user_id)
  from public.chat_members cm
  where cm.chat_id = gone.chat_id
    and cm.user_id <> gone.sender_id
    and gone.id > cm.read_inbox_max_id;

  -- The top is the newest message left, so the deleted one was the top
  -- exactly when it is newer than the top now.
  new_top := public.chat_top_json(gone.chat_id);
  perform public.append_user_update(
    members, 'delete_messages', gone.chat_id, gone.id,
    jsonb_build_object(
      'ids', jsonb_build_array(gone.id),
      'top_changed', new_top is null or gone.id > (new_top ->> 'id')::int4,
      'new_top', new_top
    )
  );
  return null;
end;
$$;

drop trigger if exists messages_write_user_updates on public.messages;

create trigger messages_write_user_updates
  after insert or update or delete on public.messages
  for each row
  execute function public.messages_write_user_updates();

-- --- Read marks ---------------------------------------------------------
-- read_inbox  { max_id, still_unread_count }  to the reader
-- read_outbox { max_id }                      to each other member with a
--                                             message of theirs now read
-- A read moves the reader's mark (only up), recounts their counters and
-- clears marked unread; the other members' outbox marks rise to it.
-- chat_read_state stays the table read marks are written to (update_read_state,
-- read_history) during the move; its trigger brings each write here.

create or replace function public.apply_read_inbox(p_chat_id int4, p_user_id int4, p_max_id int4)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  members int4[];
  outbox_readers int4[];
  still_unread int4;
begin
  if p_max_id is null or not exists (
    select 1 from public.chat_members cm
    where cm.chat_id = p_chat_id
      and cm.user_id = p_user_id
      and cm.read_inbox_max_id < p_max_id
  ) then
    return;
  end if;
  select array_agg(cm.user_id order by cm.user_id) into members
  from public.chat_members cm
  where cm.chat_id = p_chat_id;
  perform public.lock_user_sync(members);

  update public.chat_members cm
  set
    read_inbox_max_id = p_max_id,
    marked_unread = false
  where cm.chat_id = p_chat_id
    and cm.user_id = p_user_id
    and cm.read_inbox_max_id < p_max_id;
  if not found then
    return;
  end if;
  perform public.recount_chat_member(p_chat_id, p_user_id);
  select cm.unread_count into still_unread
  from public.chat_members cm
  where cm.chat_id = p_chat_id and cm.user_id = p_user_id;

  perform public.append_user_update(
    array[p_user_id], 'read_inbox', p_chat_id, p_max_id,
    jsonb_build_object('max_id', p_max_id, 'still_unread_count', still_unread)
  );

  -- Every other member's outbox mark rises; only those with a message of
  -- their own newly read hear it (in a group most reads read nothing of
  -- theirs). Picked before the marks move, told after, so the counters
  -- the update carries hold the new mark.
  outbox_readers := array(
    select o.user_id
    from public.chat_members o
    where o.chat_id = p_chat_id
      and o.user_id <> p_user_id
      and o.read_outbox_max_id < p_max_id
      and exists (
        select 1 from public.messages m
        where m.chat_id = p_chat_id
          and m.sender_id = o.user_id
          and m.id > o.read_outbox_max_id
          and m.id <= p_max_id
          and (m.flags & 2) = 0
      )
    order by o.user_id
  );
  update public.chat_members o
  set read_outbox_max_id = p_max_id
  where o.chat_id = p_chat_id
    and o.user_id <> p_user_id
    and o.read_outbox_max_id < p_max_id;
  perform public.append_user_update(
    outbox_readers, 'read_outbox', p_chat_id, p_max_id,
    jsonb_build_object('max_id', p_max_id)
  );
end;
$$;

create or replace function public.chat_read_state_write_user_updates()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.apply_read_inbox(new.chat_id, new.user_id, new.last_read_message_id);
  return null;
end;
$$;

drop trigger if exists chat_read_state_write_user_updates on public.chat_read_state;

create trigger chat_read_state_write_user_updates
  after insert or update of last_read_message_id on public.chat_read_state
  for each row
  execute function public.chat_read_state_write_user_updates();

-- --- Members and chats ----------------------------------------------------
-- chat_summary { dialog }     the chat's list entry for that user: on
--                             joining, and when its folder, mute or marked
--                             unread changes, or the chat's title, avatar,
--                             kind or parent
-- chat_removed {}             on leaving
-- draft        { draft }      the draft with its date, or null
-- pinned_order { chat_ids }   the user's pinned chats in order (no chat_id),
--                             once per statement that moves any rank

-- draft_at is the server's time of the draft's last change.
create or replace function public.chat_members_date_draft()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'INSERT' or new.draft is distinct from old.draft then
    new.draft_at := case when new.draft is null then null else now() end;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists chat_members_date_draft on public.chat_members;

create trigger chat_members_date_draft
  before insert or update on public.chat_members
  for each row
  execute function public.chat_members_date_draft();

-- The user's entry of one chat, as a per-user payload part {"<id>": {dialog}}.
create or replace function public.dialog_part(p_chat_id int4, p_user_ids int4[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_object_agg(u::text, jsonb_build_object('dialog', d.dialog))
  from unnest(p_user_ids) u
  cross join lateral public.user_dialogs(u, array[p_chat_id]) d;
$$;

create or replace function public.chat_members_write_user_updates()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.lock_user_sync(array[new.user_id]);
    update public.chats c
    set member_count = (
      select count(*) from public.chat_members cm where cm.chat_id = c.id
    )
    where c.id = new.chat_id;
    perform public.append_user_update(
      array[new.user_id], 'chat_summary', new.chat_id, null, '{}'::jsonb,
      public.dialog_part(new.chat_id, array[new.user_id])
    );
    return null;
  end if;

  if tg_op = 'DELETE' then
    perform public.lock_user_sync(array[old.user_id]);
    update public.chats c
    set member_count = greatest(1, (
      select count(*) from public.chat_members cm where cm.chat_id = c.id
    ))
    where c.id = old.chat_id;
    perform public.append_user_update(
      array[old.user_id], 'chat_removed', old.chat_id, null, '{}'::jsonb
    );
    return null;
  end if;

  if new.draft is distinct from old.draft then
    perform public.append_user_update(
      array[new.user_id], 'draft', new.chat_id, null,
      jsonb_build_object('draft', case when new.draft is null then null
        else new.draft || jsonb_build_object('date', public.unix_seconds(new.draft_at)) end)
    );
  end if;
  if (new.folder, new.muted_until, new.marked_unread)
    is distinct from (old.folder, old.muted_until, old.marked_unread) then
    perform public.append_user_update(
      array[new.user_id], 'chat_summary', new.chat_id, null, '{}'::jsonb,
      public.dialog_part(new.chat_id, array[new.user_id])
    );
  end if;
  return null;
end;
$$;

drop trigger if exists chat_members_write_user_updates on public.chat_members;

create trigger chat_members_write_user_updates
  after insert or update or delete on public.chat_members
  for each row
  execute function public.chat_members_write_user_updates();

create or replace function public.chat_members_write_pinned_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  moved int4;
begin
  for moved in
    select distinct n.user_id
    from new_rows n
    join old_rows o on o.chat_id = n.chat_id and o.user_id = n.user_id
    where n.pinned_rank is distinct from o.pinned_rank
    order by n.user_id
  loop
    perform public.append_user_update(
      array[moved], 'pinned_order', null, null,
      jsonb_build_object('chat_ids', coalesce((
        select jsonb_agg(cm.chat_id order by cm.pinned_rank)
        from public.chat_members cm
        where cm.user_id = moved and cm.pinned_rank is not null
      ), '[]'::jsonb))
    );
  end loop;
  return null;
end;
$$;

drop trigger if exists chat_members_write_pinned_order on public.chat_members;

create trigger chat_members_write_pinned_order
  after update on public.chat_members
  referencing old table as old_rows new table as new_rows
  for each statement
  execute function public.chat_members_write_pinned_order();

create or replace function public.chats_write_user_updates()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  members int4[];
begin
  if (new.title, new.avatar_url, new.kind, new.parent_id)
    is not distinct from (old.title, old.avatar_url, old.kind, old.parent_id) then
    return null;
  end if;
  select array_agg(cm.user_id order by cm.user_id) into members
  from public.chat_members cm
  where cm.chat_id = new.id;
  if members is null then
    return null;
  end if;
  perform public.lock_user_sync(members);
  perform public.append_user_update(
    members, 'chat_summary', new.id, null, '{}'::jsonb,
    public.dialog_part(new.id, members)
  );
  return null;
end;
$$;

drop trigger if exists chats_write_user_updates on public.chats;

create trigger chats_write_user_updates
  after update of title, avatar_url, kind, parent_id on public.chats
  for each row
  execute function public.chats_write_user_updates();

-- --- What a signed-in client writes ------------------------------------
-- Called as RPCs with the user's session. Each locks the caller's counter
-- (and, for a read, every member's) before it touches chat_members, the
-- order every writer keeps.

-- The caller's user id, or an error when the caller has none.
create or replace function public.require_user_id()
returns int4
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.current_user_id();
begin
  if me is null then
    raise exception 'not_registered'
      using errcode = '28000',
        hint = 'Sign in (anonymous sign-in is enough), then call join_demo.';
  end if;
  return me;
end;
$$;

create or replace function public.require_member(p_chat_id int4, p_user_id int4)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.chat_members cm
    where cm.chat_id = p_chat_id and cm.user_id = p_user_id
  ) then
    raise exception 'not_chat_member' using errcode = '42501';
  end if;
end;
$$;

-- join_demo — binds the signed-in Auth user to a demo user and puts that
-- user in every group chat (kind 1), read up to its newest message.
-- [p_as_user] claims a seeded user no one has signed in as yet (so a
-- device can go on as the demo's user 1); without it a new user is made.
-- Signed in already: answers the bound user and joins any group chat it
-- is not in. Answers { user_id, state: { pts, date } }.
create or replace function public.join_demo(p_as_user int4 default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  me int4 := public.current_user_id();
begin
  if uid is null then
    raise exception 'not_signed_in' using errcode = '28000';
  end if;
  if me is null and p_as_user is not null then
    update public.users u set auth_id = uid
    where u.id = p_as_user and u.auth_id is null
    returning u.id into me;
    if me is null then
      if exists (select 1 from public.users u where u.id = p_as_user) then
        raise exception 'user_taken' using errcode = '23505';
      end if;
      raise exception 'user_not_found' using errcode = 'P0002';
    end if;
  elsif me is null then
    insert into public.users (first_name, auth_id)
    values ('Guest', uid)
    returning id into me;
  end if;
  perform public.lock_user_sync(array[me]);

  insert into public.chat_members (chat_id, user_id, read_inbox_max_id)
  select c.id, me, coalesce((
    select max(m.id) from public.messages m where m.chat_id = c.id
  ), 0)
  from public.chats c
  where c.kind = 1
  on conflict (chat_id, user_id) do nothing;

  return jsonb_build_object(
    'user_id', me,
    'state', (
      select jsonb_build_object('pts', s.pts, 'date', public.unix_seconds(now()))
      from public.user_sync_state s where s.user_id = me
    )
  );
end;
$$;

-- read_history — the caller has read [p_chat_id] up to [p_max_id] (clamped
-- to the chat's newest message). Writes chat_read_state like
-- update_read_state, so the readers of that table see it too; a mark at or
-- below the present one changes nothing. Answers the caller's counters.
create or replace function public.read_history(
  p_chat_id int4,
  p_max_id int4,
  p_write_tag text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  newest int4;
  members int4[];
begin
  perform public.require_member(p_chat_id, me);
  if p_max_id is null or p_max_id < 1 then
    raise exception 'max_id must be a positive id' using errcode = '22023';
  end if;
  select array_agg(cm.user_id order by cm.user_id) into members
  from public.chat_members cm where cm.chat_id = p_chat_id;
  perform public.lock_user_sync(members);

  select max(m.id) into newest from public.messages m where m.chat_id = p_chat_id;
  if newest is not null and least(p_max_id, newest) > (
    select cm.read_inbox_max_id from public.chat_members cm
    where cm.chat_id = p_chat_id and cm.user_id = me
  ) then
    insert into public.chat_read_state as crs
      (chat_id, user_id, last_read_message_id, write_tag, updated_at)
    values (p_chat_id, me, least(p_max_id, newest), p_write_tag, now())
    on conflict (chat_id, user_id) do update set
      last_read_message_id = excluded.last_read_message_id,
      write_tag = excluded.write_tag,
      updated_at = excluded.updated_at;
  end if;
  return public.member_counters(p_chat_id, me);
end;
$$;

-- save_draft — the caller's draft of [p_chat_id]: an object with a "text"
-- of at most 32000 characters (and any fields the client keeps beside it:
-- rich_content, reply_to_id), or null to clear it. Answers the draft with
-- its server date, or null.
create or replace function public.save_draft(p_chat_id int4, p_draft jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  saved jsonb;
begin
  perform public.require_member(p_chat_id, me);
  if p_draft is not null and (
    jsonb_typeof(p_draft) <> 'object'
    or jsonb_typeof(p_draft -> 'text') is distinct from 'string'
    or char_length(p_draft ->> 'text') > 32000
  ) then
    raise exception 'draft must be an object with a text of at most 32000 characters'
      using errcode = '22023';
  end if;
  perform public.lock_user_sync(array[me]);
  update public.chat_members cm
  set draft = p_draft
  where cm.chat_id = p_chat_id and cm.user_id = me
    and cm.draft is distinct from p_draft;
  select case when cm.draft is null then null
    else cm.draft || jsonb_build_object('date', public.unix_seconds(cm.draft_at)) end
  into saved
  from public.chat_members cm
  where cm.chat_id = p_chat_id and cm.user_id = me;
  return saved;
end;
$$;

-- update_chat_settings — changes the caller's settings of [p_chat_id] named
-- in [p_settings]: folder (0 main, 1 archive), muted_until (Unix seconds,
-- or null to unmute), marked_unread (boolean). Keys left out stay; any
-- other key is refused. Answers the chat's list entry.
create or replace function public.update_chat_settings(p_chat_id int4, p_settings jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.require_member(p_chat_id, me);
  if jsonb_typeof(p_settings) is distinct from 'object'
    or exists (
      select 1 from jsonb_object_keys(p_settings) k
      where k not in ('folder', 'muted_until', 'marked_unread')
    )
    or (p_settings ? 'folder' and coalesce(p_settings ->> 'folder', '') not in ('0', '1'))
    or (p_settings ? 'muted_until' and jsonb_typeof(p_settings -> 'muted_until') not in ('number', 'null'))
    or (p_settings ? 'marked_unread' and jsonb_typeof(p_settings -> 'marked_unread') <> 'boolean')
  then
    raise exception 'settings take folder (0 or 1), muted_until (Unix seconds or null), marked_unread (boolean)'
      using errcode = '22023';
  end if;
  perform public.lock_user_sync(array[me]);
  update public.chat_members cm
  set
    folder = case when p_settings ? 'folder'
      then (p_settings ->> 'folder')::int2 else cm.folder end,
    muted_until = case when p_settings ? 'muted_until'
      then to_timestamp((p_settings ->> 'muted_until')::float8) else cm.muted_until end,
    marked_unread = case when p_settings ? 'marked_unread'
      then (p_settings ->> 'marked_unread')::boolean else cm.marked_unread end
  where cm.chat_id = p_chat_id and cm.user_id = me;
  return (select d.dialog from public.user_dialogs(me, array[p_chat_id]) d);
end;
$$;

-- set_pinned_chats — the caller's pinned chats, in order (at most 100);
-- every other chat is unpinned. Answers the order.
create or replace function public.set_pinned_chats(p_chat_ids int4[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  wanted int4[] := coalesce(p_chat_ids, '{}');
begin
  if cardinality(wanted) > 100
    or array_position(wanted, null) is not null
    or cardinality(wanted) <> (select count(distinct c) from unnest(wanted) c) then
    raise exception 'chat_ids must be at most 100 distinct chat ids' using errcode = '22023';
  end if;
  if exists (
    select 1 from unnest(wanted) c
    where not exists (
      select 1 from public.chat_members cm where cm.chat_id = c and cm.user_id = me
    )
  ) then
    raise exception 'not_chat_member' using errcode = '42501';
  end if;
  perform public.lock_user_sync(array[me]);
  update public.chat_members cm
  set pinned_rank = array_position(wanted, cm.chat_id)
  where cm.user_id = me
    and cm.pinned_rank is distinct from array_position(wanted, cm.chat_id);
  return to_jsonb(wanted);
end;
$$;

-- --- Retention ------------------------------------------------------------

-- purge_user_updates — drops log rows older than [p_keep] (30 days by the
-- README's schedule) and moves each user's purged_pts up to the newest pts
-- it dropped: a device behind that is answered too long. Not scheduled
-- here; run it from pg_cron or a maintenance job.
create or replace function public.purge_user_updates(p_keep interval default interval '30 days')
returns int8
language plpgsql
security definer
set search_path = ''
as $$
declare
  removed int8;
begin
  with gone as (
    delete from public.user_updates u
    where u.at < now() - p_keep
    returning u.user_id, u.pts
  ),
  horizon as (
    select g.user_id, max(g.pts) as pts, count(*) as n
    from gone g
    group by g.user_id
  ),
  moved as (
    update public.user_sync_state s
    set purged_pts = greatest(s.purged_pts, h.pts)
    from horizon h
    where s.user_id = h.user_id
    returning h.n
  )
  select coalesce(sum(n), 0) into removed from moved;
  return removed;
end;
$$;

-- --- Access ---------------------------------------------------------------
-- A signed-in user reads their own counter and log rows (Realtime too,
-- filtered user_id=eq.<their id>); nobody writes them but the functions
-- above. The internal functions are not callable through the API.

alter table public.user_sync_state enable row level security;
alter table public.user_updates enable row level security;

revoke all on public.user_sync_state from anon, authenticated;
revoke all on public.user_updates from anon, authenticated;
grant select on public.user_sync_state to authenticated;
grant select on public.user_updates to authenticated;

create policy own_sync_state on public.user_sync_state
  for select to authenticated
  using (user_id = (select public.current_user_id()));

create policy own_updates on public.user_updates
  for select to authenticated
  using (user_id = (select public.current_user_id()));

revoke execute on function public.lock_user_sync(int4[]) from public, anon, authenticated;
revoke execute on function public.member_counters(int4, int4) from public, anon, authenticated;
revoke execute on function public.append_user_update(int4[], text, int4, int4, jsonb, jsonb) from public, anon, authenticated;
revoke execute on function public.chat_top_json(int4) from public, anon, authenticated;
revoke execute on function public.user_dialogs(int4, int4[]) from public, anon, authenticated;
revoke execute on function public.dialog_part(int4, int4[]) from public, anon, authenticated;
revoke execute on function public.apply_read_inbox(int4, int4, int4) from public, anon, authenticated;
revoke execute on function public.require_member(int4, int4) from public, anon, authenticated;
revoke execute on function public.purge_user_updates(interval) from public, anon, authenticated;
revoke execute on function public.join_demo(int4) from public, anon;
revoke execute on function public.read_history(int4, int4, text) from public, anon;
revoke execute on function public.save_draft(int4, jsonb) from public, anon;
revoke execute on function public.update_chat_settings(int4, jsonb) from public, anon;
revoke execute on function public.set_pinned_chats(int4[]) from public, anon;
grant execute on function public.join_demo(int4) to authenticated;
grant execute on function public.read_history(int4, int4, text) to authenticated;
grant execute on function public.save_draft(int4, jsonb) to authenticated;
grant execute on function public.update_chat_settings(int4, jsonb) to authenticated;
grant execute on function public.set_pinned_chats(int4[]) to authenticated;

-- Realtime: INSERTs of user_updates reach the user they belong to (the
-- policy above). Guarded because a hosted project may publish it already.
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'user_updates'
  ) then
    alter publication supabase_realtime add table public.user_updates;
  end if;
end;
$$;
