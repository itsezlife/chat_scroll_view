-- delete_message deletes a message by flagging it DELETED (a soft delete):
-- the row stays, so its id is never reused, the read state that names it
-- stays valid, and the catch-up reports it through changed_at (any UPDATE
-- moves it). The chat list's preview of a chat whose newest message was
-- just deleted then moves to the newest message left, as it does after a
-- row is removed (sync_chat_last_message_on_delete).

create or replace function public.sync_chat_last_message_on_soft_delete()
returns trigger
language plpgsql
as $$
declare
  tail record;
  preview text;
begin
  if (new.flags & 2) = 0 or (old.flags & 2) <> 0 then
    return new;
  end if;
  if not exists (
    select 1
    from public.chat_last_message clm
    where clm.chat_id = new.chat_id
      and clm.message_id = new.id
  ) then
    return new;
  end if;

  select
    m.id,
    m.sender_id,
    m.created_at,
    m.kind,
    m.flags,
    m.content
  into tail
  from public.messages m
  where m.chat_id = new.chat_id
    and (m.flags & 2) = 0
  order by m.id desc
  limit 1;

  if not found then
    delete from public.chat_last_message
    where chat_id = new.chat_id;
    return new;
  end if;

  preview := public.truncate_utf8_preview(tail.content);

  update public.chat_last_message
  set
    message_id = tail.id,
    sender_id = tail.sender_id,
    created_at = tail.created_at,
    kind = tail.kind,
    flags = tail.flags,
    content_preview = preview
  where chat_id = new.chat_id;

  update public.chats
  set updated_at = tail.created_at
  where id = new.chat_id;

  return new;
end;
$$;

comment on function public.sync_chat_last_message_on_soft_delete() is
  'AFTER UPDATE OF flags on messages: when the denormalized tail becomes DELETED, point chat_last_message at the newest message not deleted (or delete the preview row).';

drop trigger if exists messages_sync_chat_last_message_on_soft_delete
  on public.messages;

create trigger messages_sync_chat_last_message_on_soft_delete
  after update of flags on public.messages
  for each row
  execute function public.sync_chat_last_message_on_soft_delete();
