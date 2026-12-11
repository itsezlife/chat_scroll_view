-- The user's chat filters (folder tabs) and contacts.
--
-- A chat filter is a saved rule over the user's chat list: the kinds of
-- chat it includes (contacts, non-contacts, groups, channels, bots), what
-- it leaves out (muted, read, archived chats), chats it always and never
-- shows, and its own pinned chats. The device decides which chats a filter
-- shows; the server keeps the rules and logs each change as one `filters`
-- update carrying the whole list (it is small: at most 10 filters).
--
-- A contact is a user the caller added. A direct chat's entry says whether
-- its other user is a contact (`contact`) and whether a bot (`bot`, the
-- `users.flags` BOT bit 0x0002); the caller's own saved chat (a direct chat
-- with no other member) counts as a contact. Adding or removing a contact
-- logs a `chat_summary` of each direct chat with them.
--
-- Limits: 10 filters a user, 100 chats a filter names (always shown and
-- pinned together), a title of 1 to 12 characters, filter ids 2 to 255
-- (the client picks the lowest free one).
--
-- Errors (SQLSTATE 22023 unless said): filter_limit, filter_chat_limit,
-- pinned_limit, filter_not_found (P0002), contact_not_found (P0002), and a
-- malformed field.

-- --- The log kind ----------------------------------------------------------

alter table public.user_updates drop constraint if exists user_updates_kind_check;
alter table public.user_updates add constraint user_updates_kind_check
  check (kind in (
    'new_message', 'edit_message', 'delete_messages',
    'read_inbox', 'read_outbox',
    'chat_summary', 'chat_removed', 'pinned_order', 'draft',
    'filters'
  ));

-- --- Contacts ----------------------------------------------------------------

create table if not exists public.contacts (
  -- Whose contact it is.
  user_id int4 not null references public.users (id) on delete cascade,
  -- The user added.
  contact_id int4 not null references public.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, contact_id),
  check (user_id <> contact_id)
);

comment on table public.contacts is
  'Each user''s contacts: written by add_contact / remove_contact, read by user_dialogs (a direct chat''s contact flag) and get_contacts.';

alter table public.contacts enable row level security;
revoke insert, update, delete, truncate on public.contacts from anon, authenticated;

create policy contacts_select_own on public.contacts
  for select to authenticated
  using (user_id = (select public.current_user_id()));

-- --- Chat filters --------------------------------------------------------------

create table if not exists public.chat_filters (
  user_id int4 not null references public.users (id) on delete cascade,
  -- The filter's id among the user's, picked by the client.
  id int4 not null check (id between 2 and 255),
  -- Its place among the user's filters (0 first).
  position int4 not null check (position >= 0),
  title text not null check (char_length(btrim(title)) between 1 and 12),
  -- The kinds of chat it includes.
  include_kinds text[] not null default '{}' check (
    include_kinds <@ array['contacts', 'non_contacts', 'groups', 'channels', 'bots']
  ),
  exclude_muted boolean not null default false,
  exclude_read boolean not null default false,
  exclude_archived boolean not null default false,
  primary key (user_id, id)
);

create table if not exists public.chat_filter_chats (
  user_id int4 not null,
  filter_id int4 not null,
  chat_id int4 not null references public.chats (id) on delete cascade,
  -- always: shown whatever the rule (pinned when pinned_rank is set);
  -- never: never shown.
  role text not null check (role in ('always', 'never')),
  -- The place among the filter's own pinned chats (0 on top), or null.
  pinned_rank int4 check (pinned_rank is null or (role = 'always' and pinned_rank >= 0)),
  primary key (user_id, filter_id, chat_id),
  foreign key (user_id, filter_id)
    references public.chat_filters (user_id, id) on delete cascade
);

comment on table public.chat_filters is
  'Each user''s chat filters (folder tabs): the rule, its place; written by the chat filter RPCs, each write logging one filters update.';
comment on table public.chat_filter_chats is
  'The chats a chat filter names: always (pinned with a rank) or never.';

alter table public.chat_filters enable row level security;
alter table public.chat_filter_chats enable row level security;
revoke insert, update, delete, truncate on public.chat_filters from anon, authenticated;
revoke insert, update, delete, truncate on public.chat_filter_chats from anon, authenticated;

create policy chat_filters_select_own on public.chat_filters
  for select to authenticated
  using (user_id = (select public.current_user_id()));

create policy chat_filter_chats_select_own on public.chat_filter_chats
  for select to authenticated
  using (user_id = (select public.current_user_id()));

-- The most filters a user has, and the most chats one names.
create or replace function public.chat_filter_limit()
returns int4 language sql immutable as $$ select 10 $$;

create or replace function public.chat_filter_chat_limit()
returns int4 language sql immutable as $$ select 100 $$;

-- A user's chat filters as the update and get_chat_filters carry them, in
-- order: [{ id, title, include_kinds, exclude_muted, exclude_read,
-- exclude_archived, always, never, pinned }], the chat sets as chat ids
-- (always without the pinned ones, pinned top first).
create or replace function public.chat_filters_json(p_user_id int4)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', f.id,
      'title', f.title,
      'include_kinds', to_jsonb(f.include_kinds),
      'exclude_muted', f.exclude_muted,
      'exclude_read', f.exclude_read,
      'exclude_archived', f.exclude_archived,
      'always', coalesce((
        select jsonb_agg(c.chat_id order by c.chat_id)
        from public.chat_filter_chats c
        where c.user_id = f.user_id and c.filter_id = f.id
          and c.role = 'always' and c.pinned_rank is null
      ), '[]'::jsonb),
      'never', coalesce((
        select jsonb_agg(c.chat_id order by c.chat_id)
        from public.chat_filter_chats c
        where c.user_id = f.user_id and c.filter_id = f.id and c.role = 'never'
      ), '[]'::jsonb),
      'pinned', coalesce((
        select jsonb_agg(c.chat_id order by c.pinned_rank)
        from public.chat_filter_chats c
        where c.user_id = f.user_id and c.filter_id = f.id
          and c.pinned_rank is not null
      ), '[]'::jsonb)
    ) order by f.position
  ), '[]'::jsonb)
  from public.chat_filters f
  where f.user_id = p_user_id;
$$;

-- Appends one filters update to [p_user_id]'s log: the whole list.
create or replace function public.log_chat_filters(p_user_id int4)
returns void
language sql
security definer
set search_path = ''
as $$
  select public.append_user_update(
    array[p_user_id], 'filters', null, null,
    jsonb_build_object('filters', public.chat_filters_json(p_user_id))
  );
$$;

-- Renumbers [p_user_id]'s filters 0, 1, … in their order.
create or replace function public.renumber_chat_filters(p_user_id int4)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.chat_filters f
  set position = o.place - 1
  from (
    select id, row_number() over (order by position, id) as place
    from public.chat_filters where user_id = p_user_id
  ) o
  where f.user_id = p_user_id and f.id = o.id and f.position <> o.place - 1;
$$;

-- The chat ids of [p_ids] (a JSON array) the caller is in, distinct, in
-- their order; a chat the caller is not in is passed over.
create or replace function public.member_chat_ids(p_user_id int4, p_ids jsonb)
returns int4[]
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  result int4[];
begin
  if p_ids is null or p_ids = 'null'::jsonb then
    return '{}';
  end if;
  if jsonb_typeof(p_ids) <> 'array' then
    raise exception 'chat sets must be arrays of chat ids' using errcode = '22023';
  end if;
  select coalesce(array_agg(x.id order by x.first), '{}') into result
  from (
    select (e.value #>> '{}')::int4 as id, min(e.ordinality) as first
    from jsonb_array_elements(p_ids) with ordinality e(value, ordinality)
    group by 1
  ) x
  where exists (
    select 1 from public.chat_members cm
    where cm.user_id = p_user_id and cm.chat_id = x.id
  );
  return result;
end;
$$;

-- --- What a signed-in client calls ------------------------------------------

-- get_chat_filters — the caller's chat filters, in order.
create or replace function public.get_chat_filters()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select public.chat_filters_json(public.require_user_id());
$$;

-- save_chat_filter — makes the caller's filter [p_filter] ({ id, title,
-- include_kinds, exclude_muted, exclude_read, exclude_archived, always,
-- never, pinned }) or edits the one of its id, whole; a new one goes last.
-- Chats the caller is not in are passed over; a pinned chat is shown
-- always, so it leaves always and never, and never leaves what always
-- names. A change appends one filters update. Answers the filters.
create or replace function public.save_chat_filter(p_filter jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  fid int4;
  kinds text[];
  pinned int4[];
  always_ids int4[];
  never_ids int4[];
  before jsonb;
begin
  if p_filter is null or jsonb_typeof(p_filter) <> 'object' then
    raise exception 'p_filter must be an object' using errcode = '22023';
  end if;
  fid := (p_filter ->> 'id')::int4;
  if fid is null or fid not between 2 and 255 then
    raise exception 'id must be 2 to 255' using errcode = '22023';
  end if;
  if char_length(btrim(coalesce(p_filter ->> 'title', ''))) not between 1 and 12 then
    raise exception 'title must be 1 to 12 characters' using errcode = '22023';
  end if;
  select coalesce(array_agg(distinct k), '{}') into kinds
  from jsonb_array_elements_text(coalesce(p_filter -> 'include_kinds', '[]'::jsonb)) k;
  if not kinds <@ array['contacts', 'non_contacts', 'groups', 'channels', 'bots'] then
    raise exception 'include_kinds has an unknown kind' using errcode = '22023';
  end if;

  perform public.lock_user_sync(array[me]);
  before := public.chat_filters_json(me);

  pinned := public.member_chat_ids(me, p_filter -> 'pinned');
  always_ids := array(
    select c from unnest(public.member_chat_ids(me, p_filter -> 'always')) c
    where c <> all(pinned)
  );
  never_ids := array(
    select c from unnest(public.member_chat_ids(me, p_filter -> 'never')) c
    where c <> all(pinned) and c <> all(always_ids)
  );
  if cardinality(pinned) + cardinality(always_ids) > public.chat_filter_chat_limit() then
    raise exception 'filter_chat_limit' using errcode = '22023',
      hint = 'A filter names at most 100 chats.';
  end if;

  if not exists (select 1 from public.chat_filters where user_id = me and id = fid) then
    if (select count(*) from public.chat_filters where user_id = me)
        >= public.chat_filter_limit() then
      raise exception 'filter_limit' using errcode = '22023',
        hint = 'Delete a filter first.';
    end if;
    insert into public.chat_filters (user_id, id, position, title)
    values (
      me, fid,
      coalesce((select max(position) + 1 from public.chat_filters where user_id = me), 0),
      btrim(p_filter ->> 'title')
    );
  end if;
  update public.chat_filters
  set title = btrim(p_filter ->> 'title'),
      include_kinds = kinds,
      exclude_muted = coalesce((p_filter ->> 'exclude_muted')::boolean, false),
      exclude_read = coalesce((p_filter ->> 'exclude_read')::boolean, false),
      exclude_archived = coalesce((p_filter ->> 'exclude_archived')::boolean, false)
  where user_id = me and id = fid;

  delete from public.chat_filter_chats where user_id = me and filter_id = fid;
  insert into public.chat_filter_chats (user_id, filter_id, chat_id, role, pinned_rank)
  select me, fid, p.c, 'always', p.i - 1
  from unnest(pinned) with ordinality p(c, i)
  union all
  select me, fid, a, 'always', null from unnest(always_ids) a
  union all
  select me, fid, n, 'never', null from unnest(never_ids) n;

  if public.chat_filters_json(me) is distinct from before then
    perform public.log_chat_filters(me);
  end if;
  return public.chat_filters_json(me);
end;
$$;

-- delete_chat_filter — deletes the caller's filter [p_id]; the others keep
-- their order. Deleting one that is gone changes nothing. A change appends
-- one filters update. Answers the filters.
create or replace function public.delete_chat_filter(p_id int4)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.lock_user_sync(array[me]);
  delete from public.chat_filters where user_id = me and id = p_id;
  if found then
    perform public.renumber_chat_filters(me);
    perform public.log_chat_filters(me);
  end if;
  return public.chat_filters_json(me);
end;
$$;

-- reorder_chat_filters — puts the caller's filters in the order of
-- [p_ids]: the filters it does not name first (made since, on another
-- device), as they were, then the named ones in its order; an id of no
-- filter is passed over. A change appends one filters update. Answers the
-- filters.
create or replace function public.reorder_chat_filters(p_ids int4[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  wanted int4[] := coalesce(p_ids, '{}');
  sequence int4[];
  changed int4;
begin
  perform public.lock_user_sync(array[me]);
  sequence := coalesce((
    select array_agg(f.id order by f.position)
    from public.chat_filters f
    where f.user_id = me and f.id <> all(wanted)
  ), '{}') || coalesce((
    select array_agg(w.id order by w.i)
    from (
      select w.id, min(w.i) as i
      from unnest(wanted) with ordinality w(id, i)
      group by w.id
    ) w
    where exists (select 1 from public.chat_filters f where f.user_id = me and f.id = w.id)
  ), '{}');
  update public.chat_filters f
  set position = array_position(sequence, f.id) - 1
  where f.user_id = me and f.position <> array_position(sequence, f.id) - 1;
  get diagnostics changed = row_count;
  if changed > 0 then
    perform public.log_chat_filters(me);
  end if;
  return public.chat_filters_json(me);
end;
$$;

-- pin_in_filter — pins [p_chat_id] on top of the caller's filter
-- [p_filter]'s own pinned chats ([p_pinned] true), shown always from then
-- on; or unpins it (false), which takes it out of the filter's named chats
-- (the rule alone decides it then). Pinning past the chats the filter
-- names is refused (pinned_limit). A change appends one filters update.
-- Answers the filters.
create or replace function public.pin_in_filter(
  p_filter int4,
  p_chat_id int4,
  p_pinned boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  rank int4;
begin
  if p_pinned is null then
    raise exception 'p_pinned must be true or false' using errcode = '22023';
  end if;
  perform public.require_member(p_chat_id, me);
  perform public.lock_user_sync(array[me]);
  if not exists (select 1 from public.chat_filters where user_id = me and id = p_filter) then
    raise exception 'filter_not_found' using errcode = 'P0002';
  end if;
  select c.pinned_rank into rank from public.chat_filter_chats c
  where c.user_id = me and c.filter_id = p_filter and c.chat_id = p_chat_id;

  if p_pinned and rank is null then
    if (
      select count(*) from public.chat_filter_chats c
      where c.user_id = me and c.filter_id = p_filter and c.role = 'always'
        and c.chat_id <> p_chat_id
    ) >= public.chat_filter_chat_limit() then
      raise exception 'pinned_limit' using errcode = '22023',
        hint = 'A filter names at most 100 chats.';
    end if;
    update public.chat_filter_chats c
    set pinned_rank = c.pinned_rank + 1
    where c.user_id = me and c.filter_id = p_filter and c.pinned_rank is not null;
    insert into public.chat_filter_chats (user_id, filter_id, chat_id, role, pinned_rank)
    values (me, p_filter, p_chat_id, 'always', 0)
    on conflict (user_id, filter_id, chat_id)
      do update set role = 'always', pinned_rank = 0;
    perform public.log_chat_filters(me);
  elsif not p_pinned and rank is not null then
    delete from public.chat_filter_chats c
    where c.user_id = me and c.filter_id = p_filter and c.chat_id = p_chat_id;
    update public.chat_filter_chats c
    set pinned_rank = c.pinned_rank - 1
    where c.user_id = me and c.filter_id = p_filter and c.pinned_rank > rank;
    perform public.log_chat_filters(me);
  end if;
  return public.chat_filters_json(me);
end;
$$;

-- reorder_filter_pinned — puts the caller's filter [p_filter]'s pinned
-- chats in the order of [p_chat_ids]: the pinned ones it does not name
-- first, as they were, then the named ones in its order; a chat not
-- pinned there is passed over (a move never pins). A change appends one
-- filters update. Answers the filters.
create or replace function public.reorder_filter_pinned(
  p_filter int4,
  p_chat_ids int4[]
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  wanted int4[] := coalesce(p_chat_ids, '{}');
  ours int4[];
  sequence int4[];
  changed int4;
begin
  perform public.lock_user_sync(array[me]);
  if not exists (select 1 from public.chat_filters where user_id = me and id = p_filter) then
    raise exception 'filter_not_found' using errcode = 'P0002';
  end if;
  select array_agg(c.chat_id order by c.pinned_rank) into ours
  from public.chat_filter_chats c
  where c.user_id = me and c.filter_id = p_filter and c.pinned_rank is not null;
  if ours is null then
    return public.chat_filters_json(me);
  end if;
  sequence := coalesce((
    select array_agg(o.c order by o.i)
    from unnest(ours) with ordinality o(c, i)
    where o.c <> all(wanted)
  ), '{}') || coalesce((
    select array_agg(w.c order by w.i)
    from (
      select w.c, min(w.i) as i
      from unnest(wanted) with ordinality w(c, i)
      group by w.c
    ) w
    where w.c = any(ours)
  ), '{}');
  update public.chat_filter_chats c
  set pinned_rank = array_position(sequence, c.chat_id) - 1
  where c.user_id = me and c.filter_id = p_filter and c.pinned_rank is not null
    and c.pinned_rank <> array_position(sequence, c.chat_id) - 1;
  get diagnostics changed = row_count;
  if changed > 0 then
    perform public.log_chat_filters(me);
  end if;
  return public.chat_filters_json(me);
end;
$$;

-- A chat the user leaves leaves their filters too: one filters update when
-- a filter named it.
create or replace function public.chat_members_leave_filters()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.chat_filter_chats c
  where c.user_id = old.user_id and c.chat_id = old.chat_id;
  if found then
    perform public.log_chat_filters(old.user_id);
  end if;
  return null;
end;
$$;

drop trigger if exists chat_members_leave_filters on public.chat_members;

create trigger chat_members_leave_filters
  after delete on public.chat_members
  for each row
  execute function public.chat_members_leave_filters();

-- --- Contacts: RPCs ------------------------------------------------------------

-- Logs a chat_summary of each direct chat [p_user_id] shares with
-- [p_other]: its contact flag moved.
create or replace function public.log_direct_chats_with(p_user_id int4, p_other int4)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  chat int4;
begin
  for chat in
    select mine.chat_id
    from public.chat_members mine
    join public.chats c on c.id = mine.chat_id and c.kind = 0
    join public.chat_members theirs
      on theirs.chat_id = mine.chat_id and theirs.user_id = p_other
    where mine.user_id = p_user_id
  loop
    perform public.append_user_update(
      array[p_user_id], 'chat_summary', chat, null, '{}'::jsonb,
      public.dialog_part(chat, array[p_user_id])
    );
  end loop;
end;
$$;

-- get_contacts — the caller's contacts: [{ user_id, first_name, last_name,
-- username, avatar_url, bot }], by name.
create or replace function public.get_contacts()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'user_id', u.id,
      'first_name', u.first_name,
      'last_name', u.last_name,
      'username', u.username,
      'avatar_url', u.avatar_url,
      'bot', (u.flags & 2) <> 0
    ) order by lower(coalesce(u.first_name, u.username, '')), u.id
  ), '[]'::jsonb)
  from public.contacts k
  join public.users u on u.id = k.contact_id
  where k.user_id = public.require_user_id();
$$;

-- add_contact — adds [p_user_id] to the caller's contacts; adding one twice
-- changes nothing. A change logs a chat_summary of each direct chat with
-- them. Answers whether it changed anything.
create or replace function public.add_contact(p_user_id int4)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  if p_user_id is null or p_user_id = me
    or not exists (select 1 from public.users where id = p_user_id) then
    raise exception 'contact_not_found' using errcode = 'P0002';
  end if;
  perform public.lock_user_sync(array[me]);
  insert into public.contacts (user_id, contact_id) values (me, p_user_id)
  on conflict do nothing;
  if not found then
    return false;
  end if;
  perform public.log_direct_chats_with(me, p_user_id);
  return true;
end;
$$;

-- remove_contact — takes [p_user_id] out of the caller's contacts; one that
-- is not a contact changes nothing. A change logs a chat_summary of each
-- direct chat with them. Answers whether it changed anything.
create or replace function public.remove_contact(p_user_id int4)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  perform public.lock_user_sync(array[me]);
  delete from public.contacts where user_id = me and contact_id = p_user_id;
  if not found then
    return false;
  end if;
  perform public.log_direct_chats_with(me, p_user_id);
  return true;
end;
$$;

-- --- The chat list's entries, with contact and bot ---------------------------

-- As 20261209000000 defined them, plus `contact` (a direct chat whose other
-- user is the caller's contact, or the saved chat) and `bot` (a direct
-- chat whose other user has the BOT flag).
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

-- --- Grants ----------------------------------------------------------------------

revoke execute on function public.chat_filters_json(int4) from public, anon, authenticated;
revoke execute on function public.log_chat_filters(int4) from public, anon, authenticated;
revoke execute on function public.renumber_chat_filters(int4) from public, anon, authenticated;
revoke execute on function public.member_chat_ids(int4, jsonb) from public, anon, authenticated;
revoke execute on function public.log_direct_chats_with(int4, int4) from public, anon, authenticated;
revoke execute on function public.chat_members_leave_filters() from public, anon, authenticated;

revoke execute on function public.get_chat_filters() from public, anon;
revoke execute on function public.save_chat_filter(jsonb) from public, anon;
revoke execute on function public.delete_chat_filter(int4) from public, anon;
revoke execute on function public.reorder_chat_filters(int4[]) from public, anon;
revoke execute on function public.pin_in_filter(int4, int4, boolean) from public, anon;
revoke execute on function public.reorder_filter_pinned(int4, int4[]) from public, anon;
revoke execute on function public.get_contacts() from public, anon;
revoke execute on function public.add_contact(int4) from public, anon;
revoke execute on function public.remove_contact(int4) from public, anon;

grant execute on function public.get_chat_filters() to authenticated;
grant execute on function public.save_chat_filter(jsonb) to authenticated;
grant execute on function public.delete_chat_filter(int4) to authenticated;
grant execute on function public.reorder_chat_filters(int4[]) to authenticated;
grant execute on function public.pin_in_filter(int4, int4, boolean) to authenticated;
grant execute on function public.reorder_filter_pinned(int4, int4[]) to authenticated;
grant execute on function public.get_contacts() to authenticated;
grant execute on function public.add_contact(int4) to authenticated;
grant execute on function public.remove_contact(int4) to authenticated;

grant select on public.contacts to authenticated;
grant select on public.chat_filters to authenticated;
grant select on public.chat_filter_chats to authenticated;
