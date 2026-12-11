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
4. `supabase functions deploy load_chats load_chat load_messages send_message edit_message delete_message changes_since get_read_state update_read_state get_state get_difference load_dialogs get_peer_dialogs` (the account sync functions verify the caller's JWT: keep `verify_jwt` on)
5. Seed order: `seed.sql` (disables last-message trigger) → `demo_messages.sql` → `chat_last_message_backfill.sql` (backfill + re-enable trigger) → `sync_demo.sql` (the second user and the other chats)
6. Enable Realtime for `public.messages`, `public.chat_read_state` and `public.user_updates` if not already published
7. Turn on anonymous sign-ins (Authentication → Sign In / Providers); `config.toml` does it locally
8. Schedule `select public.purge_user_updates('30 days')` (pg_cron, daily) beside `purge_message_tombstones`

## Tests

```bash
deno test functions/       # Edge Function handlers
supabase test db           # pgTAP: tests/database/ (needs `supabase start`)
tests/local/run.sh         # the same tests on a throwaway local Postgres
tests/local/run.sh --seed  # … after loading the seeds too
```

`tests/local/run.sh` needs only Postgres binaries (`initdb`, `pg_ctl`,
`psql`; Homebrew's `postgresql@17` is found on its own): it makes a cluster
in a temporary directory, loads `tests/local/stub.sql` (the roles,
`auth.uid()`, the Realtime publication and Realtime's broadcast table and
functions a Supabase database has) and
`tests/local/pgtap.sql` (the pgTAP assertions the tests use), applies every
migration, runs each `tests/database/*.test.sql`, then each
`tests/local/*.check.sh`, and removes the cluster. `--keep` leaves it
running and prints how to connect. `gapless_counter.check.sh` sends
messages from eight sessions at once into chats that share members while a
reader follows one user's log: it fails on a deadlock, on a hole the reader
meets, or on a counter that differs from a recount.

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

## Account sync

Each user has one ordered log of the changes they must see, in every chat
they are in: a message sent, edited or deleted, a read mark (theirs, or
another member's that reads their messages), a chat's settings or title,
the pinned order, a draft. A device keeps the position (`pts`) of the last
update it applied; after a launch, a resume, a reconnect or a hole in the
live feed it asks `get_difference` for what follows, in one request for all
its chats. The live feed is the same log rows over Realtime.

Migrations `20261207000000_chat_members.sql`,
`20261207000100_user_update_log.sql` and
`20261207000200_account_sync_reads.sql`; then deploy `get_state`,
`get_difference`, `load_dialogs` and `get_peer_dialogs`. None of it is
applied to any hosted project by the change that added it.

### Users

A device signs in anonymously (`supabase.auth.signInAnonymously()`), then
calls the RPC `join_demo` once: it binds the Auth user to a demo user and
puts that user in every group chat (kind 1), read up to its newest
message. `join_demo({ p_as_user: 1 })` claims a seeded user no one has
signed in as yet, so a device can go on as the demo's user 1 (the seeded
user 2 is the peer); without it a new user (id 1000 and up) is made. It
answers `{ user_id, state: { pts, date } }`; a user signed in already gets
their own id back. A caller not joined gets `not_registered`
(`unauthorized` from the Edge Functions).

The account sync functions act as the caller: the Edge Functions pass the
caller's `Authorization` header to the database, and the SQL finds the
user with `auth.uid()`. The older chat functions still take a user id in
the body with the service role.

### Tables

| Object | Role |
| --- | --- |
| `users.auth_id` | the Auth user signed in as this user |
| `chat_members` | membership and each member's state of a chat: `read_inbox_max_id` (only rises), `read_outbox_max_id` (another member's mark: own messages up to it are read), `unread_count` and `unread_mentions` (kept by the server: incoming, not deleted, above the read mark), `marked_unread`, `pinned_rank`, `folder` (0 main, 1 archive), `muted_until`, `draft` + `draft_at` |
| `message_mentions` | who a message mentions: a rich span with the MENTION style (`0x0080`) whose `meta` is `{ "user_id": n }`, or a reply to their message |
| `user_sync_state` | per user: `pts`, the newest update's position, and `purged_pts`, how far the log was purged |
| `user_updates` | the log: `(user_id, pts)` key, `pts_count` (always 1), `kind`, `chat_id`, `message_id`, `payload`, `at` |

Existing users start at `pts` 0 with an empty log; the migration makes
every reader of `chat_read_state` and every sender a member, counted from
their read mark.

### The counter

`append_user_update` bumps each user's `pts` with an `UPDATE` inside the
writer's transaction. The row lock serialises that user's writers until
commit, so a later writer goes on from the committed value, a writer that
rolls back takes its bump with it, and a reader that sees `pts = n` sees
every row up to `n`: no holes, commit order is `pts` order. Several users
are locked in user id order, and every writer locks them before it touches
`chat_members`, so writers never wait on each other in a cycle.
`get_difference`, `load_dialogs` and `get_peer_dialogs` each read in one
snapshot, so the state they answer agrees with the rows they list.

### Updates

Every update of a chat the user is in also carries `counters: {
unread_count, unread_mentions, read_inbox_max_id, read_outbox_max_id }`,
the user's values after it (null after leaving). A device takes them as
they are and never computes a counter itself.

| `kind` | To | `payload` |
| --- | --- | --- |
| `new_message` | every member, the sender too (its `client_message_id` names the echo) | `{ message, outgoing, mentions_me }` |
| `edit_message` | every member | `{ message }` |
| `delete_messages` | every member | `{ ids, top_changed, new_top }`: whether the top message went, and the chat's preview after it (null when none is left) |
| `read_inbox` | the reader | `{ max_id, still_unread_count }` |
| `read_outbox` | each other member with a message of theirs newly read | `{ max_id }` |
| `chat_summary` | the member (on joining, on a settings change); every member (a new title, avatar, kind or parent) | `{ dialog }` |
| `chat_removed` | the member who left | `{}` |
| `draft` | the member | `{ draft }`: `{ text, …, date }` or null |
| `pinned_order` | the member (no `chat_id`) | `{ chat_ids }`, in order |
| `filters` | the user (no `chat_id`), on any change of their chat filters | `{ filters }`: the whole list, in order (see "Chat filters and contacts") |

`message` is the shape `load_messages` sends; `new_top` the
`last_message` preview of `load_chats`. A device skips a kind it does not
know and still moves its `pts`. An edit that changes no field shown (an
edit id alone), or a change to a message already deleted, appends nothing.
Unread counters are kept per message sent and deleted, and counted again on
a read; an edit does not move them.

A dialog (`load_dialogs`, `get_peer_dialogs`, `chat_summary`): `{ chat_id,
kind, parent_id, title, peer_id, avatar_url, member_count, top_message: {
id, sender_id, created_at, kind, flags, content_preview } | null,
unread_count, unread_mentions, read_inbox_max_id, read_outbox_max_id,
marked_unread, pinned_rank, folder, muted_until, draft, order_date,
contact, bot }`. `contact`: a direct chat whose other member is one of
the caller's contacts (the saved chat too); `bot`: one whose other member
has the `BOT` user flag (`0x0002`).
A direct chat names its other member (`peer_id`) and, without a title or
picture of its own, takes theirs. Times are Unix seconds; a top message is
outgoing when its `sender_id` is the device's user. The list is ordered by `pinned_rank`, then `order_date` (the
newer of the top message's and the draft's) descending, then `chat_id`
descending.

### Reading

| Edge Function | Body | Answer |
| --- | --- | --- |
| `get_state` | `{}` | `{ user_id, pts, date }` |
| `get_difference` | `{ pts, limit? (1–1000, 200), total_limit? }` | `{ updates, state: { pts, date }, slice, too_long }` |
| `load_dialogs` | `{ limit? (1–500, 100), page_token? }` | `{ dialogs, next_page_token, state }` |
| `get_peer_dialogs` | `{ chat_ids }` (1–100) | `{ dialogs, state }` |

- `get_difference`: complete (every update after `pts`, `state` the present
  one), a slice (`slice: true`: the first `limit`, `state.pts` the last
  listed; apply and ask again from it), or `too_long: true` with no
  updates when `pts` is behind the purge horizon, more than `total_limit`
  updates follow it (send it on the first difference after a launch: 5000
  on Wi-Fi, 1000 otherwise), or it is ahead of the server. On too long a
  device reloads its chat list's first page, keeps its cached rows, and
  starts from `state`. An update is the log row as Realtime sends it.
- `load_dialogs`: at most `limit` entries in list order; pass
  `next_page_token` (an opaque string, null on the last page) for the next.
  Its `state` comes from the same snapshot: a device without a sync state
  starts from it.
- `get_peer_dialogs`: the entries of chats an update named that the device
  has no entry for; a chat the caller is not in is left out.

Errors: `unauthorized` (not signed in, or not joined), `malformed_frame`,
`database_error` (transient). The SQL functions behind them
(`get_state()`, `get_difference(p_pts, p_limit, p_total_limit)`,
`load_dialogs(p_limit, p_page_token)`,
`get_peer_dialogs(p_chat_ids)`) are callable as RPCs too.

### Writing

RPCs the signed-in user calls (`supabase.rpc`); each appends its updates.

| RPC | Arguments | Answer |
| --- | --- | --- |
| `read_history` | `p_chat_id, p_max_id, p_write_tag?` | the caller's counters |
| `save_draft` | `p_chat_id, p_draft` (`{ text, … }` or null) | the draft with its date, or null |
| `update_chat_settings` | `p_chat_id, p_settings` (`folder`, `muted_until`, `marked_unread`; keys left out stay) | the dialog |
| `set_pinned_chats` | `p_chat_ids` (in order, at most 100; the rest unpinned) | the order |
| `pin_chat` | `p_chat_id, p_pinned` (on top of the pinned ones, or unpinned) | the order |
| `delete_chat` | `p_chat_id, p_how` (`for_me`, `for_everyone`, `leave`) | `{ removed: true }` |

`read_history` clamps the mark to the chat's newest message and writes
`chat_read_state` as `update_read_state` does; a mark at or below the
present one changes nothing. Read marks still go to `chat_read_state`
(either way) while older clients read it, and its trigger moves
`chat_members` and appends the updates. A chat the caller is not in is
refused (`not_chat_member`, SQLSTATE 42501); a bad argument is SQLSTATE
22023.

### Realtime

`user_updates` is in the `supabase_realtime` publication and its policy
lets a user read only their own rows: subscribe to `INSERT` on
`public.user_updates` with the filter `user_id=eq.<user id>`. Rows arrive
in commit order, which is `pts` order; one that does not follow the
device's `pts` by one is a hole: wait a moment for the missing one, then
ask `get_difference`. Realtime keeps nothing for a device that was away,
so a device also asks after every resubscribe and on return to the
foreground.

### Retention

`purge_user_updates(keep interval default '30 days')` drops older log rows
and raises each user's `purged_pts` to the newest one it dropped; a device
behind that gets too long. Schedule it daily (pg_cron).

### The app's client

The example app follows this log with `CHAT_SOURCE=backend`
(`example/lib/src/features/chat/sync/backend/`):

| Step | What the app does |
| --- | --- |
| first launch | `signInAnonymously()`, then `join_demo({ p_as_user: 1 })` (on `user_taken`, `join_demo()` for a guest); the user id is kept on the device, the session by the Supabase client |
| launch | the cached chat list shows; with a stored state, `get_difference` with `total_limit` 5000 on Wi-Fi, 1000 otherwise; without one, `load_dialogs` and its `state` |
| live | Realtime `INSERT` on `user_updates`, `user_id=eq.<user id>`; a row that does not follow the device's `pts` waits 1 s for the missing ones, then `get_difference` |
| resubscribe, foreground | `get_difference` |
| `too_long` | `load_dialogs` (first page), then `changes_since` for every cached chat; no cached row is dropped |
| unknown chat | `get_peer_dialogs` |
| read mark | `read_history` (held a few seconds, the highest sent) |
| mark unread, mute, archive | `update_chat_settings` (`marked_unread`, `muted_until`, `folder`) |
| pin, unpin | `pin_chat` |
| delete a chat | `delete_chat` (after the Undo notice has gone) |
| send, edit, delete | the older chat functions, `sender_id` the joined user |

Every answer is decoded strictly (a missing field or a wrong type fails the
sync, which tries again later); an update `kind` the app does not know
still moves its `pts`. The counters an update carries are taken as they
are. The app derives only what the wire does not carry: a message's
preview line, `muted` from `muted_until`, an avatar version from the
picture's address, and no unread reactions.

What is left on the server for the app: the chat functions (`send_message`,
`edit_message`, `delete_message`, `load_chat`, `load_messages`,
`get_read_state`, `changes_since`) still take `sender_id` / `user_id` in
the body with the service role, so they trust the app to name its own
user; moving them to the caller's session (`auth.uid()`) is the next step.

## The chat list's commands

The chat list's commands (mark read or unread, pin, mute, archive, delete)
are pending actions of the app's outbox like a message's delete: shown in
the list at once, kept across a restart, sent again after a lost answer,
and dropped silently when refused. Each is one RPC of the signed-in user
(the table under "The app's client"), and comes back to every device of
the user through the update log.

Migration `20261209000000_chat_list_commands.sql`:

| Object | Role |
| --- | --- |
| `chat_members.cleared_up_to` | the newest message of a chat the member deleted for themselves: the member's list shows nothing at or below it (no top message, no unread), and leaves the chat out while nothing newer is in it and no draft; a new message brings it back |
| `recount_chat_member`, `user_dialogs` | replaced: they count and show from above `cleared_up_to` |
| `pin_limit(folder)` | 5 pinned chats in the main list, 100 in the archive |
| `pin_chat(p_chat_id, p_pinned)` | pins the chat on top of the caller's pinned ones (one `pinned_order` update), or unpins it; a pin past the folder's limit is refused (`pinned_limit`, SQLSTATE 22023) |
| `delete_chat(p_chat_id, p_how)` | `for_me`: the history cleared for the caller (read up to it, unpinned, the mark and the draft gone) and `chat_removed` to the caller; `for_everyone` (a direct chat): every message flagged `DELETED` first (a `delete_messages` to every member each); `leave` (a group or a channel): the membership removed (`chat_removed` by its trigger). A chat gone already changes nothing |

pgTAP: `tests/database/chat_list_commands.test.sql`. `load_messages`
still serves the whole history to the service role: a chat reopened after
a delete for me shows what the server keeps until it reads as the caller
(`auth.uid()`) and honours `cleared_up_to`, the next step with the other
chat functions. Nothing of it is applied to any hosted project by the
change that added it: `supabase db push` it.

Migration `20261210000000_reorder_pinned_chats.sql`:
`reorder_pinned_chats(p_folder, p_chat_ids)` puts the caller's pinned chats
of one folder in the given order (a pinned chat it does not name first, a
chat not pinned there passed over, the other folder's ranks kept); one
`pinned_order` update per change. pgTAP:
`tests/database/reorder_pinned_chats.test.sql`. Not applied anywhere by the
change that added it: `supabase db push` it.

## Chat filters and contacts

The user's chat filters are the folder tabs over the chat list: a rule
(the kinds of chat included, the muted, read or archived ones left out,
chats always or never shown) and the filter's own pinned chats. The
server keeps the rules; the device decides which chats a filter shows.
Every change logs one `filters` update carrying the whole list, which a
device stores as it is; a device with no state, or one answered too long,
asks `get_chat_filters`.

A filter is `{ id, title, include_kinds, exclude_muted, exclude_read,
exclude_archived, always, never, pinned }`: `id` 2 to 255 (the client
picks the lowest free), `title` 1 to 12 characters, `include_kinds` of
`contacts`, `non_contacts`, `groups`, `channels`, `bots`, the sets chat
ids (`always` without the pinned ones, `pinned` top first).

Migration `20261212000100_chat_filters.sql`:

| Object | Role |
| --- | --- |
| `chat_filters`, `chat_filter_chats` | the rules and the chats they name (`always`, pinned with a rank, or `never`); RLS: the user reads their own, writes go through the RPCs |
| `contacts` | each user's contacts; RLS as above |
| `user_updates.kind` | gains `filters` |
| `user_dialogs` | replaced: an entry carries `contact` and `bot` |
| `get_chat_filters()` | the caller's filters, in order |
| `save_chat_filter(p_filter)` | makes or edits one, whole; a new one goes last; chats the caller is not in are passed over; past 10 filters `filter_limit`, past 100 chats named `filter_chat_limit` (SQLSTATE 22023) |
| `delete_chat_filter(p_id)` | deletes one; the others keep their order |
| `reorder_chat_filters(p_ids)` | the unnamed first, then the named in order |
| `pin_in_filter(p_filter, p_chat_id, p_pinned)` | pins on top of the filter's own pins (shown always), or unpins (out of the filter's named chats); `pinned_limit` past 100 named |
| `reorder_filter_pinned(p_filter, p_chat_ids)` | the filter's pinned chats in order, as `reorder_pinned_chats` does for a folder |
| `get_contacts()`, `add_contact(p_user_id)`, `remove_contact(p_user_id)` | the caller's contacts; a change logs a `chat_summary` of each direct chat with that user |

A chat the user leaves leaves their filters (one `filters` update). Each
write answers the filters as they are after it; a change that changes
nothing logs nothing. pgTAP: `tests/database/chat_filters.test.sql`. Not
applied anywhere by the change that added it: `supabase db push` it.

## Presence

Who is online, when someone was last seen, and what a member is doing in a
chat (typing, recording, uploading, choosing). None of it is in
`user_updates`: a status or an action is news only while it is fresh, and a
device that was away asks again. Both reach a user as Realtime broadcasts
on the private topic `user:<users.id>`.

Migration `20261211000000_presence.sql`:

| Object | Role |
| --- | --- |
| `user_status` | per user: `online_until`, `last_seen_at`, `last_seen_privacy` (`everybody` or `nobody`); row level security on, no policies: only the functions below read or write it |
| `chat_action_sends` | each user's last action time per chat, for the one per second limit; no access |
| `presence_status(user, viewer)` | a user's status as the viewer may see it (internal) |
| `presence_audience(user)` | who gets a user's status: the other members of their direct chats and of their groups of at most 200 members, never channels (internal) |
| `broadcast_status(user)` | sends the status to each of the audience, as each may see it (internal) |
| policy `presence: own user topic` on `realtime.messages` | a signed-in user receives broadcasts on `user:<their id>` only; no insert policy, clients never send there |

### RPCs

| RPC | Arguments | Answer |
| --- | --- | --- |
| `update_status` | `p_offline?` (false) | `{ server_time }` (Unix ms) |
| `send_chat_action` | `p_chat_id, p_kind?` (null cancels) | whether it was sent |
| `get_statuses` | `p_user_ids` (at most 200) | an array of statuses |
| `get_chat_online` | `p_chat_id` | `{ members, online }` |
| `set_last_seen_privacy` | `p_privacy` (`everybody`, `nobody`) | the stored value |
| `get_last_seen_privacy` | none | the caller's, `everybody` when never set |

- `update_status`: online is `now() + 70 s` (a client renews it while in the
  foreground); offline sets `last_seen_at` and ends the window now. The new
  status goes to the audience.
- `send_chat_action`: the caller must be a member (`not_chat_member`,
  SQLSTATE 42501); a channel is refused the same way (members cannot write
  there). `p_kind` is one of `typing`, `recording_voice`,
  `recording_round`, `uploading_photo`, `uploading_video`,
  `uploading_file`, `uploading_audio`, `uploading_round`,
  `choosing_sticker`, `playing_game`, `choosing_location`,
  `choosing_contact` (22023 otherwise). It answers false and sends nothing
  in a chat of more than 200 members, or for an action within a second of
  the caller's last one in the chat; a cancel always goes and does not
  count.
- `get_statuses`: the caller and users sharing any chat with the caller,
  in the order asked; others are left out. A null id is 22023.
- `get_chat_online`: `online` counts members online who show it to the
  caller (privacy `everybody`, or the caller).
- `set_last_seen_privacy`: the audience gets the status as it may see it
  now.

### Wire

| Event | Payload |
| --- | --- |
| `status` | `{ user_id, kind: "online", until }`, `{ user_id, kind: "offline", last_seen }` or `{ user_id, kind: "long_ago" }`; to a viewer the user hides it from, `{ user_id, kind }` with a bucket: `recently` (up to 3 days), `within_week` (7), `within_month` (30), `long_ago` |
| `action` | `{ chat_id, user_id, name, kind }`, `kind` null for a cancel |

Times are Unix milliseconds. Last seen is the newer of `last_seen_at` and
`online_until`; online now counts as age 0 for a bucket. `get_statuses`
answers the same status objects.

Fan-out: a status goes to co-members of direct chats and of groups up to
200 members; an action to the other members of chats up to 200 members.

### Setup

1. `supabase db push`
2. In the project's Realtime settings turn OFF "Allow public access":
   private channels only. `postgres_changes`, which the update log uses,
   is unaffected.
3. Nothing needs adding to the `supabase_realtime` publication, and there
   is no Edge Function to deploy: the functions above are RPCs.

The client calls `realtime.setAuth` with the session's token, then
subscribes to the private channel `user:<id>` (`config: { private: true
}`) and listens for the broadcast events `status` and `action`.

pgTAP: `tests/database/presence.test.sql`; `tests/local/stub.sql` stubs
`realtime.messages`, `realtime.send` and `realtime.topic()` for the local
run. Not applied to any hosted project by the change that added it.

## Keys

| Key | Use |
|-----|-----|
| **anon** | Flutter app (`SUPABASE_ANON_KEY`) |
| **service_role** | Migrations, seed scripts, CI only — never ship in the app |

## Security (v1)

Anon RLS is permissive for `chat_id = 1` demo only. Tighten policies or enable Supabase Auth before production.

A signed-in user (role `authenticated`, anonymous sign-ins included) reads
their own `chat_members`, `chat_read_state`, `user_sync_state` and
`user_updates` rows, every user's profile, and the chats, messages and
previews of chats they are in. Nobody writes the per-user tables through
the API: the triggers and the RPCs above do, as security definer
functions. The Edge Functions that take a user id in the body (the chat
functions) still trust it; they run with the service role.

## Message ids

Legacy `assets/comments/` ids are **0-based**; Postgres stores **protocol ids** `legacy_id + 1` (oldest = 1).
