# Supabase demo backend

Copy this `supabase/` folder into any Supabase project.

## Local development

```bash
supabase start
supabase db reset          # migrations + seed (≥10k messages)
supabase functions serve --env-file supabase/.env.local
```

From repo root, `./scripts/dev.sh` runs the above and writes `config/development.supabase.json`.

```bash
flutter run --dart-define-from-file=config/development.supabase.json
```

## Deploy to hosted Supabase

1. `supabase link --project-ref <ref>`
2. `supabase db push`
3. Apply seed SQL on the target database (or run generator + push seeds)
4. `supabase functions deploy load_chats load_chat load_messages send_message edit_message delete_message changes_since get_read_state update_read_state`
5. Seed order: `seed.sql` (disables last-message trigger) → `demo_messages.sql` → `chat_last_message_backfill.sql` (backfill + re-enable trigger)
6. Enable Realtime for `public.messages` and `public.chat_read_state` if not already published

## Tests

```bash
deno test functions/       # Edge Function handlers
supabase test db           # pgTAP: tests/database/ (needs `supabase start`)
```

## Read-state sync

`update_read_state` stores an optional `write_tag` (1–64 characters) with the
cursor, and every write replaces it. The server clears it when it moves the
cursor itself (a deleted read message). `chat_read_state` is in the Realtime
publication: a client that tags its writes drops changes carrying its own
tag and treats every other change as a read on another client.

## Idempotent sends

The app sends every message through its outbox, which retries a send
whose answer was lost (a timeout, a dropped connection, a 5xx, a rate
limit) with the same `client_message_id`. `send_message` takes it (1–64
characters) and answers a repeat with the message it stored the first
time. That needs migration `20261201000000_message_client_id.sql`: the
`messages.client_message_id` column and the partial unique index
`messages_client_message_id_key` on `(chat_id, sender_id,
client_message_id)`, which also settles two attempts racing (the loser
reads the winner's row). Apply it with `supabase db push` like the other
migrations; without it the function's lookup fails as `database_error`,
which the app reads as transient and keeps retrying.

## Idempotent edits

An edit is a pending action in the app's outbox too: shown at once, kept
across restarts, sent again with the same `edit_id` after a lost answer.
`edit_message` takes `{ chat_id, content, edit_id, message_id |
client_message_id, sender_id }` (the message by its id, or by the client
message id it was sent under), replaces the text, sets the `EDITED` flag
and `updated_at`, and keeps `edit_id` in `messages.last_edit_id`; a
repeat of the last edit answers the message as it stands and writes
nothing. Only the sender edits a message (`forbidden` otherwise); a
missing or deleted one is `message_not_found`. It needs migration
`20261202000000_message_edit_id.sql` (the `last_edit_id` column) and
`supabase functions deploy edit_message`; neither is applied to any hosted
project by the change that added them.

Error slugs follow `functions/_shared/errors.ts`: the transient ones
(`internal_error`, `service_unavailable`, `database_error`,
`rate_limited` with `retry_after_ms`) keep a message sending; every other
slug fails it with Retry.

## Deletes and read marks from the action log

The app keeps a delete or a read mark as a pending action too: the row
leaves (or the chat counts as read) at once, the action outlives a
restart and is sent again after a lost answer, and a refusal is dropped
silently. `delete_message` takes `{ chat_id, message_id |
client_message_id, sender_id }` and deletes the sender's message for
everyone by flagging it `DELETED` (content, rich content and extra
cleared): the id is never reused, `load_messages` leaves it out and
`changes_since` reports it as a delete. A message deleted already, or one
never stored, answers `{ deleted: true }` and writes nothing, so a resend
is harmless; another sender's message is `forbidden`. The read mark goes
through `update_read_state` as before, once per burst (the app holds it a
few seconds and sends the highest).

Migration `20261204000000_message_soft_delete.sql` adds the trigger that
moves the chat list's preview off a newest message just deleted; then
`supabase functions deploy delete_message`. Neither is applied to any
hosted project by the change that added them.

## Catch-up after a reconnect

The app keeps a copy of the chats it has read (the message cache). When it
comes back online, and at launch online, it asks `changes_since` what
changed in each cached chat since its cursor, applies the answer to the
copy and to the chat on screen, and keeps the new cursor; the header says
"Updating…" meanwhile.

`changes_since` takes `{ chat_id, cursor? }` and answers `{ changes,
cursor, too_far }`. `changes` lists, oldest first, each message's latest
change since the cursor: `{ id, deleted: false, message }` for a message
sent or edited (any `UPDATE`, `edit_message`'s included), `{ id, deleted:
true }` for one removed or flagged `DELETED`. The cursor is opaque to the
app (`"<microseconds>:<id>"` of the last change). `too_far: true` (no
changes, and the chat's present cursor) when there is no cursor, the
cursor is from before the purge horizon, or more than 500 things changed:
the app then keeps its rows and revalidates what it shows.

It needs migration `20261203000000_message_changes.sql`:

| Object | Role |
| --- | --- |
| `messages.changed_at` + trigger `messages_touch_changed_at` | the server's time of a row's last insert or update; index `(chat_id, changed_at, id)` |
| `message_tombstones` + trigger `messages_leave_tombstone` | a removed message is remembered, so "deleted" differs from "not fetched" |
| `message_changes_since`, `message_changes_head` | the changes after a cursor; a chat's present cursor |
| `message_changes_horizon`, `purge_message_tombstones(interval)` | the retention window: tombstones older than it are dropped and the horizon moves there; schedule it (pg_cron, e.g. daily with `'30 days'`) |

Then `supabase functions deploy changes_since`. Neither is applied to any
hosted project by the change that added them. A change committed later
than a reader's query with an earlier `changed_at` (two writers racing
within a transaction's span) can be missed by that catch-up; the realtime
feed and the app's revalidation of what it shows cover it.

## Keys

| Key | Use |
|-----|-----|
| **anon** | Flutter app (`SUPABASE_ANON_KEY`) |
| **service_role** | Migrations, seed scripts, CI only — never ship in the app |

## Security (v1)

Anon RLS is permissive for `chat_id = 1` demo only. Tighten policies or enable Supabase Auth before production.

## Message ids

Legacy `assets/comments/` ids are **0-based**; Postgres stores **protocol ids** `legacy_id + 1` (oldest = 1).
