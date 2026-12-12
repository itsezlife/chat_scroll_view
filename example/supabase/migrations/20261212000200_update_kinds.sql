-- The update log's kinds after both the push notifications and the chat
-- filters: each of those migrations rewrote the check with its own new kind
-- only, so the later one dropped the other's. Every kind a row may carry.

alter table public.user_updates drop constraint if exists user_updates_kind_check;
alter table public.user_updates add constraint user_updates_kind_check
  check (kind in (
    'new_message', 'edit_message', 'delete_messages',
    'read_inbox', 'read_outbox',
    'chat_summary', 'chat_removed', 'pinned_order', 'draft',
    'notify_settings', 'filters'
  ));
