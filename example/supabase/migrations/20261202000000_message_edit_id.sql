-- Idempotent edits: the client's own id of the last edit applied.
--
-- A client sends each edit of a message under an edit id it makes once and
-- keeps across retries and restarts (the outbox's pending edit). An edit
-- whose answer was lost (a timeout, a dropped connection) is sent again
-- with the same id; edit_message answers it with the message as it stands
-- instead of applying it again (which would move updated_at, or, after a
-- later edit, put the older text back).
--
-- last_edit_id — opaque client id, 1–64 characters; JSON field not exposed.
-- Null for a message never edited through edit_message.
alter table public.messages
  add column if not exists last_edit_id text
    check (last_edit_id is null or char_length(last_edit_id) between 1 and 64);

comment on column public.messages.last_edit_id is
  'The edit_id of the last edit_message applied; a repeat of it is answered without applying.';
