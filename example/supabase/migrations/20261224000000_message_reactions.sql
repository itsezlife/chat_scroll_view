-- Message reactions: who reacted to a message with what, the chat's rules
-- for it, and the reactions its author has not seen.
--
-- A client sends its user's whole set for a message
-- (set_message_reactions) and is told a message's whole picture: the
-- counts, a few recent reactors and whether the list of reactors may be
-- read. The picture differs per receiver (which reactions are theirs,
-- which are unread), so each member's log gets its own, under the kind
-- message_reactions. It is not an edit: updated_at and the EDITED flag
-- stay.
--
-- A reaction is text, the client's content key as it encodes it:
--   unicode:1F44D          an emoji, its code points in hex, joined by "-"
--   document:<id>          a custom emoji
--   external:<id>          a custom emoji without a document
-- The server compares the text and reads nothing else from it.
--
-- Locks are taken in one order everywhere: the message row, then the
-- members' counters in user id order (lock_user_sync), then the rows
-- below. A send, an edit and a delete of a message take the first two in
-- that order too.

-- --- The chat's rules ------------------------------------------------------

alter table public.chats
  add column if not exists reactions_mode text not null default 'all'
    check (reactions_mode in ('all', 'list', 'none')),
  add column if not exists reactions_list text[] not null default '{}'
    check (array_position(reactions_list, null) is null),
  add column if not exists reactions_distinct_limit int4
    check (reactions_distinct_limit is null or reactions_distinct_limit > 0),
  add column if not exists reactions_own_limit int4 not null default 1
    check (reactions_own_limit > 0),
  add column if not exists reactions_custom boolean not null default true;

comment on column public.chats.reactions_mode is
  'Which reactions the chat allows: all, list (reactions_list only) or none.';
comment on column public.chats.reactions_list is
  'The reactions allowed under the mode list, in the chat''s order; a custom one here is open to every member.';
comment on column public.chats.reactions_distinct_limit is
  'The most different reactions one message holds; null for the default, 11.';
comment on column public.chats.reactions_own_limit is
  'The most reactions one member has on a message; past it the oldest goes.';
comment on column public.chats.reactions_custom is
  'Whether a member may bring a custom reaction that is neither on the message nor in the list.';

alter table public.chat_members
  add column if not exists can_react boolean not null default true;

comment on column public.chat_members.can_react is
  'Whether the member may react in the chat; taking their own reaction off is always allowed.';

-- --- The reactions -----------------------------------------------------------

create table if not exists public.message_reactions (
  chat_id int4 not null,
  message_id int4 not null,
  user_id int4 not null references public.users (id) on delete cascade,
  reaction text not null check (char_length(reaction) between 1 and 256),
  -- The place among the user's own on this message, 0 first.
  chosen_order int4 not null check (chosen_order >= 0),
  created_at timestamptz not null default clock_timestamp(),
  -- The message's sender, copied here to count what they have not seen.
  author_id int4 not null references public.users (id) on delete cascade,
  -- Whether the author has seen it. The author's own are, and every one in
  -- a channel, where nobody is shown who reacted.
  seen boolean not null,
  primary key (chat_id, message_id, user_id, reaction),
  foreign key (chat_id, message_id)
    references public.messages (chat_id, id) on delete cascade
);

create index if not exists message_reactions_unseen_idx
  on public.message_reactions (author_id, chat_id, message_id)
  where not seen;

create index if not exists message_reactions_user_idx
  on public.message_reactions (user_id);

comment on table public.message_reactions is
  'One row per user and reaction on a message; written by set_message_reactions and the read functions only.';

alter table public.message_reactions enable row level security;
revoke all on public.message_reactions from anon, authenticated;

-- --- What a user is told -------------------------------------------------

-- A time in microseconds since the epoch, exact: the cursor's form.
create or replace function public.unix_micros(p_at timestamptz)
returns int8
language sql
immutable
set search_path = ''
as $$
  select (extract(epoch from p_at) * 1000000)::int8;
$$;

-- A message's reactions as [p_user_id] sees them, or null without any:
--   { "counts": [{ "reaction", "count", "chosen_order" }],
--     "recent": [{ "user_id", "reaction", "date", "unread", "mine" }],
--     "can_see_list": boolean }
-- counts: the most chosen first, then the one chosen first. chosen_order
-- is null for a reaction that is not the user's. recent: the last three
-- reactors, the newest last; none in a channel.
create or replace function public.message_reactions_json(
  p_chat_id int4, p_message_id int4, p_user_id int4
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with r as (
    select mr.*, c.kind <> 2 as listed
    from public.message_reactions mr
    join public.chats c on c.id = mr.chat_id
    where mr.chat_id = p_chat_id and mr.message_id = p_message_id
  ),
  counted as (
    select
      r.reaction,
      count(*) as n,
      min(r.created_at) as first_at,
      min(r.chosen_order) filter (where r.user_id = p_user_id) as own
    from r
    group by r.reaction
  ),
  latest as (
    select r.*
    from r
    where r.listed
    order by r.created_at desc, r.user_id desc, r.reaction desc
    limit 3
  )
  select case when exists (select 1 from r) then jsonb_build_object(
    'counts', (
      select jsonb_agg(
        jsonb_build_object('reaction', g.reaction, 'count', g.n, 'chosen_order', g.own)
        order by g.n desc, g.first_at, g.reaction
      )
      from counted g
    ),
    'recent', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'user_id', l.user_id,
          'reaction', l.reaction,
          'date', public.unix_seconds(l.created_at),
          'unread', l.author_id = p_user_id and not l.seen,
          'mine', l.user_id = p_user_id
        )
        order by l.created_at, l.user_id, l.reaction
      )
      from latest l
    ), '[]'::jsonb),
    'can_see_list', (select bool_and(r.listed) from r)
  ) end;
$$;

-- Each user's picture of a message as a per-user payload part
-- {"<user id>": {"reactions": picture or null}}.
create or replace function public.message_reactions_part(
  p_chat_id int4, p_message_id int4, p_user_ids int4[]
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_object_agg(u::text, jsonb_build_object(
    'reactions', public.message_reactions_json(p_chat_id, p_message_id, u)
  ))
  from unnest(p_user_ids) u;
$$;

-- How many of a user's messages in a chat have a reaction they have not
-- seen, a history they cleared left out.
create or replace function public.unread_reaction_count(p_chat_id int4, p_user_id int4)
returns int4
language sql
stable
security definer
set search_path = ''
as $$
  select count(distinct mr.message_id)::int4
  from public.message_reactions mr
  join public.chat_members cm
    on cm.chat_id = mr.chat_id and cm.user_id = mr.author_id
  where mr.author_id = p_user_id
    and mr.chat_id = p_chat_id
    and not mr.seen
    and mr.message_id > coalesce(cm.cleared_up_to, 0);
$$;

-- The user's list entry of the chat again, when they have one: their
-- unread reactions moved.
create or replace function public.log_dialog(p_chat_id int4, p_user_id int4)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  part jsonb := public.dialog_part(p_chat_id, array[p_user_id]);
begin
  if part is not null then
    perform public.append_user_update(
      array[p_user_id], 'chat_summary', p_chat_id, null, '{}'::jsonb, part
    );
  end if;
end;
$$;

-- --- The log ------------------------------------------------------------------
-- message_reactions { reactions }  the message's picture for that user, null
--                                  when no reaction is left

alter table public.user_updates drop constraint if exists user_updates_kind_check;
alter table public.user_updates add constraint user_updates_kind_check
  check (kind in (
    'new_message', 'edit_message', 'delete_messages',
    'read_inbox', 'read_outbox',
    'chat_summary', 'chat_removed', 'pinned_order', 'draft',
    'notify_settings', 'filters', 'message_reactions'
  ));

-- As before, and an edit_message carries the member's picture of the
-- message beside it (reactions): a device replaces its copy of the message
-- whole, reactions included.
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
        jsonb_build_object('message', public.message_json(new)),
        public.message_reactions_part(new.chat_id, new.id, members)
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

-- A message deleted (flagged or removed) loses its reactions. Before the
-- change, so the counts are right in every update that follows it, and the
-- author hears that their unread reactions went.
create or replace function public.messages_drop_reactions()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  members int4[];
  unread boolean;
begin
  if exists (
    select 1 from public.message_reactions mr
    where mr.chat_id = old.chat_id and mr.message_id = old.id
  ) then
    -- Every member, though only the author is told: the delete's own
    -- trigger locks them all next, and one order holds for both.
    select array_agg(cm.user_id order by cm.user_id) into members
    from public.chat_members cm
    where cm.chat_id = old.chat_id;
    if members is not null then
      perform public.lock_user_sync(members);
    end if;
    select bool_or(not mr.seen) into unread
    from public.message_reactions mr
    where mr.chat_id = old.chat_id and mr.message_id = old.id;
    delete from public.message_reactions mr
    where mr.chat_id = old.chat_id and mr.message_id = old.id;
    if unread and old.sender_id = any (members) then
      perform public.log_dialog(old.chat_id, old.sender_id);
    end if;
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists messages_drop_reactions on public.messages;
create trigger messages_drop_reactions
  before delete on public.messages
  for each row
  execute function public.messages_drop_reactions();

drop trigger if exists messages_drop_reactions_on_soft_delete on public.messages;
create trigger messages_drop_reactions_on_soft_delete
  before update of flags on public.messages
  for each row
  when ((old.flags & 2) = 0 and (new.flags & 2) <> 0)
  execute function public.messages_drop_reactions();

-- --- The chat list ----------------------------------------------------------

-- As before, with unread_reactions counted from the rows.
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
      'unread_reactions', public.unread_reaction_count(d.chat_id, p_user_id),
      'read_inbox_max_id', d.read_inbox_max_id,
      'read_outbox_max_id', d.read_outbox_max_id,
      'marked_unread', d.marked_unread,
      'pinned_rank', d.pinned_rank,
      'folder', d.folder,
      'muted_until', public.unix_seconds(d.muted_until),
      'draft', case when d.draft is null then null
        else d.draft || jsonb_build_object('date', public.unix_seconds(d.draft_at)) end,
      'order_date', d.order_date,
      'contact', d.kind = 0 and (d.peer_id is null or exists (
        select 1 from public.contacts k
        where k.user_id = p_user_id and k.contact_id = d.peer_id
      )),
      'bot', d.kind = 0 and coalesce((d.peer_flags & 2) <> 0, false)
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
      peer.flags as peer_flags,
      nullif(coalesce(
        nullif(trim(concat_ws(' ', peer.first_name, peer.last_name)), ''),
        peer.username
      ), '') as peer_name,
      peer.avatar_url as peer_avatar_url
    from public.chat_members cm
    join public.chats c on c.id = cm.chat_id
    left join public.chat_last_message clm on clm.chat_id = cm.chat_id
    left join lateral (
      select u.id, u.flags, u.first_name, u.last_name, u.username, u.avatar_url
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

-- --- What a signed-in client writes ------------------------------------------

-- set_message_reactions — the caller's reactions on a message are now
-- [p_reactions], the whole set, the one chosen first in front; empty for
-- none. The message is [p_message_id], or the caller's own sent under
-- [p_client_message_id]. More than the chat's own limit: the oldest are
-- left out. A reaction kept keeps its time and whether it was seen.
--
-- Taking reactions off is always allowed. One the caller did not have is
-- refused with SQLSTATE RX001 and the reason as the message:
--
-- | Reason                      | When                                          |
-- |-----------------------------|-----------------------------------------------|
-- | reactions_off               | the chat's mode is none                       |
-- | reaction_not_allowed        | the member may not react (can_react)          |
-- | reaction_not_in_list        | the mode is list, it is not in it             |
-- | custom_reaction_unavailable | the mode is all, it is custom, the chat takes none |
-- | reaction_limit              | the message would hold too many different ones |
--
-- The last three only for a reaction that is not on the message: one that
-- is, is open to every member who may react.
--
-- A change goes to every member's log, and moves the message's changed_at
-- so changes_since lists it; the author's list entry follows when their
-- unread reactions moved. The set the caller has already writes nothing.
-- Answers { reactions: the caller's picture, or null }.
create or replace function public.set_message_reactions(
  p_chat_id int4,
  p_reactions text[],
  p_message_id int4 default null,
  p_client_message_id text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  wanted text[] := coalesce(p_reactions, '{}');
  held text[];
  added text[];
  new_here text[];
  target public.messages;
  rules public.chats;
  members int4[];
  unread_before int4;
begin
  perform public.require_member(p_chat_id, me);
  if (p_message_id is null) = (p_client_message_id is null) then
    raise exception 'name the message by its id or by its client id'
      using errcode = '22023';
  end if;
  if cardinality(wanted) > 100
    or array_position(wanted, null) is not null
    or cardinality(wanted) <> (select count(distinct w) from unnest(wanted) w)
    or exists (
      select 1 from unnest(wanted) w
      where char_length(w) > 256
        or w !~ '^(unicode:[0-9A-F]{4,6}(-[0-9A-F]{4,6})*|(document|external):.+)$'
    ) then
    raise exception 'reactions must be at most 100 distinct encoded content keys'
      using errcode = '22023';
  end if;

  select m.* into target
  from public.messages m
  where m.chat_id = p_chat_id
    and (m.id = p_message_id
      or (m.client_message_id = p_client_message_id and m.sender_id = me))
  for no key update;
  if target.id is null or (target.flags & 2) <> 0 then
    raise exception 'message_not_found' using errcode = 'P0002';
  end if;
  select array_agg(cm.user_id order by cm.user_id) into members
  from public.chat_members cm where cm.chat_id = p_chat_id;
  perform public.lock_user_sync(members);
  select c.* into rules from public.chats c where c.id = p_chat_id;

  if cardinality(wanted) > rules.reactions_own_limit then
    wanted := wanted[cardinality(wanted) - rules.reactions_own_limit + 1 :];
  end if;
  held := array(
    select mr.reaction from public.message_reactions mr
    where mr.chat_id = p_chat_id and mr.message_id = target.id and mr.user_id = me
    order by mr.chosen_order
  );
  if held = wanted then
    return jsonb_build_object(
      'reactions', public.message_reactions_json(p_chat_id, target.id, me)
    );
  end if;

  added := array(select w from unnest(wanted) w where w <> all (held));
  if cardinality(added) > 0 then
    if rules.reactions_mode = 'none' then
      raise exception 'reactions_off' using errcode = 'RX001';
    end if;
    if not (
      select cm.can_react from public.chat_members cm
      where cm.chat_id = p_chat_id and cm.user_id = me
    ) then
      raise exception 'reaction_not_allowed' using errcode = 'RX001';
    end if;
    -- Those nobody has put on the message yet.
    new_here := array(
      select a from unnest(added) a
      where not exists (
        select 1 from public.message_reactions mr
        where mr.chat_id = p_chat_id and mr.message_id = target.id
          and mr.reaction = a
      )
    );
    if rules.reactions_mode = 'list'
      and not (new_here <@ rules.reactions_list) then
      raise exception 'reaction_not_in_list' using errcode = 'RX001';
    end if;
    if rules.reactions_mode = 'all' and not rules.reactions_custom
      and exists (
        select 1 from unnest(new_here) a where a not like 'unicode:%'
      ) then
      raise exception 'custom_reaction_unavailable' using errcode = 'RX001';
    end if;
    if cardinality(new_here) > 0 and (
      select count(*) from (
        select mr.reaction from public.message_reactions mr
        where mr.chat_id = p_chat_id and mr.message_id = target.id
          and mr.user_id <> me
        union
        select w from unnest(wanted) w
      ) after_it
    ) > coalesce(rules.reactions_distinct_limit, 11) then
      raise exception 'reaction_limit' using errcode = 'RX001';
    end if;
  end if;

  unread_before := public.unread_reaction_count(p_chat_id, target.sender_id);
  delete from public.message_reactions mr
  where mr.chat_id = p_chat_id and mr.message_id = target.id
    and mr.user_id = me and mr.reaction <> all (wanted);
  insert into public.message_reactions as mr
    (chat_id, message_id, user_id, reaction, chosen_order, author_id, seen)
  select
    p_chat_id, target.id, me, w.reaction, w.place - 1, target.sender_id,
    target.sender_id = me or rules.kind = 2
  from unnest(wanted) with ordinality w (reaction, place)
  order by w.place
  on conflict (chat_id, message_id, user_id, reaction)
    do update set chosen_order = excluded.chosen_order;

  -- Nothing shown of the message changes, so no edit_message is logged;
  -- its trigger moves changed_at.
  update public.messages m set changed_at = clock_timestamp()
  where m.chat_id = p_chat_id and m.id = target.id;

  perform public.append_user_update(
    members, 'message_reactions', p_chat_id, target.id, '{}'::jsonb,
    public.message_reactions_part(p_chat_id, target.id, members)
  );
  if target.sender_id = any (members)
    and unread_before <> public.unread_reaction_count(p_chat_id, target.sender_id) then
    perform public.log_dialog(p_chat_id, target.sender_id);
  end if;
  return jsonb_build_object(
    'reactions', public.message_reactions_json(p_chat_id, target.id, me)
  );
end;
$$;

-- Marks the unread reactions on the caller's own messages as seen: those of
-- [p_message_ids], or every one of the chat when null. Each message read is
-- a message_reactions update to the caller, and their list entry follows
-- once; nobody else is told, and nothing unread writes nothing. Answers
-- { unread_reactions: the messages left }.
create or replace function public.mark_reactions_seen(
  p_chat_id int4, p_user_id int4, p_message_ids int4[]
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  read_now int4[];
  read_id int4;
begin
  -- The caller's counter is locked by every writer of a reaction in the
  -- chat too, so it alone holds off a change meanwhile.
  perform public.lock_user_sync(array[p_user_id]);
  with moved as (
    update public.message_reactions mr
    set seen = true
    where mr.author_id = p_user_id
      and mr.chat_id = p_chat_id
      and not mr.seen
      and (p_message_ids is null or mr.message_id = any (p_message_ids))
    returning mr.message_id
  )
  select array_agg(distinct moved.message_id order by moved.message_id)
  into read_now from moved;
  if read_now is not null then
    foreach read_id in array read_now loop
      perform public.append_user_update(
        array[p_user_id], 'message_reactions', p_chat_id, read_id, '{}'::jsonb,
        public.message_reactions_part(p_chat_id, read_id, array[p_user_id])
      );
    end loop;
    perform public.log_dialog(p_chat_id, p_user_id);
  end if;
  return jsonb_build_object(
    'unread_reactions', public.unread_reaction_count(p_chat_id, p_user_id)
  );
end;
$$;

-- read_reactions — the caller has seen the reactions on [p_message_ids]
-- (at most 1000). An id that is not theirs, or has nothing unread, is
-- passed over.
create or replace function public.read_reactions(p_chat_id int4, p_message_ids int4[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.require_member(p_chat_id, me);
  if coalesce(cardinality(p_message_ids), 0) not between 1 and 1000
    or array_position(p_message_ids, null) is not null then
    raise exception 'message_ids must be 1 to 1000 message ids' using errcode = '22023';
  end if;
  return public.mark_reactions_seen(p_chat_id, me, p_message_ids);
end;
$$;

-- read_all_reactions — the caller has seen every reaction in the chat.
create or replace function public.read_all_reactions(p_chat_id int4)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.require_member(p_chat_id, me);
  return public.mark_reactions_seen(p_chat_id, me, null);
end;
$$;

-- --- What a signed-in client reads -------------------------------------------

-- get_message_reactions — the caller's pictures of [p_message_ids] (at most
-- 1000), {"<message id>": picture}; a message without reactions is left
-- out. The history and the per-chat catch-up put them on their messages.
create or replace function public.get_message_reactions(p_chat_id int4, p_message_ids int4[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.require_member(p_chat_id, me);
  if coalesce(cardinality(p_message_ids), 0) > 1000 then
    raise exception 'message_ids must be at most 1000 message ids' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_object_agg(
      m.message_id::text,
      public.message_reactions_json(p_chat_id, m.message_id, me)
    )
    from (
      select distinct mr.message_id
      from public.message_reactions mr
      where mr.chat_id = p_chat_id and mr.message_id = any (p_message_ids)
    ) m
  ), '{}'::jsonb);
end;
$$;

-- get_message_reactors — who reacted to a message, the newest first, up to
-- [p_limit] (1 to 100) from the start or after the page that gave
-- [p_cursor]; with [p_reaction], those who chose it. Answers
-- { reactors: [{ user_id, reaction, date, unread, mine }], total,
--   next_cursor }: total under the filter, next_cursor null on the last
-- page. A message without reactions, and one in a channel (nobody is shown
-- who reacted there), answers an empty page of 0.
create or replace function public.get_message_reactors(
  p_chat_id int4,
  p_message_id int4,
  p_limit int4 default 50,
  p_reaction text default null,
  p_cursor text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  -- <microseconds>:<user id>:<reaction> of the last one given.
  after_it text[];
  answer jsonb;
begin
  perform public.require_member(p_chat_id, me);
  if p_limit is null or p_limit not between 1 and 100 then
    raise exception 'limit must be 1 to 100' using errcode = '22023';
  end if;
  if p_cursor is not null then
    after_it := regexp_match(p_cursor, '^(\d{1,18}):(\d{1,10}):(.+)$');
    if after_it is null then
      raise exception 'cursor is not a cursor' using errcode = '22023';
    end if;
  end if;

  with listed as (
    select
      mr.user_id, mr.reaction, mr.created_at, mr.author_id, mr.seen,
      public.unix_micros(mr.created_at) as at
    from public.message_reactions mr
    join public.chats c on c.id = mr.chat_id and c.kind <> 2
    where mr.chat_id = p_chat_id
      and mr.message_id = p_message_id
      and (p_reaction is null or mr.reaction = p_reaction)
  ),
  remaining as (
    select l.*, row_number() over (
      order by l.at desc, l.user_id desc, l.reaction desc
    ) as place
    from listed l
    where after_it is null
      or (l.at, l.user_id, l.reaction)
        < (after_it[1]::int8, after_it[2]::int8, after_it[3])
  )
  select jsonb_build_object(
    'reactors', coalesce(jsonb_agg(
      jsonb_build_object(
        'user_id', f.user_id,
        'reaction', f.reaction,
        'date', public.unix_seconds(f.created_at),
        'unread', f.author_id = me and not f.seen,
        'mine', f.user_id = me
      )
      order by f.place
    ), '[]'::jsonb),
    'total', (select count(*) from listed),
    'next_cursor', case when (select count(*) from remaining) > p_limit then
      max(f.at || ':' || f.user_id || ':' || f.reaction)
        filter (where f.place = p_limit)
      end
  ) into answer
  from remaining f
  where f.place <= p_limit;
  return answer;
end;
$$;

-- get_oldest_unread_reaction — the caller's oldest message in the chat with
-- a reaction they have not seen, or null.
create or replace function public.get_oldest_unread_reaction(p_chat_id int4)
returns int4
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.require_member(p_chat_id, me);
  return (
    select min(mr.message_id)
    from public.message_reactions mr
    join public.chat_members cm
      on cm.chat_id = mr.chat_id and cm.user_id = mr.author_id
    where mr.author_id = me
      and mr.chat_id = p_chat_id
      and not mr.seen
      and mr.message_id > coalesce(cm.cleared_up_to, 0)
  );
end;
$$;

-- get_reaction_rules — what the caller may react with in the chat:
-- { mode, list, own_limit, distinct_limit, custom, can_react }, the
-- defaults filled in.
create or replace function public.get_reaction_rules(p_chat_id int4)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.require_member(p_chat_id, me);
  return (
    select jsonb_build_object(
      'mode', c.reactions_mode,
      'list', to_jsonb(c.reactions_list),
      'own_limit', c.reactions_own_limit,
      'distinct_limit', coalesce(c.reactions_distinct_limit, 11),
      'custom', c.reactions_custom,
      'can_react', cm.can_react
    )
    from public.chats c
    join public.chat_members cm on cm.chat_id = c.id and cm.user_id = me
    where c.id = p_chat_id
  );
end;
$$;

-- --- Access -------------------------------------------------------------------

revoke execute on function public.message_reactions_json(int4, int4, int4) from public, anon, authenticated;
revoke execute on function public.message_reactions_part(int4, int4, int4[]) from public, anon, authenticated;
revoke execute on function public.unread_reaction_count(int4, int4) from public, anon, authenticated;
revoke execute on function public.log_dialog(int4, int4) from public, anon, authenticated;
revoke execute on function public.mark_reactions_seen(int4, int4, int4[]) from public, anon, authenticated;
revoke execute on function public.messages_drop_reactions() from public, anon, authenticated;

revoke execute on function public.set_message_reactions(int4, text[], int4, text) from public, anon;
revoke execute on function public.read_reactions(int4, int4[]) from public, anon;
revoke execute on function public.read_all_reactions(int4) from public, anon;
revoke execute on function public.get_message_reactions(int4, int4[]) from public, anon;
revoke execute on function public.get_message_reactors(int4, int4, int4, text, text) from public, anon;
revoke execute on function public.get_oldest_unread_reaction(int4) from public, anon;
revoke execute on function public.get_reaction_rules(int4) from public, anon;

grant execute on function public.set_message_reactions(int4, text[], int4, text) to authenticated;
grant execute on function public.read_reactions(int4, int4[]) to authenticated;
grant execute on function public.read_all_reactions(int4) to authenticated;
grant execute on function public.get_message_reactions(int4, int4[]) to authenticated;
grant execute on function public.get_message_reactors(int4, int4, int4, text, text) to authenticated;
grant execute on function public.get_oldest_unread_reaction(int4) to authenticated;
grant execute on function public.get_reaction_rules(int4) to authenticated;
