-- Push notifications: the devices a user gets pushes on, the account-wide
-- notification settings per chat kind, and the queue the push_dispatch
-- Edge Function drains.
--
-- A device registers its FCM token and a 32-byte AES key it made itself
-- (register_push_device). Every push it gets is a notice encrypted with
-- that key (AES-256-GCM), so the push services never see message text.
--
-- An insert into the update log (user_updates) puts one row per device of
-- the user into push_queue, for three kinds of update:
--   new_message      an incoming message (never the sender's own), unless
--                    the chat is muted, or the chat's kind is switched off
--                    in notify_settings; a message that mentions the user
--                    goes through either way
--   read_inbox       the user read the chat on some device: clear
--   delete_messages  an incoming message above the user's read mark (one
--                    the user may still have on show) went: clear
-- Then it asks pg_net to call push_dispatch (push_kick), with the URL and
-- the shared secret read from Vault. A pg_cron job kicks it every minute
-- while rows are due, so rows a call missed or left for a retry go out.
--
-- A queue row carries ids, never message text: push_claim reads the
-- message when it is sent, and drops a row whose message is gone or read
-- by then. Nothing here fails a write when pg_net, Vault or pg_cron is
-- missing: no kick is made and the rows wait.
--
-- Times on the wire are Unix seconds.

-- --- Update log: the notify_settings kind ----------------------------------

alter table public.user_updates drop constraint if exists user_updates_kind_check;
alter table public.user_updates add constraint user_updates_kind_check check (kind in (
  'new_message', 'edit_message', 'delete_messages',
  'read_inbox', 'read_outbox',
  'chat_summary', 'chat_removed', 'pinned_order', 'draft',
  'notify_settings'
));

-- --- Tables ----------------------------------------------------------------

create table if not exists public.push_devices (
  id bigserial primary key,
  user_id int4 not null references public.users (id) on delete cascade,
  -- The install's own id (random, made once per install by the client).
  device_id text not null unique
    check (char_length(device_id) between 1 and 128),
  platform text not null check (platform in ('android', 'ios')),
  -- The FCM registration token.
  token text not null unique check (char_length(token) between 1 and 4096),
  -- The id the device gave its key (8 bytes), sent back in every push so
  -- the device knows which key opens it.
  key_id bytea not null check (octet_length(key_id) = 8),
  -- The device's AES-256 key (32 bytes).
  key bytea not null check (octet_length(key) = 32),
  -- BCP 47 tag of the device's language, for the fallback alert text.
  locale text check (locale is null or char_length(locale) <= 35),
  app_version text check (app_version is null or char_length(app_version) <= 64),
  created_at timestamptz not null default now(),
  last_registered_at timestamptz not null default now()
);

create index if not exists push_devices_user_idx on public.push_devices (user_id);

alter table public.push_devices enable row level security;
revoke all on table public.push_devices from anon, authenticated;
revoke all on sequence public.push_devices_id_seq from anon, authenticated;

comment on table public.push_devices is
  'Devices that get pushes: FCM token and the AES key each registered; read and written only by the push functions.';
comment on column public.push_devices.key is
  'The device''s AES-256-GCM key (32 bytes) every notice to it is encrypted with.';
comment on column public.push_devices.last_registered_at is
  'Time of the last register_push_device; a device silent for 90 days is dropped.';

create table if not exists public.notify_settings (
  user_id int4 not null references public.users (id) on delete cascade,
  -- The chat kind: direct (0), group (1), channel (2).
  kind text not null check (kind in ('direct', 'group', 'channel')),
  -- Notifications off until then (far future: off for good); null: on.
  muted_until timestamptz,
  -- Whether a notice shows the message text.
  preview boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind)
);

alter table public.notify_settings enable row level security;
revoke all on table public.notify_settings from anon, authenticated;

comment on table public.notify_settings is
  'Account-wide notification settings per chat kind (no row: on, with preview); read and written through get / set / reset_notify_settings.';

create table if not exists public.push_queue (
  id bigserial primary key,
  device_id int8 not null references public.push_devices (id) on delete cascade,
  user_id int4 not null,
  -- The pts of the update this push is for.
  pts int8 not null,
  kind text not null check (kind in ('message', 'read', 'delete')),
  chat_id int4 not null,
  -- message: the message.
  message_id int4,
  -- read: the read mark.
  max_id int4,
  -- delete: the ids gone.
  ids int4[],
  -- message: it mentions the user.
  mention boolean not null default false,
  -- Claims so far (push_claim counts one each).
  attempts int4 not null default 0,
  -- Not claimed before then: a claim's lease, or a retry's backoff.
  not_before timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists push_queue_due_idx on public.push_queue (not_before, id);
create index if not exists push_queue_device_idx on public.push_queue (device_id);

alter table public.push_queue enable row level security;
revoke all on table public.push_queue from anon, authenticated;
revoke all on sequence public.push_queue_id_seq from anon, authenticated;

comment on table public.push_queue is
  'Pushes waiting to go, one row per device and update; filled by the user_updates trigger, drained by push_dispatch through push_claim.';

-- --- Settings --------------------------------------------------------------

-- The settings of [p_user_id]: {direct, group, channel}, each
-- {muted_until (Unix seconds or null), preview}.
create or replace function public.notify_settings_json(p_user_id int4)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_object_agg(k.kind, jsonb_build_object(
    'muted_until', public.unix_seconds(ns.muted_until),
    'preview', coalesce(ns.preview, true)
  ))
  from unnest(array['direct', 'group', 'channel']) k(kind)
  left join public.notify_settings ns
    on ns.user_id = p_user_id and ns.kind = k.kind;
$$;

-- The settings kind of a chat kind (0 direct, 1 group, 2 channel).
create or replace function public.notify_kind(p_chat_kind int2)
returns text
language sql
immutable
as $$
  select case p_chat_kind when 0 then 'direct' when 1 then 'group' else 'channel' end;
$$;

-- Whether a new message in [p_chat_id] alerts [p_user_id]: neither the
-- chat nor its kind is muted, or the message mentions the user.
create or replace function public.push_alerts(p_user_id int4, p_chat_id int4, p_mention boolean)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(p_mention, false) or not exists (
    select 1
    from public.chat_members cm
    join public.chats c on c.id = cm.chat_id
    left join public.notify_settings ns
      on ns.user_id = cm.user_id and ns.kind = public.notify_kind(c.kind)
    where cm.chat_id = p_chat_id
      and cm.user_id = p_user_id
      and (cm.muted_until > now() or ns.muted_until > now())
  );
$$;

comment on function public.push_alerts(int4, int4, boolean) is
  'Whether a new message alerts a member: the chat and its kind are not muted, or it mentions the member.';

revoke execute on function public.notify_settings_json(int4) from public, anon, authenticated;
revoke execute on function public.push_alerts(int4, int4, boolean) from public, anon, authenticated;

-- get_notify_settings — the caller's settings: {direct, group, channel},
-- each {muted_until, preview}; a kind never set is {null, true}.
create or replace function public.get_notify_settings()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  return public.notify_settings_json(me);
end;
$$;

comment on function public.get_notify_settings() is
  'The caller''s notification settings: {direct, group, channel}, each {muted_until (Unix seconds or null), preview}.';

revoke execute on function public.get_notify_settings() from public, anon;
grant execute on function public.get_notify_settings() to authenticated;

-- set_notify_settings — sets the caller's settings of chat kind [p_kind]
-- (direct, group, channel): off until [p_muted_until] (Unix seconds; null:
-- on) and [p_preview]. A change appends one notify_settings update, so the
-- caller's other devices follow. Answers all the caller's settings.
create or replace function public.set_notify_settings(
  p_kind text,
  p_muted_until int8 default null,
  p_preview boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  before jsonb;
  after jsonb;
begin
  if p_kind is null or p_kind not in ('direct', 'group', 'channel') then
    raise exception 'kind must be direct, group or channel' using errcode = '22023';
  end if;
  if p_preview is null then
    raise exception 'p_preview must be true or false' using errcode = '22023';
  end if;
  perform public.lock_user_sync(array[me]);
  before := public.notify_settings_json(me);

  insert into public.notify_settings as ns (user_id, kind, muted_until, preview, updated_at)
  values (me, p_kind, to_timestamp(p_muted_until::float8), p_preview, now())
  on conflict (user_id, kind) do update
  set muted_until = excluded.muted_until,
      preview = excluded.preview,
      updated_at = now();

  after := public.notify_settings_json(me);
  if after is distinct from before then
    perform public.append_user_update(
      array[me], 'notify_settings', null, null,
      jsonb_build_object('settings', after)
    );
  end if;
  return after;
end;
$$;

comment on function public.set_notify_settings(text, int8, boolean) is
  'Sets one chat kind''s notification settings (muted_until Unix seconds or null, preview); a change appends a notify_settings update. Answers all settings.';

revoke execute on function public.set_notify_settings(text, int8, boolean) from public, anon;
grant execute on function public.set_notify_settings(text, int8, boolean) to authenticated;

-- reset_notify_settings — every kind back to on with preview; a change
-- appends one notify_settings update. Answers all the caller's settings.
create or replace function public.reset_notify_settings()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  before jsonb;
  after jsonb;
begin
  perform public.lock_user_sync(array[me]);
  before := public.notify_settings_json(me);
  delete from public.notify_settings ns where ns.user_id = me;
  after := public.notify_settings_json(me);
  if after is distinct from before then
    perform public.append_user_update(
      array[me], 'notify_settings', null, null,
      jsonb_build_object('settings', after)
    );
  end if;
  return after;
end;
$$;

comment on function public.reset_notify_settings() is
  'Every chat kind''s notification settings back to on with preview; a change appends a notify_settings update. Answers all settings.';

revoke execute on function public.reset_notify_settings() from public, anon;
grant execute on function public.reset_notify_settings() to authenticated;

-- --- Devices ---------------------------------------------------------------

-- register_push_device — the caller gets pushes on this device: its
-- install id [p_device_id], [p_platform] (android, ios), FCM [p_token],
-- the key id (8 bytes) and AES-256 key (32 bytes) as base64, and the
-- device's language. Called again on every start, token refresh and sign
-- in: the device's row is updated, and moves to the caller when another
-- user had it (its waiting pushes go). A token another device held moves
-- to this one.
create or replace function public.register_push_device(
  p_device_id text,
  p_platform text,
  p_token text,
  p_key_id text,
  p_key text,
  p_locale text default null,
  p_app_version text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  key_id bytea;
  key bytea;
begin
  if p_device_id is null or char_length(p_device_id) not between 1 and 128 then
    raise exception 'device_id must be 1 to 128 characters' using errcode = '22023';
  end if;
  if p_platform is null or p_platform not in ('android', 'ios') then
    raise exception 'platform must be android or ios' using errcode = '22023';
  end if;
  if p_token is null or char_length(p_token) not between 1 and 4096 then
    raise exception 'token must be 1 to 4096 characters' using errcode = '22023';
  end if;
  begin
    key_id := decode(p_key_id, 'base64');
    key := decode(p_key, 'base64');
  exception when others then
    raise exception 'key_id and key must be base64' using errcode = '22023';
  end;
  if octet_length(key_id) is distinct from 8 or octet_length(key) is distinct from 32 then
    raise exception 'key_id must be 8 bytes and key 32 bytes' using errcode = '22023';
  end if;

  delete from public.push_devices d
  where (d.device_id = p_device_id and d.user_id <> me)
    or (d.token = p_token and d.device_id <> p_device_id);

  insert into public.push_devices as d (
    user_id, device_id, platform, token, key_id, key, locale, app_version
  )
  values (me, p_device_id, p_platform, p_token, key_id, key, p_locale, p_app_version)
  on conflict (device_id) do update
  set platform = excluded.platform,
      token = excluded.token,
      key_id = excluded.key_id,
      key = excluded.key,
      locale = excluded.locale,
      app_version = excluded.app_version,
      last_registered_at = now();
end;
$$;

comment on function public.register_push_device(text, text, text, text, text, text, text) is
  'Registers (or renews) the caller''s device for pushes: install id, platform, FCM token, base64 key id (8 bytes) and AES-256 key (32 bytes), locale, app version.';

revoke execute on function public.register_push_device(text, text, text, text, text, text, text) from public, anon;
grant execute on function public.register_push_device(text, text, text, text, text, text, text) to authenticated;

-- unregister_push_device — no more pushes to the caller's device with FCM
-- [p_token] (sign out); its waiting pushes go. Answers whether one was
-- removed.
create or replace function public.unregister_push_device(p_token text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
begin
  delete from public.push_devices d where d.user_id = me and d.token = p_token;
  return found;
end;
$$;

comment on function public.unregister_push_device(text) is
  'Removes the caller''s device with this FCM token and its waiting pushes; answers whether one was removed.';

revoke execute on function public.unregister_push_device(text) from public, anon;
grant execute on function public.unregister_push_device(text) to authenticated;

-- --- The kick --------------------------------------------------------------

-- push_kick — asks pg_net to POST to push_dispatch (Vault: push_dispatch_url)
-- with the shared secret (Vault: push_dispatch_secret) as the bearer token.
-- pg_net sends it after commit, and never when the transaction rolls back.
-- Answers the request id, or null when pg_net or either secret is missing
-- (nothing fails: the rows wait for the next kick).
create or replace function public.push_kick()
returns int8
language plpgsql
security definer
set search_path = ''
as $$
declare
  url text;
  secret text;
begin
  begin
    select s.decrypted_secret into url
    from vault.decrypted_secrets s where s.name = 'push_dispatch_url';
    select s.decrypted_secret into secret
    from vault.decrypted_secrets s where s.name = 'push_dispatch_secret';
    if url is null or secret is null then
      return null;
    end if;
    return net.http_post(
      url := url,
      body := '{}'::jsonb,
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || secret
      ),
      timeout_milliseconds := 10000
    );
  exception when others then
    raise warning 'push_kick: % (%)', sqlerrm, sqlstate;
    return null;
  end;
end;
$$;

comment on function public.push_kick() is
  'POSTs to push_dispatch through pg_net (URL and secret from Vault); answers the request id, or null when pg_net or a secret is missing.';

-- push_kick_due — the pg_cron job: drops devices silent for 90 days, then
-- kicks push_dispatch when a row is due. Answers the request id or null.
create or replace function public.push_kick_due()
returns int8
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.push_devices d
  where d.last_registered_at < now() - interval '90 days';
  if exists (select 1 from public.push_queue q where q.not_before <= now()) then
    return public.push_kick();
  end if;
  return null;
end;
$$;

comment on function public.push_kick_due() is
  'Every minute (pg_cron): drops devices not registered for 90 days and kicks push_dispatch when a queued push is due.';

revoke execute on function public.push_kick() from public, anon, authenticated;
revoke execute on function public.push_kick_due() from public, anon, authenticated;

-- --- The queue's filler ----------------------------------------------------

-- One statement of user_updates inserts (one append_user_update: one row
-- per user) becomes one statement of push_queue rows, one per device of
-- each user, and one kick.
create or replace function public.user_updates_enqueue_pushes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  queued int8;
begin
  insert into public.push_queue (
    device_id, user_id, pts, kind, chat_id, message_id, max_id, ids, mention
  )
  select
    d.id,
    u.user_id,
    u.pts,
    case u.kind
      when 'new_message' then 'message'
      when 'read_inbox' then 'read'
      else 'delete'
    end,
    u.chat_id,
    case when u.kind = 'new_message' then u.message_id end,
    case when u.kind = 'read_inbox' then (u.payload ->> 'max_id')::int4 end,
    case when u.kind = 'delete_messages' then array(
      select i::int4 from jsonb_array_elements_text(u.payload -> 'ids') i
    ) end,
    coalesce((u.payload ->> 'mentions_me')::boolean, false)
  from inserted u
  join public.push_devices d on d.user_id = u.user_id
  where u.chat_id is not null
    and (
      (u.kind = 'new_message'
        and not coalesce((u.payload ->> 'outgoing')::boolean, false)
        and public.push_alerts(
          u.user_id, u.chat_id, coalesce((u.payload ->> 'mentions_me')::boolean, false)
        ))
      or u.kind = 'read_inbox'
      or (u.kind = 'delete_messages' and exists (
        select 1 from jsonb_array_elements_text(u.payload -> 'ids') i
        where i::int4 > coalesce((u.payload -> 'counters' ->> 'read_inbox_max_id')::int4, 0)
          and not exists (
            select 1 from public.messages m
            where m.chat_id = u.chat_id and m.id = i::int4 and m.sender_id = u.user_id
          )
      ))
    );
  get diagnostics queued = row_count;
  if queued > 0 then
    perform public.push_kick();
  end if;
  return null;
end;
$$;

revoke execute on function public.user_updates_enqueue_pushes() from public, anon, authenticated;

drop trigger if exists user_updates_enqueue_pushes on public.user_updates;

create trigger user_updates_enqueue_pushes
  after insert on public.user_updates
  referencing new table as inserted
  for each statement
  execute function public.user_updates_enqueue_pushes();

-- --- What push_dispatch calls (service role only) --------------------------

-- A notice as a device decrypts it, for a queue row; null when there is
-- nothing to send (the message is gone, or read already, or the user left).
--   msg  {k, pts, chat, chat_kind, chat_title, chat_avatar?, msg, sender,
--         sender_id, avatar?, text?, media?, mention, silent, date}
--   read {k, pts, chat, max_id}
--   del  {k, pts, chat, ids}
-- text and media only when the chat kind's preview is on.
create or replace function public.push_notice(q public.push_queue)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m public.messages;
  c public.chats;
  sender public.users;
  member public.chat_members;
  sender_name text;
  preview boolean;
begin
  if q.kind = 'read' then
    return jsonb_build_object('k', 'read', 'pts', q.pts, 'chat', q.chat_id, 'max_id', q.max_id);
  end if;
  if q.kind = 'delete' then
    return jsonb_build_object('k', 'del', 'pts', q.pts, 'chat', q.chat_id, 'ids', to_jsonb(q.ids));
  end if;

  select * into m from public.messages x
  where x.chat_id = q.chat_id and x.id = q.message_id;
  select * into member from public.chat_members cm
  where cm.chat_id = q.chat_id and cm.user_id = q.user_id;
  if m.id is null or (m.flags & 2) <> 0
    or member.user_id is null or m.id <= member.read_inbox_max_id then
    return null;
  end if;
  select * into c from public.chats x where x.id = q.chat_id;
  select * into sender from public.users u where u.id = m.sender_id;
  sender_name := left(coalesce(
    nullif(trim(concat_ws(' ', sender.first_name, sender.last_name)), ''),
    sender.username,
    'User'
  ), 64);
  select coalesce((
    select ns.preview from public.notify_settings ns
    where ns.user_id = q.user_id and ns.kind = public.notify_kind(c.kind)
  ), true) into preview;

  return jsonb_strip_nulls(jsonb_build_object(
    'k', 'msg',
    'pts', q.pts,
    'chat', q.chat_id,
    'chat_kind', c.kind,
    'chat_title', left(coalesce(c.title, sender_name), 64),
    'chat_avatar', c.avatar_url,
    'msg', m.id,
    'sender', sender_name,
    'sender_id', m.sender_id,
    'avatar', sender.avatar_url,
    'text', case when preview then left(m.content, 256) end,
    'media', case when preview then case m.kind
      when 1 then 'photo' when 2 then 'file' end end,
    'mention', q.mention,
    'silent', (m.flags & 16) <> 0,
    'date', public.unix_seconds(m.created_at)
  ));
end;
$$;

-- push_claim — takes up to [p_limit] due rows for one send (oldest first,
-- skipping rows another call holds), each held for 60 seconds: answered
-- as [{id, device: {id, platform, token, key_id, key, locale}, notice}],
-- key_id and key in base64. Rows with nothing to send are removed; rows
-- older than a day, or claimed 8 times, are given up first.
create or replace function public.push_claim(p_limit int4 default 500)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.push_queue;
  d public.push_devices;
  notice jsonb;
  items jsonb := '[]'::jsonb;
  empty int8[] := '{}';
begin
  delete from public.push_queue x
  where x.created_at < now() - interval '1 day' or x.attempts >= 8;

  for q in
    with due as (
      select x.id from public.push_queue x
      where x.not_before <= now()
      order by x.id
      limit greatest(1, least(coalesce(p_limit, 500), 1000))
      for update skip locked
    )
    update public.push_queue x
    set attempts = x.attempts + 1,
        not_before = now() + interval '60 seconds'
    from due
    where x.id = due.id
    returning x.*
  loop
    notice := public.push_notice(q);
    if notice is null then
      empty := empty || q.id;
      continue;
    end if;
    select * into d from public.push_devices x where x.id = q.device_id;
    items := items || jsonb_build_object(
      'id', q.id,
      'device', jsonb_build_object(
        'id', d.id,
        'platform', d.platform,
        'token', d.token,
        'key_id', replace(encode(d.key_id, 'base64'), E'\n', ''),
        'key', replace(encode(d.key, 'base64'), E'\n', ''),
        'locale', d.locale
      ),
      'notice', notice
    );
  end loop;

  delete from public.push_queue x where x.id = any (empty);
  return (
    select coalesce(jsonb_agg(i order by (i ->> 'id')::int8), '[]'::jsonb)
    from jsonb_array_elements(items) i
  );
end;
$$;

comment on function public.push_claim(int4) is
  'push_dispatch: claims up to p_limit due pushes for 60 s and answers [{id, device, notice}]; drops rows with nothing to send, older than a day, or claimed 8 times.';

-- push_done — the pushes [p_ids] went (or will never go): removed.
create or replace function public.push_done(p_ids int8[])
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_queue q where q.id = any (p_ids);
$$;

comment on function public.push_done(int8[]) is
  'push_dispatch: removes the pushes that went, or that can never go.';

-- push_retry — the pushes [p_ids] failed for now: due again after 15 s
-- doubled per claim so far (at most an hour), or after [p_after_seconds]
-- when the push service asked for longer.
create or replace function public.push_retry(p_ids int8[], p_after_seconds int4 default null)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.push_queue q
  set not_before = now() + greatest(
    make_interval(secs => coalesce(p_after_seconds, 0)),
    least(interval '1 hour', interval '15 seconds' * power(2, greatest(q.attempts - 1, 0)))
  )
  where q.id = any (p_ids);
$$;

comment on function public.push_retry(int8[], int4) is
  'push_dispatch: a failed push is due again after 15 s × 2^(claims − 1), at most an hour, or after p_after_seconds when longer.';

-- push_drop_devices — the push service no longer knows these devices'
-- tokens: the devices and their waiting pushes are removed.
create or replace function public.push_drop_devices(p_device_ids int8[])
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_devices d where d.id = any (p_device_ids);
$$;

comment on function public.push_drop_devices(int8[]) is
  'push_dispatch: removes devices whose token the push service reports unregistered, with their waiting pushes.';

revoke execute on function public.notify_kind(int2) from public, anon, authenticated;
revoke execute on function public.push_notice(public.push_queue) from public, anon, authenticated;
revoke execute on function public.push_claim(int4) from public, anon, authenticated;
revoke execute on function public.push_done(int8[]) from public, anon, authenticated;
revoke execute on function public.push_retry(int8[], int4) from public, anon, authenticated;
revoke execute on function public.push_drop_devices(int8[]) from public, anon, authenticated;
grant execute on function public.push_claim(int4) to service_role;
grant execute on function public.push_done(int8[]) to service_role;
grant execute on function public.push_retry(int8[], int4) to service_role;
grant execute on function public.push_drop_devices(int8[]) to service_role;

-- --- The drain job ---------------------------------------------------------

-- Every minute, when pg_cron is on (scheduled again by hand otherwise; see
-- the README). cron.schedule replaces a job of the same name.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('push_dispatch_drain', '* * * * *', 'select public.push_kick_due()');
  end if;
end;
$$;
