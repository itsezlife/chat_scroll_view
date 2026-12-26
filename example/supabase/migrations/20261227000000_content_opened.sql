-- What was opened: a voice heard, a round video seen.
--
-- Two people are told, by a content_opened row in their log: who opened the
-- message, on every device of theirs, and who sent it, once anybody opened
-- it. Another member of a group keeps the message as it was for them.
--
-- Not applied to any hosted project by the change that added it; run
-- `supabase db push`, then deploy load_messages and changes_since.

create table if not exists public.message_opens (
  chat_id int4 not null,
  message_id int4 not null,
  user_id int4 not null references public.users (id) on delete cascade,
  opened_at timestamptz not null default now(),
  primary key (chat_id, message_id, user_id),
  foreign key (chat_id, message_id)
    references public.messages (chat_id, id) on delete cascade
);

comment on table public.message_opens is
  'Who opened the content of a message that says so (a voice, a round video); never its sender. Written by open_content alone.';

create index if not exists message_opens_user_idx
  on public.message_opens (user_id);

-- Read and written through the functions below only.
alter table public.message_opens enable row level security;
revoke all on public.message_opens from anon, authenticated;

-- --- The update log -----------------------------------------------------------

-- content_opened { ids }  the chat's messages newly opened for that user
alter table public.user_updates drop constraint if exists user_updates_kind_check;
alter table public.user_updates add constraint user_updates_kind_check
  check (kind in (
    'new_message', 'edit_message', 'delete_messages',
    'read_inbox', 'read_outbox',
    'chat_summary', 'chat_removed', 'pinned_order', 'draft',
    'notify_settings', 'filters', 'message_reactions', 'content_opened'
  ));

-- Whether a message is opened for a user: they opened it, or for its sender
-- anybody did.
create or replace function public.message_opened_for(
  p_chat_id int4, p_message_id int4, p_user_id int4
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.message_opens o
    join public.messages m on m.chat_id = o.chat_id and m.id = o.message_id
    where o.chat_id = p_chat_id and o.message_id = p_message_id
      and (o.user_id = p_user_id or m.sender_id = p_user_id)
  );
$$;

-- What differs per member of a message, beside it in an edit_message:
-- {"<user id>": {"reactions": picture or null, "content_opened": bool}}.
create or replace function public.message_member_parts(
  p_chat_id int4, p_message_id int4, p_user_ids int4[]
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_object_agg(u::text, jsonb_build_object(
    'reactions', public.message_reactions_json(p_chat_id, p_message_id, u),
    'content_opened', public.message_opened_for(p_chat_id, p_message_id, u)
  ))
  from unnest(p_user_ids) u;
$$;

-- As before, an edit with what each member has of the message beside it.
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
        public.message_member_parts(new.chat_id, new.id, members)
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

-- A removed row takes its opens with it (the foreign key); a flagged one
-- loses them here.
create or replace function public.messages_drop_opens()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.message_opens o
  where o.chat_id = new.chat_id and o.message_id = new.id;
  return null;
end;
$$;

drop trigger if exists messages_drop_opens_on_soft_delete on public.messages;
create trigger messages_drop_opens_on_soft_delete
  after update of flags on public.messages
  for each row
  when ((old.flags & 2) = 0 and (new.flags & 2) <> 0)
  execute function public.messages_drop_opens();

-- --- Functions the app calls --------------------------------------------------

-- open_content — the caller opened these messages. Their own, a deleted, an
-- unknown one and one they opened before are left out, so asking again after
-- a lost answer is safe. Answers { ids }, those newly opened, ascending;
-- none logs nothing. It is no edit: updated_at stays, and changed_at moves
-- for a device that catches up by the chat.
create or replace function public.open_content(p_chat_id int4, p_message_ids int4[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  told int4[];
  known int4[];
  opened int4[];
  one record;
begin
  perform public.require_member(p_chat_id, me);
  if coalesce(cardinality(p_message_ids), 0) not between 1 and 1000
    or array_position(p_message_ids, null) is not null then
    raise exception 'message_ids must be 1 to 1000 message ids' using errcode = '22023';
  end if;

  -- The caller and the senders still in the chat, all locked before anything
  -- is read that decides what they are told.
  select array_agg(cm.user_id order by cm.user_id) into told
  from public.chat_members cm
  where cm.chat_id = p_chat_id and (cm.user_id = me or exists (
    select 1 from public.messages m
    where m.chat_id = p_chat_id and m.id = any (p_message_ids)
      and m.sender_id = cm.user_id
  ));
  perform public.lock_user_sync(told);

  -- Those somebody opened: their senders know.
  known := array(
    select distinct o.message_id from public.message_opens o
    where o.chat_id = p_chat_id and o.message_id = any (p_message_ids)
  );
  with fresh as (
    insert into public.message_opens (chat_id, message_id, user_id)
    select m.chat_id, m.id, me from public.messages m
    where m.chat_id = p_chat_id and m.id = any (p_message_ids)
      and m.sender_id <> me and (m.flags & 2) = 0
    order by m.id
    on conflict do nothing
    returning message_id
  )
  select array_agg(message_id order by message_id) into opened from fresh;
  if opened is null then
    return jsonb_build_object('ids', '[]'::jsonb);
  end if;

  -- Nothing shown of a message to everyone changes, so no edit_message is
  -- logged; its trigger moves changed_at.
  update public.messages m set changed_at = clock_timestamp()
  where m.chat_id = p_chat_id and m.id = any (opened);

  perform public.append_user_update(
    array[me], 'content_opened', p_chat_id, null,
    jsonb_build_object('ids', to_jsonb(opened))
  );
  for one in
    select m.sender_id, jsonb_agg(m.id order by m.id) as ids
    from public.messages m
    where m.chat_id = p_chat_id and m.id = any (opened)
      and m.id <> all (known) and m.sender_id = any (told)
    group by m.sender_id
    order by m.sender_id
  loop
    perform public.append_user_update(
      array[one.sender_id], 'content_opened', p_chat_id, null,
      jsonb_build_object('ids', one.ids)
    );
  end loop;
  return jsonb_build_object('ids', to_jsonb(opened));
end;
$$;

-- get_opened_content — which of these messages are opened for the caller,
-- ascending: those they opened, and of their own those anybody did.
create or replace function public.get_opened_content(p_chat_id int4, p_message_ids int4[])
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
    select jsonb_agg(distinct o.message_id order by o.message_id)
    from public.message_opens o
    join public.messages m on m.chat_id = o.chat_id and m.id = o.message_id
    where o.chat_id = p_chat_id and o.message_id = any (p_message_ids)
      and (o.user_id = me or m.sender_id = me)
  ), '[]'::jsonb);
end;
$$;

-- --- Access -------------------------------------------------------------------

revoke execute on function public.message_opened_for(int4, int4, int4) from public, anon, authenticated;
revoke execute on function public.message_member_parts(int4, int4, int4[]) from public, anon, authenticated;
revoke execute on function public.messages_drop_opens() from public, anon, authenticated;

revoke execute on function public.open_content(int4, int4[]) from public, anon;
revoke execute on function public.get_opened_content(int4, int4[]) from public, anon;

grant execute on function public.open_content(int4, int4[]) to authenticated;
grant execute on function public.get_opened_content(int4, int4[]) to authenticated;
