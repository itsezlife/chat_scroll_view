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
5. Seed order: `seed.sql` (disables last-message trigger) → `demo_messages.sql` → `chat_last_message_backfill.sql` (backfill + re-enable trigger) → `sync_demo.sql` (the second user and the other chats) → `content_library.sql` (packs and reactions)
6. Enable Realtime for `public.messages`, `public.chat_read_state` and `public.user_updates` if not already published
7. Turn on anonymous sign-ins (Authentication → Sign In / Providers); `config.toml` does it locally
8. Schedule `select public.purge_user_updates('30 days')` (pg_cron, daily) beside `purge_message_tombstones`
9. Packs and their files: [Content library](#content-library)
10. Pushes: [Notifications → Setup](#setup-by-hand) (Firebase, secrets, pg_net, pg_cron, Vault, `push_dispatch`)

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
`auth.uid()`, the Realtime publication, Realtime's broadcast table and
functions, and Storage's two tables a Supabase database has) and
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
sent or edited (any `UPDATE`, `edit_message`'s, a change of its reactions
and its content opened included), `{ id, deleted: true }` for one removed or flagged `DELETED`. The cursor is opaque to the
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
| `edit_message` | every member | `{ message, reactions, content_opened }`: beside the message, its reactions as that member sees them, or null, and whether it is opened for them ([Opened content](#opened-content)) |
| `delete_messages` | every member | `{ ids, top_changed, new_top }`: whether the top message went, and the chat's preview after it (null when none is left) |
| `message_reactions` | every member, on a change of a message's reactions; its author alone, when they read them | `{ reactions }`: the message's whole picture for that member, or null when none is left ([Reactions](#reactions)) |
| `content_opened` | who opened a voice or a round video; the sender, once anybody opened it | `{ ids }`: the messages newly opened for that member, in order ([Opened content](#opened-content)) |
| `read_inbox` | the reader | `{ max_id, still_unread_count }` |
| `read_outbox` | each other member with a message of theirs newly read | `{ max_id }` |
| `chat_summary` | the member (on joining, on a settings change, when their unread reactions move); every member (a new title, avatar, kind or parent) | `{ dialog }` |
| `chat_removed` | the member who left | `{}` |
| `draft` | the member | `{ draft }`: `{ text, …, date }` or null |
| `pinned_order` | the member (no `chat_id`) | `{ chat_ids }`, in order |
| `filters` | the user (no `chat_id`), on any change of their chat filters | `{ filters }`: the whole list, in order (see "Chat filters and contacts") |
| `notify_settings` | the user (no `chat_id`), on a change of the notification settings | `{ settings }`: as `get_notify_settings` answers ([Notifications](#notifications)) |

`message` is the shape `load_messages` sends; `new_top` the
`last_message` preview of `load_chats`. A device skips a kind it does not
know and still moves its `pts`. An edit that changes no field shown (an
edit id alone), or a change to a message already deleted, appends nothing.
Unread counters are kept per message sent and deleted, and counted again on
a read; an edit does not move them.

A dialog (`load_dialogs`, `get_peer_dialogs`, `chat_summary`): `{ chat_id,
kind, parent_id, title, peer_id, avatar_url, member_count, top_message: {
id, sender_id, created_at, kind, flags, content_preview } | null,
unread_count, unread_mentions, unread_reactions, read_inbox_max_id,
read_outbox_max_id, marked_unread, pinned_rank, folder, muted_until, draft, order_date,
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

RPCs the signed-in user calls (`supabase.rpc`); each appends its updates. Reactions have their own
([Reactions](#reactions)).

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
(`example/lib/src/backend/supabase/`):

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
| react, read reactions, read all | `set_message_reactions`, `read_reactions`, `read_all_reactions` |
| open a voice or a round video | `open_content` (kept on the device until answered, sent again after a lost link) |
| who reacted, the oldest unread reaction | `get_message_reactors`, `get_oldest_unread_reaction` |
| delete a chat | `delete_chat` (after the Undo notice has gone) |
| send, edit, delete | the older chat functions, `sender_id` the joined user |

Every answer is decoded strictly (a missing field or a wrong type fails the
sync, which tries again later); an update `kind` the app does not know
still moves its `pts`. The counters an update carries are taken as they
are. The app derives only what the wire does not carry: a message's
preview line, `muted` from `muted_until`, and an avatar version from the
picture's address.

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

Migration `20261212000100_chat_filters.sql` (then
`20261212000200_update_kinds.sql`, which keeps both its `filters` and the
push notifications' `notify_settings` in the update log's kinds):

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

## Reactions

What users answer a message with. A client sends its user's whole set for a
message; every member is told the message's whole picture, each their own
(which reactions are theirs and which are unread differ), as a
`message_reactions` update. It is no edit: `updated_at` and the `EDITED`
flag stay.

A reaction is text, the client's encoded content key: `unicode:1F44D` (the
code points in upper-case hex, joined by `-`), `document:<id>` or
`external:<id>` (a custom emoji). A picture is `{ counts: [{ reaction,
count, chosen_order }], recent: [{ user_id, reaction, date, unread, mine
}], can_see_list }`: `counts` the most chosen first, `chosen_order` the
place among the member's own or null; `recent` the last three reactors,
the newest last; `date` in Unix seconds. A channel shows counts only: no
reactors, and nothing unread.

Migration `20261224000000_message_reactions.sql`:

| Object | Role |
| --- | --- |
| `message_reactions` | one row per user and reaction on a message, and whether the message's author has seen it; no client access |
| `chats.reactions_mode`, `reactions_list` | `all`, `list` (only those in the list) or `none` |
| `chats.reactions_own_limit`, `reactions_distinct_limit` | how many one member has on a message (1), how many different ones it holds (null: 11) |
| `chats.reactions_custom`, `chat_members.can_react` | whether a member may bring a custom reaction; whether the member may react at all |
| `user_updates.kind` | gains `message_reactions` |
| `user_dialogs`, `messages_write_user_updates` | replaced: an entry carries `unread_reactions` (the member's messages with a reaction they have not seen, counted from the rows); an `edit_message` carries the reactions |
| `messages_drop_reactions` | a deleted message loses its reactions, and its author hears the count that is left |
| `set_message_reactions(p_chat_id, p_reactions, p_message_id \| p_client_message_id)` | the caller's set, in the order chosen; past the own limit the oldest go; answers `{ reactions }` |
| `read_reactions(p_chat_id, p_message_ids)`, `read_all_reactions(p_chat_id)` | the caller has seen the reactions on their messages: a `message_reactions` per message read and one `chat_summary`, to the caller; answers `{ unread_reactions }` |
| `get_message_reactions(p_chat_id, p_message_ids)` | the pictures by message id; `load_messages` and `changes_since` put them on their messages (`reactions`) when the caller is signed in and in the chat |
| `get_message_reactors(p_chat_id, p_message_id, p_limit, p_reaction?, p_cursor?)` | who reacted, the newest first: `{ reactors, total, next_cursor }`, `total` under the filter |
| `get_oldest_unread_reaction(p_chat_id)` | the caller's oldest message with an unread reaction, or null |
| `get_reaction_rules(p_chat_id)` | `{ mode, list, own_limit, distinct_limit, custom, can_react }` for the caller |

A reaction refused for a rule of the chat is SQLSTATE `RX001` with the
reason as its message: `reactions_off`, `reaction_not_allowed`,
`reaction_not_in_list`, `custom_reaction_unavailable`, `reaction_limit`.
The last three do not touch a reaction already on the message, and taking
one's own off is never refused. A set the caller has already, and a read
of nothing unread, log nothing. The rules have no screen: set the columns
by hand.

pgTAP: `tests/database/message_reactions.test.sql`. Not applied to any
hosted project by the change that added it: `supabase db push` first, then
`supabase functions deploy load_messages changes_since` (they call
`get_message_reactions`).

## Opened content

A voice message or a round video says whether it was opened, which is not
whether the message was read. Two people are told, by a `content_opened`
update: who opened it, on every device of theirs, and who sent it, once
anybody did. Another member of a group keeps it as it was for them.

Migration `20261227000000_content_opened.sql`:

| Object | Role |
| --- | --- |
| `message_opens` | one row per user and message they opened, never its sender's; gone with the message; no client access |
| `user_updates.kind` | gains `content_opened` |
| `messages_write_user_updates` | replaced: an `edit_message` carries `content_opened` beside the reactions |
| `open_content(p_chat_id, p_message_ids)` | the caller opened these (1 to 1000); their own, deleted and unknown ones, and those opened before, are left out, so asking again is safe; answers `{ ids }`, those newly opened |
| `get_opened_content(p_chat_id, p_message_ids)` | which are opened for the caller; `load_messages` and `changes_since` put it on their messages (`content_opened`) when the caller is signed in and in the chat |

The functions do not look at what a message holds: a message carries no
media on this server yet. A message that is to go once it was opened is the
client's to take away; the server does not remove its content.

pgTAP: `tests/database/content_opened.test.sql`. Not applied to any hosted
project by the change that added it: `supabase db push` first, then
`supabase functions deploy load_messages changes_since` (they call
`get_opened_content`).

## Content library

Packs of stickers and custom emoji, what each piece of content is, the packs
each user has, the files in Storage, and the reactions there are.

Migration `20261226000000_content_library.sql`:

| Table | A row | Read by |
| --- | --- | --- |
| `content_packs` | a pack: kind, title, cover, whether new users are given it (`default_rank`) | every signed-in user |
| `content_items` | a piece of content by its key: what it is, its pack and place there, its file's `storage_path` | every signed-in user |
| `user_packs` | a pack a user has, and its place in their list | that user |
| `available_reactions` | a reaction, and its place | every signed-in user |

Row level security is on for all four, and no client writes them: the first
two and the reactions are seeded, and a trigger gives a new user the default
packs (`give_default_packs`, which the seed runs for the users there are).
Installing and removing a pack stays on the device: there is no call for it.

A file is an object of the private bucket `library`. Its policy lets in who
the functions do, a signed-in user that has joined.

| RPC | Answers |
| --- | --- |
| `get_installed_packs(p_limit, p_cursor)` | `{ packs: [{ id, title }], next_cursor }`, the caller's, in their order |
| `get_pack(p_pack_id)` | `{ id, kind, title, cover, official, items }`; null when there is none |
| `get_pack_contents(p_pack_id, p_limit, p_cursor)` | `{ items, next_cursor }`, in the pack's order |
| `search_content(p_query, p_limit, p_cursor)` | the same, for an emoji it stands for or a part of its name; by key |
| `describe_content(p_keys)` | an array of items; a key there is not is left out |
| `get_content_file(p_key)` | `{ path, byte_size }`; null when there is no such file, one not uploaded yet among them |
| `get_available_reactions()` | an array of reactions, in order |

A page has 1 to 100 entries and a call describes 100 keys at most
(`malformed_frame` otherwise). A cursor is opaque to the app, and null on the
last page. An item's keys are `content_item_json`'s.

The app reads the object at `path` from Storage with a `Range`, as the
signed-in user. One that comes whole is cut; one of another length than
`byte_size` is not taken, and is looked for again.

### Before the migration

The functions are not found (PGRST202), which the app reads as the server
unable to answer now, not as an answer of nothing:

| | The app |
| --- | --- |
| packs | shows those the device holds, and asks again when the connection is back, as the panel opens and at the next launch |
| reactions | keeps the last answer, and asks again when the connection is back and at the next launch |
| a file | fails for now and may be asked for again |

A project migrated and not seeded has answered: no packs and no reactions.
Seed it right after the migration.

### Setup

From `example/`, linked to the project (`supabase link --project-ref <ref>`):

```bash
supabase db push
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/seeds/content_library.sql
SUPABASE_URL=https://<ref>.supabase.co SUPABASE_SECRET_KEY=<secret key> \
  supabase/seeds/upload_content_library.sh
```

`DATABASE_URL` is the project's connection string (Dashboard → Connect);
the SQL editor runs the seed as well. The secret key (or the legacy
`service_role` key) is under Project Settings → API Keys. There is no
function to deploy. Locally `supabase db reset` runs the migration and the
seed, and `supabase status` prints the address and the key for the upload.

Check: `select count(*) from public.content_items i join storage.objects o on
o.bucket_id = 'library' and o.name = i.storage_path;` answers 50.

The seed and the list of files are generated from the app's fixtures. After
one of them changes, from `example/`:

```bash
UPDATE_LIBRARY_SEED=1 flutter test test/backend/supabase/library_seed_test.dart
```

pgTAP: `tests/database/content_library.test.sql`. Not applied to any hosted
project by the change that added it.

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
run. A hosted project gets it with `supabase db push`, as every migration.

## Notifications

Pushes for a message that arrives while the app sleeps, and for a read or
a delete elsewhere that should clear what a device shows. FCM carries them
to Android and, through Firebase's APNs link, to iOS. Every push holds a
notice encrypted for the one device (AES-256-GCM with a key the device
registered), so Google and Apple never see message text.

Migration `20261212000000_push_notifications.sql`:

| Object | Role |
| --- | --- |
| `push_devices` | per install: `user_id`, `device_id` (the install's own id), `platform` (`android`, `ios`), FCM `token` (unique), `key_id` (8 bytes), `key` (32 bytes), `locale`, `app_version`, `last_registered_at`; no client access |
| `notify_settings` | per user and chat kind (`direct`, `group`, `channel`): `muted_until`, `preview`; no row means on, with preview; no client access |
| `push_queue` | one row per device and update waiting to go: `kind` (`message`, `read`, `delete`), `chat_id`, `message_id` / `max_id` / `ids`, `mention`, `attempts`, `not_before`; ids only, never text; no client access |
| trigger `user_updates_enqueue_pushes` | after each insert statement on `user_updates`: queues the pushes (below) and kicks `push_dispatch` once |
| `push_kick()` | `net.http_post` to Vault's `push_dispatch_url` with `Authorization: Bearer` Vault's `push_dispatch_secret` (internal); without pg_net or either secret it does nothing, and nothing fails |
| `push_kick_due()` | the pg_cron job (every minute): drops devices not registered for 90 days, kicks when a row is due (internal) |
| `user_updates` kind `notify_settings` | a change of the settings, so every device of the user follows |

What is queued, for each device of the user the update is for:

| Update | Push | When |
| --- | --- | --- |
| `new_message` | `message` | incoming only (never to the sender's devices), and the chat is not muted (`chat_members.muted_until`) and its kind not switched off (`notify_settings.muted_until`); a message that mentions the user (a mention, or a reply to them) goes through either way |
| `read_inbox` | `read` | always: clears the chat's notices up to `max_id` |
| `delete_messages` | `delete` | an incoming message above the user's read mark went (one a device may show) |

Edits push nothing. A user without a device queues nothing.

### RPCs

| RPC | Arguments | Answer |
| --- | --- | --- |
| `register_push_device` | `p_device_id, p_platform, p_token, p_key_id, p_key, p_locale?, p_app_version?` (key id and key in base64) | none |
| `unregister_push_device` | `p_token` | whether a device of the caller's was removed |
| `get_notify_settings` | none | `{ direct, group, channel }`, each `{ muted_until, preview }` |
| `set_notify_settings` | `p_kind, p_muted_until?` (Unix seconds; null: on), `p_preview?` (true) | the same shape, after the change |
| `reset_notify_settings` | none | the same shape: every kind on, with preview |

- `register_push_device` is called on every start, token refresh and sign
  in. It updates the install's row; an install signed in as another user
  moves to that user (its waiting pushes go); a token another install held
  moves to this one. A bad platform, length or base64 is 22023.
- `set_notify_settings` / `reset_notify_settings` append one
  `notify_settings` update when something changed. Off for good is a far
  future `muted_until`, as for a chat's mute.

For `push_dispatch` only (granted to `service_role`):

| RPC | Does |
| --- | --- |
| `push_claim(p_limit)` | holds up to `p_limit` due rows for 60 s and answers `[{ id, device: { id, platform, token, key_id, key, locale }, notice }]`; a row whose message is gone or read by now is removed instead; rows older than a day or claimed 8 times are given up |
| `push_done(p_ids)` | removes rows that went, or never can |
| `push_retry(p_ids, p_after_seconds?)` | due again after 15 s × 2^(claims − 1), at most an hour, or `p_after_seconds` when longer |
| `push_drop_devices(p_device_ids)` | removes devices whose token FCM no longer knows, with their rows |

### Wire

A push's `data` (every value a string): `{ v: "1", kid, p }`. `kid` is the
device's key id; `p` is base64 of the 12-byte nonce, the ciphertext and the
16-byte tag of AES-256-GCM (no associated data) over the UTF-8 JSON notice:

| `k` | Notice |
| --- | --- |
| `msg` | `{ k, pts, chat, chat_kind, chat_title, chat_avatar?, msg, sender, sender_id, avatar?, text?, media?, mention, silent, date }` |
| `read` | `{ k, pts, chat, max_id }` |
| `del` | `{ k, pts, chat, ids }` |

A key left out is null. `text` (at most 256 characters) and `media`
(`photo`, `file`) are there only when the chat kind's preview is on.
`chat_kind` is the chat's `kind` number; `chat_title` of a direct chat is
the sender's name; `date` is Unix seconds. `pts` is the update's: a device
asks `get_difference` from its own state as usual.
`functions/push_dispatch/fixtures/notice_v1.json` holds a key, nonces,
notices and the wires they make, for a device's decoder to test against.

Per platform (FCM HTTP v1):

- Android: a data message, `android.priority` `HIGH` for `msg`, `NORMAL`
  for a clear; TTL one day. The app draws the notification itself.
- iOS (FCM's `apns` block): `msg` is an alert, `apns-push-type: alert`,
  priority 10, `mutable-content: 1` (the notification service extension
  decrypts and replaces the text; the alert's own body, "New message" in
  the device's language, shows if it cannot), `thread-id` = chat id,
  `category` `r` (direct), `gr` (group), `c` (channel), `sound: default`
  unless silent. A clear is a background push (`apns-push-type:
  background`, priority 5, `content-available: 1`), which iOS may delay or
  drop.

### `push_dispatch`

Deno, `functions/push_dispatch/`. pg_net POSTs to it (no body) with the
shared secret as the bearer token; anything else is 401. It claims batches
of 500, seals each notice for its device, sends 20 at a time, and reports:
sent and refused (400) rows done, `UNREGISTERED` / 404 /
`SENDER_ID_MISMATCH` drops the device, 429 / 5xx / network errors retry
(after FCM's `Retry-After` when given), a 401 renews the OAuth token. It
goes on while a claim comes back full, for up to 40 s. The OAuth token is
signed from the service account and kept for 55 minutes. Answers `{ sent,
retried, rejected, dead_devices }`.

Secrets: `FCM_PROJECT_ID`, `FCM_SERVICE_ACCOUNT` (the service account's
JSON), `PUSH_DISPATCH_SECRET`. `config.toml` sets `verify_jwt = false` for
it: the secret is the check.

### Setup (by hand)

The app id is `dev.itsezlife.chat` on both platforms (the iOS extension
`dev.itsezlife.chat.NotificationService`, the App Group
`group.dev.itsezlife.chat`).

1. **Firebase project** (console.firebase.google.com): add an Android app
   with package `dev.itsezlife.chat` and download `google-services.json`
   into `example/android/app/`; add an iOS app with bundle id
   `dev.itsezlife.chat` and download `GoogleService-Info.plist` into
   `example/ios/Runner/`. Keep both files out of git.
2. **APNs key** (developer.apple.com → Certificates, Identifiers &
   Profiles → Keys → +, Apple Push Notifications service): download the
   `.p8` (once), note its Key ID and your Team ID. In Firebase: Project
   settings → Cloud Messaging → Apple app configuration → APNs
   Authentication Key → upload it with the two ids. The App IDs
   `dev.itsezlife.chat` (Push Notifications, App Groups) and
   `dev.itsezlife.chat.NotificationService` (App Groups) need the
   capabilities on.
3. **Service account**: Firebase → Project settings → Service accounts →
   Generate new private key. Keep the JSON out of git.
4. **Function secrets** (the dispatch secret is any long random string,
   e.g. `openssl rand -hex 32`):

   ```bash
   supabase secrets set FCM_PROJECT_ID=<firebase project id> PUSH_DISPATCH_SECRET=<secret>
   supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"
   ```

5. **Extensions**: Dashboard → Database → Extensions → enable `pg_net` and
   `pg_cron` (before the next step, so the migration schedules the job).
6. **Vault** (SQL editor), the same secret as step 4:

   ```sql
   select vault.create_secret('https://<project-ref>.supabase.co/functions/v1/push_dispatch', 'push_dispatch_url');
   select vault.create_secret('<secret>', 'push_dispatch_secret');
   ```

7. `supabase db push`
8. `supabase functions deploy push_dispatch --no-verify-jwt`
9. **Drain job**: `select jobname, schedule from cron.job;` lists
   `push_dispatch_drain`. If pg_cron was enabled after step 7, schedule it
   (running it again replaces the job):

   ```sql
   select cron.schedule('push_dispatch_drain', '* * * * *', 'select public.push_kick_due()');
   ```

10. **Check**: `select public.push_kick();` answers a request id; a moment
    later `select status_code, content from net._http_response order by
    created desc limit 1;` shows `200` and `{"sent":…}`. The function's
    logs list refused and retried pushes.

To change the dispatch secret, set it in both places:
`supabase secrets set PUSH_DISPATCH_SECRET=<new>` and `select
vault.update_secret((select id from vault.secrets where name =
'push_dispatch_secret'), '<new>');`.

pgTAP: `tests/database/push_notifications.test.sql`; `tests/local/stub.sql`
stubs pg_net's `net.http_post` and queue, and Vault's `create_secret` and
`decrypted_secrets`, for the local run. Deno:
`functions/push_dispatch/push_dispatch_test.ts`. Not applied to any hosted
project by the change that added it.

## Keys

| Key | Use |
|-----|-----|
| **anon** | Flutter app (`SUPABASE_ANON_KEY`) |
| **service_role** | Migrations, seed scripts, CI only — never ship in the app |

## Security (v1)

Anon RLS is permissive for `chat_id = 1` demo only. Tighten policies or enable Supabase Auth before production.

A signed-in user (role `authenticated`, anonymous sign-ins included) reads
their own `chat_members`, `chat_read_state`, `user_sync_state` and
`user_updates` rows, their own packs, the content library, every user's
profile, and the chats, messages and previews of chats they are in. Nobody
writes the per-user tables or the content library through the API: the seed,
the triggers and the RPCs above do, as security definer
functions. The Edge Functions that take a user id in the body (the chat
functions) still trust it; they run with the service role.

## Message ids

Legacy `assets/comments/` ids are **0-based**; Postgres stores **protocol ids** `legacy_id + 1` (oldest = 1).
