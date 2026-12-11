-- Presence: who is online, when someone was last seen, and who is typing
-- (or recording, uploading, choosing) in a chat.
--
-- Nothing of it is in the update log: a status or an action is news only
-- while it is fresh, and a device that was away asks again. Both go out as
-- Realtime broadcasts on the private topic user:<users.id> of each user who
-- should see them; the policy at the end lets a user read only their own.
--
-- A status goes to the co-members of the user's direct chats and of groups
-- of at most 200 members; an action to the other members of a chat of at
-- most 200 members. Channels carry neither.
--
-- Times on the wire are Unix milliseconds.

-- --- Tables ----------------------------------------------------------------

create table if not exists public.user_status (
  user_id int4 primary key references public.users (id) on delete cascade,
  -- Online until then; a client renews it while it is in the foreground.
  online_until timestamptz,
  -- When the user last went offline by hand (update_status(true)).
  last_seen_at timestamptz,
  -- Who sees the exact time: everybody, or nobody (others get a bucket).
  last_seen_privacy text not null default 'everybody'
    check (last_seen_privacy in ('everybody', 'nobody')),
  updated_at timestamptz not null default now()
);

alter table public.user_status enable row level security;
revoke all on table public.user_status from anon, authenticated;

comment on table public.user_status is
  'Each user''s online window, last seen time and last seen privacy; read and written only by the presence functions.';
comment on column public.user_status.online_until is
  'Online until this time (now() + 70 s per update_status); null when never online.';
comment on column public.user_status.last_seen_at is
  'Time of the last update_status(true); the newer of it and online_until is the last seen time.';
comment on column public.user_status.last_seen_privacy is
  'everybody: others see the exact status; nobody: others see a bucket (recently, within_week, within_month, long_ago).';

-- The last action each user sent in each chat, for the one per second limit.
create table if not exists public.chat_action_sends (
  user_id int4 not null,
  chat_id int4 not null,
  sent_at timestamptz not null,
  primary key (user_id, chat_id)
);

alter table public.chat_action_sends enable row level security;
revoke all on table public.chat_action_sends from anon, authenticated;

comment on table public.chat_action_sends is
  'Time of each user''s last chat action per chat (cancels not counted); send_chat_action drops one within a second of it.';

-- --- Internal helpers --------------------------------------------------------

-- presence_status — the status of [p_user_id] as [p_viewer] may see it:
-- {user_id, kind: online, until} | {user_id, kind: offline, last_seen} |
-- {user_id, kind: long_ago}; a user who hides it from the viewer gives a
-- bucket by age instead (online now counts as age 0).
create or replace function public.presence_status(p_user_id int4, p_viewer int4)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.user_status;
  seen timestamptz;
  age interval;
begin
  select * into s from public.user_status us where us.user_id = p_user_id;
  seen := greatest(s.last_seen_at, s.online_until);

  if s.user_id is null
    or s.last_seen_privacy = 'everybody'
    or p_viewer = p_user_id then
    if s.online_until > now() then
      return jsonb_build_object(
        'user_id', p_user_id,
        'kind', 'online',
        'until', (extract(epoch from s.online_until) * 1000)::int8
      );
    elsif seen is not null then
      return jsonb_build_object(
        'user_id', p_user_id,
        'kind', 'offline',
        'last_seen', (extract(epoch from seen) * 1000)::int8
      );
    end if;
    return jsonb_build_object('user_id', p_user_id, 'kind', 'long_ago');
  end if;

  age := case
    when s.online_until > now() then interval '0'
    else now() - seen
  end;
  return jsonb_build_object(
    'user_id', p_user_id,
    'kind', case
      when age is null then 'long_ago'
      when age <= interval '3 days' then 'recently'
      when age <= interval '7 days' then 'within_week'
      when age <= interval '30 days' then 'within_month'
      else 'long_ago'
    end
  );
end;
$$;

comment on function public.presence_status(int4, int4) is
  'Status of a user as a viewer may see it: online with until, offline with last_seen, long_ago, or a bucket when the user hides it from the viewer.';

-- presence_audience — who gets [p_user_id]'s status: the other members of
-- the user's direct chats and of the user's groups of at most 200 members.
create or replace function public.presence_audience(p_user_id int4)
returns setof int4
language sql
stable
security definer
set search_path = ''
as $$
  select distinct other.user_id
  from public.chat_members mine
  join public.chats c on c.id = mine.chat_id
  join public.chat_members other
    on other.chat_id = mine.chat_id and other.user_id <> p_user_id
  where mine.user_id = p_user_id
    and (
      c.kind = 0
      or (c.kind = 1 and (
        select count(*) from public.chat_members n where n.chat_id = c.id
      ) <= 200)
    );
$$;

comment on function public.presence_audience(int4) is
  'Users who get a user''s status: co-members of direct chats and of groups up to 200 members; never channels.';

-- broadcast_status — sends [p_user_id]'s status, as each of its audience
-- may see it, to each one's topic.
create or replace function public.broadcast_status(p_user_id int4)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  member int4;
begin
  for member in select a from public.presence_audience(p_user_id) a loop
    perform realtime.send(
      public.presence_status(p_user_id, member),
      'status',
      'user:' || member,
      true
    );
  end loop;
end;
$$;

comment on function public.broadcast_status(int4) is
  'Broadcasts a user''s status (event status) to the topic user:<id> of each of its audience, as that member may see it.';

revoke execute on function public.presence_status(int4, int4) from public, anon, authenticated;
revoke execute on function public.presence_audience(int4) from public, anon, authenticated;
revoke execute on function public.broadcast_status(int4) from public, anon, authenticated;

-- --- RPCs ------------------------------------------------------------------

-- update_status — the caller is online for the next 70 seconds, or offline
-- now ([p_offline]); the new status goes to the audience. Answers
-- {server_time} (Unix ms), so a client can read until against its clock.
create or replace function public.update_status(p_offline boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  if coalesce(p_offline, false) then
    insert into public.user_status as us (user_id, last_seen_at, updated_at)
    values (me, now(), now())
    on conflict (user_id) do update
    set last_seen_at = now(),
        online_until = least(us.online_until, now()),
        updated_at = now();
  else
    insert into public.user_status as us (user_id, online_until, updated_at)
    values (me, now() + interval '70 seconds', now())
    on conflict (user_id) do update
    set online_until = now() + interval '70 seconds',
        updated_at = now();
  end if;

  perform public.broadcast_status(me);
  return jsonb_build_object('server_time', (extract(epoch from now()) * 1000)::int8);
end;
$$;

comment on function public.update_status(boolean) is
  'Caller online for 70 s, or offline now; broadcasts the status to co-members. Answers {server_time} in Unix ms.';

revoke execute on function public.update_status(boolean) from public, anon;
grant execute on function public.update_status(boolean) to authenticated;

-- send_chat_action — tells the other members of [p_chat_id] what the caller
-- is doing there ([p_kind]), or that it stopped (null). A member of a
-- channel cannot write there, so cannot act either. Answers whether it was
-- sent: not in a chat of more than 200 members, nor a second action within
-- a second of the last (a cancel always goes and never counts).
create or replace function public.send_chat_action(
  p_chat_id int4,
  p_kind text default null
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  chat_kind int2;
  sender_name text;
  payload jsonb;
  member int4;
begin
  perform public.require_member(p_chat_id, me);
  select c.kind into chat_kind from public.chats c where c.id = p_chat_id;
  if chat_kind = 2 then
    raise exception 'chat_write_forbidden' using errcode = '42501';
  end if;
  if p_kind is not null and p_kind not in (
    'typing', 'recording_voice', 'recording_round', 'uploading_photo',
    'uploading_video', 'uploading_file', 'uploading_audio', 'uploading_round',
    'choosing_sticker', 'playing_game', 'choosing_location', 'choosing_contact'
  ) then
    raise exception 'unknown chat action kind' using errcode = '22023';
  end if;

  if (select count(*) from public.chat_members cm where cm.chat_id = p_chat_id) > 200 then
    return false;
  end if;

  if p_kind is not null then
    insert into public.chat_action_sends as s (user_id, chat_id, sent_at)
    values (me, p_chat_id, now())
    on conflict (user_id, chat_id) do update
    set sent_at = excluded.sent_at
    where s.sent_at <= excluded.sent_at - interval '1 second';
    if not found then
      return false;
    end if;
  end if;

  select coalesce(u.first_name, u.username, 'User') into sender_name
  from public.users u where u.id = me;
  payload := jsonb_build_object(
    'chat_id', p_chat_id,
    'user_id', me,
    'name', sender_name,
    'kind', p_kind
  );
  for member in
    select cm.user_id from public.chat_members cm
    where cm.chat_id = p_chat_id and cm.user_id <> me
  loop
    perform realtime.send(payload, 'action', 'user:' || member, true);
  end loop;
  return true;
end;
$$;

comment on function public.send_chat_action(int4, text) is
  'Broadcasts {chat_id, user_id, name, kind} (event action) to the other members of a chat up to 200 members; kind null cancels; one per second per chat. Answers whether it was sent.';

revoke execute on function public.send_chat_action(int4, text) from public, anon;
grant execute on function public.send_chat_action(int4, text) to authenticated;

-- get_statuses — the statuses of [p_user_ids] as the caller may see them,
-- in the order asked: the caller and users sharing a chat with the caller;
-- the others are left out.
create or replace function public.get_statuses(p_user_ids int4[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  wanted int4[] := coalesce(p_user_ids, '{}');
begin
  if cardinality(wanted) > 200 or array_position(wanted, null) is not null then
    raise exception 'user_ids must be at most 200 user ids' using errcode = '22023';
  end if;

  return coalesce((
    select jsonb_agg(public.presence_status(w.u, me) order by w.i)
    from (
      select x.u, min(x.i) as i
      from unnest(wanted) with ordinality x(u, i)
      group by x.u
    ) w
    where w.u = me
      or exists (
        select 1
        from public.chat_members a
        join public.chat_members b on b.chat_id = a.chat_id
        where a.user_id = me and b.user_id = w.u
      )
  ), '[]'::jsonb);
end;
$$;

comment on function public.get_statuses(int4[]) is
  'Statuses (as presence_status) of the given users that share a chat with the caller, or are the caller; at most 200 ids.';

revoke execute on function public.get_statuses(int4[]) from public, anon;
grant execute on function public.get_statuses(int4[]) to authenticated;

-- get_chat_online — {members, online} of [p_chat_id]: its member count, and
-- how many are online and show it to the caller.
create or replace function public.get_chat_online(p_chat_id int4)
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
  return jsonb_build_object(
    'members', (
      select count(*) from public.chat_members cm where cm.chat_id = p_chat_id
    ),
    'online', (
      select count(*)
      from public.chat_members cm
      join public.user_status us on us.user_id = cm.user_id
      where cm.chat_id = p_chat_id
        and us.online_until > now()
        and (us.last_seen_privacy = 'everybody' or us.user_id = me)
    )
  );
end;
$$;

comment on function public.get_chat_online(int4) is
  'Member count of a chat and how many members are online and visible to the caller: {members, online}.';

revoke execute on function public.get_chat_online(int4) from public, anon;
grant execute on function public.get_chat_online(int4) to authenticated;

-- set_last_seen_privacy — who sees the caller's exact status: everybody or
-- nobody. The audience gets the status as it may see it now. Answers the
-- stored value.
create or replace function public.set_last_seen_privacy(p_privacy text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  if p_privacy is null or p_privacy not in ('everybody', 'nobody') then
    raise exception 'privacy must be everybody or nobody' using errcode = '22023';
  end if;

  insert into public.user_status as us (user_id, last_seen_privacy, updated_at)
  values (me, p_privacy, now())
  on conflict (user_id) do update
  set last_seen_privacy = excluded.last_seen_privacy,
      updated_at = now();

  perform public.broadcast_status(me);
  return p_privacy;
end;
$$;

comment on function public.set_last_seen_privacy(text) is
  'Sets the caller''s last seen privacy (everybody | nobody) and broadcasts the status as each co-member sees it now; answers the stored value.';

revoke execute on function public.set_last_seen_privacy(text) from public, anon;
grant execute on function public.set_last_seen_privacy(text) to authenticated;

-- get_last_seen_privacy — the caller's setting, everybody when never set.
create or replace function public.get_last_seen_privacy()
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  return coalesce((
    select us.last_seen_privacy from public.user_status us where us.user_id = me
  ), 'everybody');
end;
$$;

comment on function public.get_last_seen_privacy() is
  'The caller''s last seen privacy; everybody when never set.';

revoke execute on function public.get_last_seen_privacy() from public, anon;
grant execute on function public.get_last_seen_privacy() to authenticated;

-- --- Realtime authorization ------------------------------------------------

-- A signed-in user receives the broadcasts of their own topic user:<id> and
-- no other. No insert policy: clients never send on these topics.
drop policy if exists "presence: own user topic" on realtime.messages;
create policy "presence: own user topic"
  on realtime.messages
  for select
  to authenticated
  using (
    realtime.messages.extension = 'broadcast'
    and (select realtime.topic()) = 'user:' || (select public.current_user_id())::text
  );
