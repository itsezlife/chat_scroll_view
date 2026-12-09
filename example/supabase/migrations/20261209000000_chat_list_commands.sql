-- The chat list's commands that the earlier migrations did not have: a pin
-- of one chat on top of the pinned ones under the folder's limit, and the
-- delete of a chat from a user's list (its history for the user or for
-- everyone, or the user leaving it).
--
-- update_chat_settings (folder, muted_until, marked_unread) and read_history
-- already cover mark read / unread, mute and archive.
--
-- A history cleared for one member is chat_members.cleared_up_to: the
-- member's list shows nothing of the chat at or below it (no top message,
-- no unread), and leaves the chat out while nothing newer is in it and no
-- draft. A new message brings it back (the member hears new_message, and
-- the device asks get_peer_dialogs for the entry).

-- --- The member's cleared history -----------------------------------------

alter table public.chat_members
  add column if not exists cleared_up_to int4
    check (cleared_up_to is null or cleared_up_to >= 0);

comment on column public.chat_members.cleared_up_to is
  'Newest message id of the chat this member deleted for themselves; null when never. The chat is out of the member''s list while nothing is newer.';

-- Recounts a member's unread and mention counters from the messages above
-- the read mark and the cleared history.
create or replace function public.recount_chat_member(p_chat_id int4, p_user_id int4)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.chat_members cm
  set
    unread_count = (
      select count(*)
      from public.messages m
      where m.chat_id = cm.chat_id
        and m.id > greatest(cm.read_inbox_max_id, coalesce(cm.cleared_up_to, 0))
        and m.sender_id <> cm.user_id
        and (m.flags & 2) = 0
    ),
    unread_mentions = (
      select count(*)
      from public.message_mentions mm
      join public.messages m
        on m.chat_id = mm.chat_id and m.id = mm.message_id
      where mm.chat_id = cm.chat_id
        and mm.user_id = cm.user_id
        and mm.message_id > greatest(cm.read_inbox_max_id, coalesce(cm.cleared_up_to, 0))
        and (m.flags & 2) = 0
    )
  where cm.chat_id = p_chat_id
    and cm.user_id = p_user_id;
$$;

revoke execute on function public.recount_chat_member(int4, int4)
  from public, anon, authenticated;

-- The chat list's entries of a user, as 20261207000100 defined them, less
-- a cleared history: no top message at or below cleared_up_to, and no entry
-- while nothing newer and no draft.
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
      'top_message', case when d.top_cleared then null
        else public.chat_top_json(d.chat_id) end,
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
      cm.cleared_up_to is not null
        and coalesce(clm.message_id, 0) <= cm.cleared_up_to as top_cleared,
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
  ) d
  where not (d.top_cleared and d.draft is null);
$$;

revoke execute on function public.user_dialogs(int4, int4[])
  from public, anon, authenticated;

-- --- pin_chat ---------------------------------------------------------------

-- The most pinned chats of a folder: 5 in the main list, 100 in the
-- archive (the client checks the same limits first).
create or replace function public.pin_limit(p_folder int2)
returns int4
language sql
immutable
as $$
  select case when p_folder = 1 then 100 else 5 end;
$$;

-- pin_chat — pins [p_chat_id] on top of the caller's pinned chats of its
-- folder ([p_pinned] true), or unpins it (false). Pinning a pinned chat or
-- unpinning an unpinned one changes nothing. Pinning past the folder's
-- limit is refused (pinned_limit, SQLSTATE 22023). Answers the caller's
-- pinned chats in order; a change appends one pinned_order update.
create or replace function public.pin_chat(p_chat_id int4, p_pinned boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  member public.chat_members;
  wanted int4[];
begin
  perform public.require_member(p_chat_id, me);
  if p_pinned is null then
    raise exception 'p_pinned must be true or false' using errcode = '22023';
  end if;
  perform public.lock_user_sync(array[me]);
  select * into member from public.chat_members cm
  where cm.chat_id = p_chat_id and cm.user_id = me;

  if p_pinned and member.pinned_rank is null then
    if (
      select count(*) from public.chat_members cm
      where cm.user_id = me and cm.folder = member.folder
        and cm.pinned_rank is not null
    ) >= public.pin_limit(member.folder) then
      raise exception 'pinned_limit' using errcode = '22023',
        hint = 'Unpin a chat of this folder first.';
    end if;
    wanted := array[p_chat_id] || coalesce((
      select array_agg(cm.chat_id order by cm.pinned_rank)
      from public.chat_members cm
      where cm.user_id = me and cm.pinned_rank is not null
    ), '{}');
  elsif not p_pinned and member.pinned_rank is not null then
    wanted := coalesce((
      select array_agg(cm.chat_id order by cm.pinned_rank)
      from public.chat_members cm
      where cm.user_id = me and cm.pinned_rank is not null
        and cm.chat_id <> p_chat_id
    ), '{}');
  end if;

  if wanted is not null then
    update public.chat_members cm
    set pinned_rank = array_position(wanted, cm.chat_id)
    where cm.user_id = me
      and cm.pinned_rank is distinct from array_position(wanted, cm.chat_id);
  end if;
  return coalesce((
    select jsonb_agg(cm.chat_id order by cm.pinned_rank)
    from public.chat_members cm
    where cm.user_id = me and cm.pinned_rank is not null
  ), '[]'::jsonb);
end;
$$;

-- --- delete_chat ------------------------------------------------------------

-- delete_chat — deletes [p_chat_id] from the caller's list, as [p_how]
-- says:
--
-- | p_how        | Chat               | Effect |
-- | ------------ | ------------------ | ------ |
-- | for_me       | any                | the history up to the newest message cleared for the caller (cleared_up_to, read up to it); unpinned, the mark and the draft gone; a chat_removed update to the caller |
-- | for_everyone | direct (kind 0)    | every message of the chat flagged DELETED (each a delete_messages to every member), then as for_me |
-- | leave        | group or channel   | the membership removed: chat_removed to the caller (the trigger) |
--
-- A chat gone from the list already (cleared with nothing newer) changes
-- nothing; for_everyone on a group or channel, or leave on a direct chat,
-- is refused (SQLSTATE 22023). Answers { removed: true }.
create or replace function public.delete_chat(p_chat_id int4, p_how text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  chat_kind int2;
  newest int4;
  members int4[];
begin
  perform public.require_member(p_chat_id, me);
  select c.kind into chat_kind from public.chats c where c.id = p_chat_id;
  if p_how is null or p_how not in ('for_me', 'for_everyone', 'leave')
    or (p_how = 'for_everyone' and chat_kind <> 0)
    or (p_how = 'leave' and chat_kind = 0) then
    raise exception 'p_how is for_me, for_everyone (a direct chat) or leave (a group or a channel)'
      using errcode = '22023';
  end if;
  select array_agg(cm.user_id order by cm.user_id) into members
  from public.chat_members cm where cm.chat_id = p_chat_id;
  perform public.lock_user_sync(members);

  if p_how = 'leave' then
    delete from public.chat_members cm
    where cm.chat_id = p_chat_id and cm.user_id = me;
    return jsonb_build_object('removed', true);
  end if;

  select max(m.id) into newest from public.messages m
  where m.chat_id = p_chat_id and (m.flags & 2) = 0;
  if exists (
    select 1 from public.chat_members cm
    where cm.chat_id = p_chat_id and cm.user_id = me
      and cm.cleared_up_to is not null
      and cm.cleared_up_to >= coalesce(newest, 0)
  ) then
    return jsonb_build_object('removed', true);
  end if;

  if p_how = 'for_everyone' then
    update public.messages m
    set flags = m.flags | 2, content = '', rich_content = null, extra = null,
      updated_at = now()
    where m.chat_id = p_chat_id and (m.flags & 2) = 0;
  end if;

  -- Two steps: the mark, the pin and the draft go while the chat is still
  -- in the list (their updates carry its entry), then the history.
  update public.chat_members cm
  set marked_unread = false, pinned_rank = null, draft = null
  where cm.chat_id = p_chat_id and cm.user_id = me
    and (cm.marked_unread or cm.pinned_rank is not null or cm.draft is not null);
  update public.chat_members cm
  set
    cleared_up_to = coalesce(newest, 0),
    read_inbox_max_id = greatest(cm.read_inbox_max_id, coalesce(newest, 0))
  where cm.chat_id = p_chat_id and cm.user_id = me;
  perform public.recount_chat_member(p_chat_id, me);
  perform public.append_user_update(
    array[me], 'chat_removed', p_chat_id, null, '{}'::jsonb
  );
  return jsonb_build_object('removed', true);
end;
$$;

revoke execute on function public.pin_chat(int4, boolean) from public, anon;
revoke execute on function public.delete_chat(int4, text) from public, anon;
grant execute on function public.pin_chat(int4, boolean) to authenticated;
grant execute on function public.delete_chat(int4, text) to authenticated;
