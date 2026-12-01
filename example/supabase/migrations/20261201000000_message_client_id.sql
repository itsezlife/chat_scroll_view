-- Idempotent sends: the client's own id of an outgoing message.
--
-- A client sends each message under a client message id it makes once and
-- keeps across retries and restarts (the outbox's idempotency key). A send
-- whose answer was lost (a timeout, a dropped connection) is sent again
-- with the same id; send_message answers it with the message stored the
-- first time instead of storing a second copy.
--
-- client_message_id — opaque client id, 1–64 characters; JSON field
-- client_message_id (string or null). Null for messages written without
-- one (seeds, older clients), which the index leaves out.
alter table public.messages
  add column if not exists client_message_id text
    check (client_message_id is null or char_length(client_message_id) between 1 and 64);

-- One message per (chat, sender, client id): the race of two attempts of
-- one send ends on this index, and the loser reads the winner's row.
create unique index if not exists messages_client_message_id_key
  on public.messages (chat_id, sender_id, client_message_id)
  where client_message_id is not null;
