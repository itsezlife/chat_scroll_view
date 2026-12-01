-- Catch-up after a reconnect: what changed in a chat since a cursor.
--
-- A client keeps a copy of the chats it has read. When it comes back
-- online it asks changes_since for every change of each chat after its
-- cursor: messages sent or edited (any UPDATE, edit_message's among them)
-- and messages deleted. A delete must be told apart from a message the
-- client never fetched, so a removed row leaves a tombstone, and a row
-- flagged DELETED (a soft delete) is reported as a delete.
--
-- The cursor is (changed_at, id) of the last change the client has, sent as
-- "<microseconds since the epoch>:<id>". Tombstones are kept for a
-- retention window (purge_message_tombstones, which records how far it
-- purged); a cursor from before the purge horizon may have missed a delete
-- and is answered "too far", and the client then revalidates what it shows.

-- changed_at — when the row last changed, by the server's clock: set on
-- every INSERT and UPDATE by messages_touch_changed_at. Not the edit time
-- the app shows (updated_at, which a client may set); JSON field not
-- exposed. Existing rows start at their updated_at.
alter table public.messages
  add column if not exists changed_at timestamptz;

update public.messages
set changed_at = updated_at
where changed_at is null;

alter table public.messages
  alter column changed_at set default clock_timestamp(),
  alter column changed_at set not null;

create index if not exists messages_chat_changed_idx
  on public.messages (chat_id, changed_at, id);

create or replace function public.messages_touch_changed_at()
returns trigger
language plpgsql
as $$
begin
  new.changed_at := clock_timestamp();
  return new;
end;
$$;

comment on function public.messages_touch_changed_at() is
  'BEFORE INSERT OR UPDATE on messages: changed_at is the server''s time of the change, the catch-up''s order.';

drop trigger if exists messages_touch_changed_at on public.messages;

create trigger messages_touch_changed_at
  before insert or update on public.messages
  for each row
  execute function public.messages_touch_changed_at();

-- message_tombstones — one row per message removed, so a catch-up reports
-- the delete. An id removed again (ids are reused after the newest message
-- is removed) moves its deleted_at.
create table if not exists public.message_tombstones (
  chat_id int4 not null references public.chats (id) on delete cascade,
  id int4 not null,
  deleted_at timestamptz not null default clock_timestamp(),
  primary key (chat_id, id)
);

create index if not exists message_tombstones_chat_deleted_idx
  on public.message_tombstones (chat_id, deleted_at, id);

comment on table public.message_tombstones is
  'Messages removed, kept for the catch-up retention window; never served as messages.';

alter table public.message_tombstones enable row level security;

create or replace function public.messages_leave_tombstone()
returns trigger
language plpgsql
as $$
begin
  insert into public.message_tombstones (chat_id, id, deleted_at)
  values (old.chat_id, old.id, clock_timestamp())
  on conflict (chat_id, id) do update set deleted_at = excluded.deleted_at;
  return old;
end;
$$;

drop trigger if exists messages_leave_tombstone on public.messages;

create trigger messages_leave_tombstone
  after delete on public.messages
  for each row
  execute function public.messages_leave_tombstone();

-- message_changes_horizon — the one row of how far tombstones were purged:
-- a cursor before purged_before may have missed a delete.
create table if not exists public.message_changes_horizon (
  only_row boolean primary key default true check (only_row),
  purged_before timestamptz not null
);

alter table public.message_changes_horizon enable row level security;

-- The changes of a chat after (since_us, since_id), oldest first, at most
-- p_limit: a message row (deleted when flagged DELETED) or a tombstone,
-- each with the cursor that follows it.
create or replace function public.message_changes_since(
  p_chat_id int4,
  p_since_us int8,
  p_since_id int4,
  p_limit int4
)
returns table (id int4, deleted boolean, message jsonb, cursor text)
language sql
stable
as $$
  with since as (
    select timestamptz 'epoch' + p_since_us * interval '1 microsecond' as at
  )
  select c.id, c.deleted, c.message,
    (extract(epoch from c.at) * 1000000)::int8::text || ':' || c.id
  from (
    select m.id, (m.flags & 2) <> 0 as deleted, to_jsonb(m) as message,
      m.changed_at as at
    from public.messages m, since
    where m.chat_id = p_chat_id
      and (m.changed_at, m.id) > (since.at, p_since_id)
    union all
    select t.id, true, null, t.deleted_at
    from public.message_tombstones t, since
    where t.chat_id = p_chat_id
      and (t.deleted_at, t.id) > (since.at, p_since_id)
  ) c
  order by c.at, c.id
  limit p_limit;
$$;

-- The cursor of a chat's last change, or of the purge horizon when that is
-- later ("0:0" for a chat without changes before any purge): what a client
-- that cannot catch up starts from. Never before the horizon, so the next
-- catch-up from it is not too far again.
create or replace function public.message_changes_head(p_chat_id int4)
returns text
language sql
stable
as $$
  select (extract(epoch from c.at) * 1000000)::int8::text || ':' || c.id
  from (
    select m.changed_at as at, m.id
    from public.messages m
    where m.chat_id = p_chat_id
    union all
    select t.deleted_at, t.id
    from public.message_tombstones t
    where t.chat_id = p_chat_id
    union all
    select coalesce(
      (select h.purged_before from public.message_changes_horizon h),
      timestamptz 'epoch'
    ), 0
  ) c
  order by c.at desc, c.id desc
  limit 1;
$$;

-- The purge horizon in microseconds since the epoch (0 before any purge).
create or replace function public.message_changes_horizon_us()
returns int8
language sql
stable
as $$
  select coalesce(
    (
      select (extract(epoch from h.purged_before) * 1000000)::int8
      from public.message_changes_horizon h
    ),
    0
  );
$$;

-- Drops tombstones older than p_keep (the retention window, 30 days by
-- the README's schedule) and moves the horizon there. Not scheduled here:
-- run it from pg_cron or a maintenance job.
create or replace function public.purge_message_tombstones(p_keep interval)
returns int4
language plpgsql
as $$
declare
  cutoff timestamptz := now() - p_keep;
  removed int4;
begin
  delete from public.message_tombstones where deleted_at < cutoff;
  get diagnostics removed = row_count;
  insert into public.message_changes_horizon (only_row, purged_before)
  values (true, cutoff)
  on conflict (only_row) do update
    set purged_before = greatest(
      public.message_changes_horizon.purged_before,
      excluded.purged_before
    );
  return removed;
end;
$$;
