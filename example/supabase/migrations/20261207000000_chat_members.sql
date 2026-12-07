-- Account sync, part 1: who is in which chat, and each member's own state
-- of it.
--
-- A user is a Supabase Auth user (anonymous sign-in is enough) bound to a
-- row of public.users. chat_members holds the membership and everything
-- the chat list shows that differs per user: the read marks, the unread
-- and mention counters (kept by the server, never derived by a client),
-- pinned rank, folder, mute, draft and the marked-unread flag.
--
-- The counters are kept by the triggers of the next migration
-- (20261207000100_user_update_log.sql); this one creates the tables, the
-- counting rules and fills them from what exists: every reader of
-- chat_read_state and every sender becomes a member, counted from its
-- read mark.

-- --- Users bound to Supabase Auth -----------------------------------------

-- auth_id — the Supabase Auth user this row belongs to; null for a user no
-- one has signed in as (seeded users until claimed, older demo rows).
alter table public.users
  add column if not exists auth_id uuid unique
    references auth.users (id) on delete set null;

comment on column public.users.auth_id is
  'Supabase Auth user signed in as this user; null when none. Never sent in JSON.';

-- New users (join_demo) take ids from 1000 up, clear of the seeded ones.
create sequence if not exists public.users_id_seq owned by public.users.id;
select setval(
  'public.users_id_seq',
  greatest(1000, (select coalesce(max(id), 0) + 1 from public.users)),
  false
);
alter table public.users
  alter column id set default nextval('public.users_id_seq');

-- The signed-in caller's user id, or null (not signed in, or signed in but
-- not yet bound by join_demo). Security definer so row level security
-- policies can call it without reading users themselves.
create or replace function public.current_user_id()
returns int4
language sql
stable
security definer
set search_path = ''
as $$
  select u.id from public.users u where u.auth_id = auth.uid();
$$;

comment on function public.current_user_id() is
  'The public.users id bound to auth.uid(), or null; what every per-user policy and sync function keys on.';

-- --- Membership and per-user chat state ----------------------------------

create table if not exists public.chat_members (
  chat_id int4 not null references public.chats (id) on delete cascade,
  user_id int4 not null references public.users (id) on delete cascade,
  joined_at timestamptz not null default now(),
  -- The newest message id this member has read (0: none). Only rises.
  read_inbox_max_id int4 not null default 0
    check (read_inbox_max_id >= 0),
  -- The newest id any other member has read: this member's own messages up
  -- to it show as read (the double check). Only rises.
  read_outbox_max_id int4 not null default 0
    check (read_outbox_max_id >= 0),
  -- Messages above read_inbox_max_id, not this member's own, not deleted.
  unread_count int4 not null default 0 check (unread_count >= 0),
  -- Of those, the ones that mention this member (message_mentions).
  unread_mentions int4 not null default 0 check (unread_mentions >= 0),
  -- Marked unread by hand; cleared when the member reads.
  marked_unread boolean not null default false,
  -- Place among the member's pinned chats, 1 first; null when not pinned.
  pinned_rank int4 check (pinned_rank is null or pinned_rank > 0),
  -- 0 the main list, 1 the archive.
  folder int2 not null default 0 check (folder in (0, 1)),
  -- Muted until then (far future: for good); null when not muted.
  muted_until timestamptz,
  -- The unsent text, { "text": …, "rich_content"?: …, "reply_to_id"?: … };
  -- draft_at is the server's time of the last change (null with no draft).
  draft jsonb check (draft is null or jsonb_typeof(draft) = 'object'),
  draft_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (chat_id, user_id),
  constraint chat_members_draft_dated check ((draft is null) = (draft_at is null)),
  -- Deferred: reordering the pinned chats moves ranks past each other.
  constraint chat_members_pinned_rank_key unique (user_id, pinned_rank)
    deferrable initially deferred
);

create index if not exists chat_members_user_idx
  on public.chat_members (user_id);

comment on table public.chat_members is
  'Membership and each member''s state of a chat: read marks, unread and mention counters (server-kept), pinned rank, folder, mute, draft, marked unread.';
comment on column public.chat_members.read_inbox_max_id is
  'Newest message id the member has read (0 none); only rises. JSON read_inbox_max_id.';
comment on column public.chat_members.read_outbox_max_id is
  'Newest id another member has read: own messages up to it are read. Only rises. JSON read_outbox_max_id.';
comment on column public.chat_members.unread_count is
  'Messages above read_inbox_max_id, not the member''s own, not deleted; kept by the triggers. JSON unread_count.';
comment on column public.chat_members.unread_mentions is
  'Unread messages that mention the member; kept by the triggers. JSON unread_mentions.';
comment on column public.chat_members.pinned_rank is
  'Order among pinned chats, 1 first; null when not pinned. JSON pinned_rank.';
comment on column public.chat_members.folder is
  '0 main list, 1 archive. JSON folder.';
comment on column public.chat_members.muted_until is
  'Muted until this time; null when not muted. JSON muted_until (Unix seconds or null).';
comment on column public.chat_members.draft is
  'Unsent draft object {text, rich_content?, reply_to_id?}; null when none. JSON draft (with date).';
comment on column public.chat_members.draft_at is
  'Server time of the last draft change; null with no draft.';

-- Whether the caller is a member of the chat; for row level security.
create or replace function public.is_chat_member(p_chat_id int4)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.chat_members cm
    where cm.chat_id = p_chat_id
      and cm.user_id = public.current_user_id()
  );
$$;

-- --- Mentions ------------------------------------------------------------

-- message_mentions — the members a message mentions, so a read can count
-- the mentions left above it. A message mentions a user through a rich
-- span with the MENTION style (0x0080) whose meta names the user
-- ({"user_id": n}), or by replying to that user's message. The sender
-- never mentions themself.
create table if not exists public.message_mentions (
  chat_id int4 not null,
  message_id int4 not null,
  user_id int4 not null references public.users (id) on delete cascade,
  primary key (chat_id, message_id, user_id),
  foreign key (chat_id, message_id)
    references public.messages (chat_id, id) on delete cascade
);

create index if not exists message_mentions_user_idx
  on public.message_mentions (user_id, chat_id, message_id);

comment on table public.message_mentions is
  'Users a message mentions (a MENTION rich span naming them, or a reply to their message); counts unread mentions.';

create or replace function public.message_mentioned_users(m public.messages)
returns int4[]
language sql
stable
set search_path = ''
as $$
  select coalesce(array_agg(distinct x.user_id order by x.user_id), '{}')
  from (
    select (span -> 'meta' ->> 'user_id')::int4 as user_id
    from jsonb_array_elements(
      case when jsonb_typeof(m.rich_content) = 'array'
        then m.rich_content else '[]'::jsonb end
    ) span
    where jsonb_typeof(span) = 'object'
      and (span ->> 'style') ~ '^\d{1,5}$'
      and ((span ->> 'style')::int4 & 128) <> 0
      and (span -> 'meta' ->> 'user_id') ~ '^\d{1,9}$'
    union
    select r.sender_id
    from public.messages r
    where r.chat_id = m.chat_id
      and r.id = m.reply_to_id
  ) x
  where x.user_id <> m.sender_id;
$$;

comment on function public.message_mentioned_users(public.messages) is
  'Users a message mentions: MENTION spans (style 0x0080, meta.user_id) and the sender of the message it replies to; never its own sender.';

-- Recounts a member's unread and mention counters from the messages above
-- the read mark. The triggers keep the counters by increments; a read (the
-- mark moves past an unknown number of messages) and the backfill count.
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
        and m.id > cm.read_inbox_max_id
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
        and mm.message_id > cm.read_inbox_max_id
        and (m.flags & 2) = 0
    )
  where cm.chat_id = p_chat_id
    and cm.user_id = p_user_id;
$$;

-- --- Backfill: every reader and every sender is a member ----------------

insert into public.chat_members (chat_id, user_id, read_inbox_max_id)
select p.chat_id, p.user_id, coalesce(crs.last_read_message_id, newest.id, 0)
from (
  select chat_id, user_id from public.chat_read_state
  union
  select distinct chat_id, sender_id from public.messages
) p
left join public.chat_read_state crs
  on crs.chat_id = p.chat_id and crs.user_id = p.user_id
left join lateral (
  select max(m.id) as id from public.messages m where m.chat_id = p.chat_id
) newest on true
on conflict (chat_id, user_id) do nothing;

insert into public.message_mentions (chat_id, message_id, user_id)
select m.chat_id, m.id, u.user_id
from public.messages m
cross join lateral unnest(public.message_mentioned_users(m)) as u (user_id)
join public.chat_members cm
  on cm.chat_id = m.chat_id and cm.user_id = u.user_id
where (m.flags & 2) = 0
on conflict do nothing;

update public.chat_members cm
set read_outbox_max_id = coalesce((
  select max(o.read_inbox_max_id)
  from public.chat_members o
  where o.chat_id = cm.chat_id and o.user_id <> cm.user_id
), 0);

select public.recount_chat_member(cm.chat_id, cm.user_id)
from public.chat_members cm;

update public.chats c
set member_count = greatest(1, (
  select count(*) from public.chat_members cm where cm.chat_id = c.id
));

-- --- Row level security --------------------------------------------------
-- A signed-in user (role authenticated, anonymous sign-ins included) reads
-- their own memberships and the chats, messages and previews of chats they
-- are in. The anon policies of the single demo chat stay as they were.
-- Writes go through the functions of the next migrations, never straight
-- to these tables.

alter table public.chat_members enable row level security;
alter table public.message_mentions enable row level security;

revoke insert, update, delete, truncate on public.chat_members from anon, authenticated;
revoke all on public.message_mentions from anon, authenticated;

create policy member_select_own on public.chat_members
  for select to authenticated
  using (user_id = (select public.current_user_id()));

create policy authenticated_select_users on public.users
  for select to authenticated
  using (true);

create policy member_select_chats on public.chats
  for select to authenticated
  using (public.is_chat_member(id));

create policy member_select_messages on public.messages
  for select to authenticated
  using (public.is_chat_member(chat_id));

create policy member_select_chat_last_message on public.chat_last_message
  for select to authenticated
  using (public.is_chat_member(chat_id));

create policy member_select_own_read_state on public.chat_read_state
  for select to authenticated
  using (user_id = (select public.current_user_id()));

revoke execute on function public.recount_chat_member(int4, int4)
  from public, anon, authenticated;
