# ADR 053: Account sync

Whatever the app missed while it was in the background, killed, offline or
cut off from the live feed, it catches up on its own when it comes back. One
account-wide **sync engine** keeps the device's copy of the account (the chat
list, the cached messages, read state) equal to the server's. It is driven
by the server's **update log**: one ordered log per user with a gapless
cursor. Each live batch is applied when it fits the cursor, held when it is
past a **gap**, and anything the live feed could not deliver is asked for as
a **difference** from the stored cursor. The engine, its domain and its seams
are pure Dart in `content_model`. A host plugs in any backend behind
`SyncSource` and any storage behind `SyncStore`.

**Status**: Proposed (2026-12-07, account-sync spec ticket S0; decisions
D1–D9 by the maintainer, 2026-12-07)  
**Date**: 2026-12-07  
**Amended**: 2026-12-26 (audio, proposed) — the update log gains **content opened** for a list of message ids, applied in the batch's transaction ([ADR 063](063-audio-in-the-chat.md), [ADR 051](051-local-message-cache.md) amendment); see the amendment at the end  
**Amended**: 2026-12-26 — a summary may carry the user's rights and marks the saved chat; see the amendment at the end  
**Relates to**: [ADR 020](020-package-topology.md) (amended below),
[ADR 023](023-data-layering-and-persistence.md) (amended: two seams),
[ADR 030](030-testing-policy.md) (fakes and contracts of the new seams),
[ADR 048](048-outgoing-messages.md) (the outbox: echoes, delivery marks, the action log),
[ADR 050](050-diagnostics-events.md) (the engine's events),
[ADR 051](051-local-message-cache.md) (amended: the account cache and the catch-up tier)

Spec: `.scratch/sync/spec.md` (tickets S0–S12, decisions D1–D9); research:
`.scratch/sync/telegram-research.md` (the updates state machine, triggers,
chat list, open chat, persistence, per platform, and the master table).
Builds on `.scratch/offline-first/` (O1–O10).

## Context

What existed (2026-12-02): the message cache (ADR 051) and a per-chat
catch-up (`MessageCatchUp`, O8) that asks one request per cached chat, on
launch and on every reconnect, from a server timestamp cursor (the
`changed_at` cursor has a commit-order race: a transaction that commits
late can carry an older timestamp than one already read). The chat list was
a static mock-up. The open backend chat ran its own realtime channel and
re-read its newest id after a resubscribe (`RealtimeReconnectGap`). Nothing
ran on resume. Three places each worked out "what did I miss" for one
consumer.

The reference clients all keep one ordered update log per account with a
gapless cursor (`pts`). Every client checks each update against it, holds
one past a gap for a short wait (Android 1.5 s, iOS 2.0 s, desktop 1 s, web
6 ms; research §1) and then asks `updates.getDifference`. The answer is
empty, complete, a slice (apply, ask again) or too long (reset). Big chats
(channels) have their own log per chat.

The key finding (research §0): **no reference client asks for a difference
because the app came to the foreground.** The MTProto server buffers a
session's updates and replays them over the same session; when it cannot,
it announces `new_session_created`, on which every client asks for a
difference (Android `ConnectionsManager.java:859-861`, iOS
`UpdateMessageService.swift:25-31`, desktop `api_updates.cpp:886-892`, web
`apiUpdatesManager.ts:220-222`). Supabase Realtime has no such session: it
buffers nothing and does not say "you lost updates". So every resubscribe,
and every return from a background where the socket may have died, can
lose updates.

## Decision

### Rules

1. **One ordered log per account, with a gapless cursor.** Every change the
   user must see (a new, edited or deleted message, read inbox and outbox,
   a pin, a folder, a draft, a chat's own changes) carries the cursor it
   moves to (`pts`) and how far it moves it (`ptsCount`). Ephemeral signals
   (typing, online) are not in the log.
2. **The apply rule.** Against the device's cursor `local`, a batch with
   `pts - ptsCount == local` **fits**: apply it and advance. A batch with
   `pts <= local` that does not fit is a **duplicate**: drop it. Anything
   else is past a **gap**: hold it, wait for the missing batches (the
   **gap wait**, 1 s, D3), then ask for the difference from `local`. A batch
   that overlaps the cursor (`pts > local` but starting before it) is a gap
   too: the difference answers it exactly. A batch that moves nothing
   (`ptsCount == 0`, `pts == local`) fits.
3. **The difference** answers `empty` (the new state), `complete` (updates
   and the state), `slice` (updates and an intermediate state: apply, ask
   again) or `tooLong` (the server cannot list them). Too long reloads the
   chat list's first page, runs every cached chat's own catch-up, marks the
   open chat stale and **keeps every row**: nothing the user reads offline
   is wiped (iOS holes, our O8 "too far"; Android's wipe and web's
   clear-all are rejected).
4. **Big chats get their own log later** (a **chat box**: a per-chat
   cursor, the account log only hinting that the chat moved). Not until a
   chat is too big to fan out (S12). O8's per-chat catch-up is its fallback
   form today.
5. **Triggers.** Launch (from the stored state; the cached list shows
   first), every resubscribe of the live feed (the reconnect), a gap wait
   that ends, and **the foreground** (a deliberate deviation from every
   reference client, for the reason in the Context: our live feed has no
   server-side session). A push is a trigger too (D8). No watchdog timer: the
   realtime client's heartbeat turns a dead socket into a link drop, and the
   resubscribe after it is a reconnect. A backend whose feed can die
   silently puts the heartbeat in its adapter, not in the engine. The header
   shows **Updating** while a difference runs.
6. **The cursor is stored with the changes it vouches for.** A store
   writes the rows, the chat summaries and the new state in one
   transaction (iOS's `replayFinalState`). A store without transactions
   writes the changes first and the state last (Android's order, O8's rule),
   so a crash replays from an older cursor and re-applies idempotently.
   Consumers hear only what was committed.
7. **The server's counters win.** A read update carries the unread count
   after it; a delete of the top message carries the new top and counters.
   The client never derives an unread count by arithmetic it cannot verify.
8. **An open chat never jumps** for incoming messages unless the reader is
   at the bottom (then it follows). Scrolled up, the jump-to-bottom button
   shows **the chat's unread count from the server** (D4; iOS, desktop and
   web; Android counts arrivals). The unread divider is placed at open, and
   re-placed on the first arrival while the app is hidden, then scrolled to
   on return if the reader was at the tail (the example's
   `UnreadBoundaryController` already does this).
9. **Read only what is seen.** Read marks advance only while the app is in
   the foreground and the chat is visible.
10. **An unknown chat or a counter the client cannot derive** is fetched
    as that chat's summary (`chatsById`, batched), never invented.
11. **Notifications after a catch-up** only for messages still unread and
    not muted. Read elsewhere and deletes dismiss them (S11).

### Layers

```
host (example)            backend DTOs + adapter, realtime, lifecycle feed, push
  │ implements            ▼
seams (content_model)     SyncSource ── server: state, difference, live batches, chat summaries
                          SyncStore  ── device: sync state + chat summaries + MessageCache, one transaction
  │ used by               ▼
engine (content_model)    SyncEngine ── apply rule, gap wait, difference loop, triggers, phases
  │ feeds                 ▼
consumers                 ChatList (headless, content_model)  → chat list skin (chat_ui)
                          open chat (CachedChatHistory, root)  → viewport, unread boundary
                          outbox (echo, delivery marks)        ConnectionMonitor (Updating)
                          notification sink (later)
```

The engine knows the cursor, the gap rule and the triggers. It knows no
backend, no SQL and no widget. The adapter knows the wire, the store knows
its storage, the chat list knows ordering and counters, and the open chat
knows only which rows changed.

### Domain and seams (`content_model`, `src/sync/`; ticket S2)

| Type | Meaning |
| --- | --- |
| `SyncState` | The device's place in the update log: `pts` and the server's `date` |
| `SyncUpdate` | One change from the log, sealed: `newMessage`, `editMessage`, `deleteMessages`, `readInbox`, `readOutbox`, `chatSummary`, `chatRemoved`, `pinnedOrder`, `draft`, `chatTooLong`, `unknown` |
| `UpdateBatch` | What one live event or one log row carries: updates, `pts`, `ptsCount`, `date`; `placeAfter(local)` is rule 2 (`BatchPlace.fits` / `duplicate` / `gap`) |
| `Difference` | Sealed: `empty`, `complete`, `slice`, `tooLong` |
| `ChatSummary` | What the chat list holds of one chat: title, kind, avatar version, top message, unread / mention / reaction counts, read inbox and outbox marks, marked unread, pinned rank, folder, draft, muted |
| `ChatOrder` | A summary's place in the list, computed once: pinned by rank first, then the latest of the top message's and the draft's date (newest first), then the chat id |
| `ChatListPage` | One page of the server's chat list and the opaque `PageToken` of the next |
| `SyncSource` | The server side: `state()`, `difference(from, limit:)` (the limit is the launch count cutoff: past it the answer is too long), `chats(after:, limit:)`, `chatsById(ids)`, `listen(onBatch:, onResubscribed:)` (the live feed; the returned function stops it). Throws `SyncUnreachable` for transport failures |
| `SyncStore` | The device side: `readState()`, `readChats()` (in order), `apply(SyncApplication)` (one transaction), `reset()` (the account cache dropped), and `messages`, the `MessageCache` over the same storage |
| `SyncApplication` | The engine's resolved write: messages put and deleted per chat, summaries upserted, chats removed, the new state. Its constructor rejects a write that contradicts itself |

Differences from the spec's sketch, decided here:

- `chats` pages by an opaque `PageToken` (the server's cursor, as
  collections do) instead of an `(order date, chat id)` offset. The client
  then never has to sort chat ids exactly as the server does for pages to
  line up.
- `newMessage` and `editMessage` carry the message's `preview` (and
  `newMessage` whether it is `outgoing`). The cached row's body is opaque to
  everything but the host's codec, so the adapter, which has the codec,
  writes the preview the chat list shows.
- `SyncStore.messages` names the `MessageCache` of the same storage, so the
  whole account cache is one object, and `reset()` drops all of it.
- `difference` takes the count cutoff as an optional `limit` (S3): the
  server answers too long past it without listing, as D5 asks of the first
  difference after a launch.

Fakes and contract suites in `testing.dart` (ADR 030): `FakeSyncSource` (a
small in-memory server: an update log with a horizon, slices, the live feed
with deliveries a test can withhold or reorder, a gate, unreachable and
failure switches) and `FakeSyncStore` (over a `FakeMessageCache`, with a
failure switch and the applications it committed); `SyncSourceContract.run`
and `SyncStoreContract.run`.

### The engine (`SyncEngine`, `content_model`; ticket S3)

A phase, sealed and hand-written (the control skill's shape without
`control`, since `content_model` is a leaf): `idle`, `holding(gapAfter)` (the cursor the missing batches follow),
`catchingUp(trigger)`, `paused`, `failed(error)`, exposed as a
`ValueListenable`. `catchingUp` begins a `ConnectionMonitor` catch-up
(Updating) and ends it. The difference runs single-flight; live batches that
arrive during it are held and re-checked against the new cursor after it (as
Android and desktop do; web drops them, which would cost a second
difference). Transport failure keeps the cursor and goes `idle`; the next
trigger retries. A refusal, a malformed answer or a store failure goes
`failed`, and the next trigger retries with capped backoff. Only too long
resets anything.

Its policy, one table test:

| Phase | Trigger | Effect |
| --- | --- | --- |
| idle | batch fits | apply, commit, dispatch |
| idle | duplicate | drop |
| idle | batch past a gap | hold; `holding`; start the gap wait |
| holding | the missing batch arrives, the held ones fit | apply all in order; `idle`; cancel the wait |
| holding | the gap wait ends | `catchingUp(gap)` |
| idle / holding | launched, a state stored | cached list shown first; `catchingUp(launch)` |
| idle | launched, no state | `state()` + the first page; `idle` |
| paused | foreground | `catchingUp(foreground)`, always |
| idle / holding | background | mobile: `paused` after the policy's grace; desktop and web stay |
| any but catchingUp | reconnected | `catchingUp(reconnect)` |
| any | pushed, with a `pts` past `local` | `catchingUp(push)` |
| catchingUp | any trigger | coalesced: one more difference after this one if a batch was held meanwhile |
| catchingUp | empty / complete | apply, commit, release held batches that now fit; `idle` (or `holding`) |
| catchingUp | slice | apply, commit, ask again from the intermediate state |
| catchingUp | too long | the reset path (rule 3); `idle` |
| catchingUp | unreachable | keep the cursor; `idle` |
| catchingUp | refusal, malformed, store failure | keep the cursor; `failed` |

After each commit, consumers hear typed outcomes: the chat list's patches,
each chat's committed changes (upserted and deleted ids, newest id, read
inbox and outbox, too long) to its open source, the client message ids
confirmed to the outbox, and later the notification sink. Diagnostics
(ADR 050): applied, gap held, gap filled, difference, slice, too long,
reset, unreachable, failed; counts and cursors only.

`SyncPolicy` presets `mobile`, `desktop` and `web` (constant values, as `ConnectionGrace`'s; they differ in data only, the background pause): the gap wait (1 s on
every platform, D3), the first difference's count cutoff (D5) and the chat
list page (100).

### The chat list (S5, S7) and the open chat (S6)

`ChatList` is headless and pure Dart (`content_model`): the ordered summaries
as a `ValueListenable`, loaded from `SyncStore.readChats` before any network,
paged by `SyncSource.chats`, patched by the engine, one patch per update kind
(table test). Folders and the archive are filters over it. Its skin (tile,
badges, draft, pinned mark, delivery marks) and a `ChatListController` are in
`chat_ui` from the start (D7).

The open chat takes its chat's committed changes through
`CachedChatHistory.applyUpdates` (the live form of `applyCatchUp`). The open
backend chat's own realtime channel and its reconnect re-read retire: the
engine's batches carry the same facts, in order. A `newMessage` whose client
message id the outbox holds is the echo of a send (the outbox confirms that
row). `readOutbox(maxId)` marks every own message up to it read.

**Amendment (2026-12-07, S6 / S8).** As built:

- `CachedChatHistory.applyUpdates` / `followSync(engine)` (root package):
  a new id past the known end moves the end (the viewport follows only at
  the tail), an edited or deleted loaded row is refetched from the cache the
  engine wrote, too long refetches every loaded chunk with its rows kept.
  Read marks are not the history's. A row the outbox still holds is left to
  it.
- `OutgoingReceipts` (`chat_outbox`) is the outbox's side:
  `matchEcho` answers `none` / `own` / `settled`. Only a **failed** send is
  settled by its echo; one still on its way stays `own`, because the echo
  and the send's answer race and settling first would swap the row the
  user watches (the backend chat's `isPendingSend` rule, made general). The
  others' read point per chat (`readPointOf`, `isRead`) comes from read
  outbox updates and stored summaries, and only moves up.
- The jump-to-bottom counter (D4) shows the smaller of the server's unread
  count and the ids past the reader's baseline: both are upper bounds of
  what is unread (the server's is as of its read mark, which lags the
  device's by the read mark's hold; the ids count own and deleted
  messages), so the smaller is the closer, and a read the server has not
  heard yet still lowers the badge at once.
- Rule 9 is enforced twice: the page-down baseline does not advance while
  the app is hidden (a message that followed at the tail meanwhile stays
  unread), and a read mark is put only while the app is shown and the
  chat's page is on top; on show, the rows on screen count as read.
- Reads elsewhere: a `readInbox` above this device's own newest read mark
  clears the unread boundary; at or below it, it is this device's own mark
  coming back.
- The demo host (S8) runs the engine over an in-process update log
  (`SyncSource$Fake`, written from every change the demo server makes, its
  counters the server's) and the app database's account cache. The log's
  updates last the run and its cursor and read marks outlive it, so a
  device cursor from before the run is answered too long, as a log purged
  up to there would answer. Its live feed is down while the server link
  is, and is lost on purpose by the debug "send while away" (a socket dead
  in the background); coming back, it resubscribes, which is the engine's
  reconnect. The demo connection's acted catch-up is off with sync on: the
  engine's differences show Updating.

**Amendment (2026-12-08, S9).** The backend on the engine, as built:

- `SyncSource$Supabase` (example, `backend/supabase/`) is the
  Supabase `SyncSource`: DTOs decoded by generated, checked code
  (`json_serializable`; a missing field or a wrong type throws, keys added
  later are ignored), one DTO for a log row from `get_difference` and from
  Realtime, a payload union by `kind` whose unknown kinds are
  `SyncUpdate.unknown`, and `BackendAdapter` mapping fields to the
  domain (counters taken as sent; preview, `muted`, avatar version and zero
  unread reactions derived). Calls go through `BackendClient`, one method
  each, which decodes over a `BackendTransport` seam (the session, Edge
  Functions and RPCs as the signed-in user, Realtime inserts); a call's one
  failure is `BackendFailure`, `$Unreachable` (`SyncUnreachable` to the
  engine) or `$Refused`; the contract suite runs over an in-memory backend.
  A count cutoff below 1 (which the server refuses) is answered from
  `get_state`: anything past the cursor is too long.
- The session (`BackendSession`) signs in anonymously and joins once as
  the demo's user 1 (a guest when that user is taken), keeping the user
  id on the device. The live feed waits for it; its subscribe that lands
  after a failed one counts as a resubscribe, since the launch's difference
  may have failed meanwhile.
- The init step "Sync the account" runs the engine over the backend with
  `CHAT_SOURCE=backend`, over the demo log otherwise; "Catch up the message
  cache" is gone: `MessageCatchUp` runs only as the engine's chat-box tier
  (too long), and an open backend chat follows it. The account cache
  remembers whose log filled it (`AccountCacheOwner`: the source and, once
  known, the user) and is dropped once when another log claims it, since
  one cursor cannot serve two logs.
- The open backend chat has no channel of its own: it follows the engine
  (`followSync`), hears reads elsewhere and a history too long from it, and
  puts its read mark through `read_history`. Its sends, edits and deletes
  still use the older chat functions, which take the user id in the body
  with the service role; the app names the joined user there.
- The example's chat list is `chat_ui`'s `ChatListView` over a
  `ChatListController` for both logs, its delivery marks the outbox's clock
  and failed mark while it holds an unsent message of the chat.
- The sync schema version beside the state (Migrations, "Wire") is not
  stored yet: every kind the backend writes is known to this build, so no
  reset is owed. The first build that learns a kind an earlier build
  skipped adds it, as a column of `sync_state` with its drift step.

**Amendment (2026-12-09, [ADR 055](055-chat-list-engine.md)).** The chat
list's `control` controller in `chat_ui` is replaced by the root package's
chat list engine: `ChatListDataSource` (`SyncChatListDataSource` over
`ChatList`), `ChatListController` with typed listeners, the widget-free
`ChatListRow`; `chat_ui` keeps the skin. `ChatTopMessage.preview` is a
`MessagePreview` (kind, count, one line of rich text, thumbs), put in words
by the skin; the account cache stores it as the top message's version 2.

### The account cache (persistence and the disposal group)

The sync state, the chat summaries and the message cache's tables are one
disposable group, the **account cache**, in the host's database (ADR 051's
app-owned database). A failed or missing migration step, the user's "Clear
message cache", or `SyncStore.reset()` drops all three together, and the
next launch has no state and starts from `state()` and the first page. A
cursor never outlives the rows it vouches for. Never in the group: the
outbox's publish journal and the pending action log (ADR 048, O4, O5), the
user's unsent work.

The package that holds these tables, `message_cache_drift`, is renamed
**`account_cache_drift`** (D6): it holds the chat list and the sync state as
well as messages, and every table in it is part of the one disposable group.
The rename is not done here. The ticket that adds the sync tables (S4) does
it, with `MessageCacheMigration` and `MessageCacheDropped` renamed with it
(`AccountCacheMigration`, `AccountCacheDropped`) and the `.drift` file
gaining `sync_state` and `chat_summaries`.

### The backend contract (Supabase; S1)

A host may plug any backend behind `SyncSource`. This is what ours provides.

| Piece | Shape |
| --- | --- |
| Users | Real Supabase users (anonymous sign-in at least, D9); every per-user table behind row-level security, own rows only |
| `chat_members` | Membership and the per-user state of a chat: pinned rank, folder, muted until, draft and its date, marked unread, read inbox and outbox marks, unread count, unread mentions. Replaces `chat_read_state` (kept as a view while old clients read it) |
| `user_sync_state` | `(user_id, pts)`: the per-user counter, moved by `update … set pts = pts + 1 returning pts` inside the writer's transaction. The row lock orders a user's writers, so commit order is cursor order and a rolled-back write leaves no hole (a sequence would do neither; this fixes O8's `changed_at` race) |
| `user_updates` | `(user_id, pts, pts_count, kind, chat_id, message_id, payload, at)`, keyed by `(user_id, pts)`; written for **every member** of the chat (D2), users locked in id order so writers never deadlock |
| Triggers | message insert, edit and delete → `newMessage` / `editMessage` / `deleteMessages` (with the new top and each member's counters) for every member; a read mark → `readInbox` for the reader (with the count still unread), `readOutbox` for the others; a member row → `chatSummary` / `draft` / `pinnedOrder` |
| `get_state` | `{pts, date}` |
| `get_difference` | `{updates, state, slice}` (at most N rows, a slice when more) or `{too_long, state}` |
| `load_dialogs` / `get_peer_dialogs` | The chat list paged by the server's own cursor, and summaries by chat id; `load_chats` retires |
| Unread counts | Kept in `chat_members` by the triggers: incoming, not deleted, above the read mark; mentions likewise. Not `last id − read mark` |
| Realtime | `user_updates` in the publication, filtered to the user |
| Retention | 30 days (D5), then `purge_user_updates` moves the user's horizon; a difference from before the horizon is too long. On the first difference after launch a count cutoff applies too: more than 5000 updates on Wi-Fi, 1000 otherwise, answers too long (Android's `pts_total_limit`, `MessagesController.java:16924-16931`) |
| O8 | `changes_since` stays as the chat-box tier's server side; its cursor moves to a per-chat counter in S12 |

### Migrations

- Supabase: append-only timestamped files, never editing one that may have
  run; deno tests for every new function. Existing users start with
  `user_sync_state` at 0 and an empty log, so their clients have no state
  and start from `get_state`.
- Client: the account cache's tables get stepwise drift steps, snapshots and
  migration tests; a failed or missing step drops the whole group and
  resyncs.
- Wire: an update kind the client does not know (`SyncUpdate.unknown`)
  advances the cursor, is logged and is ignored. A client that learns a new
  kind in an app update may force one reset (the app's sync schema version is
  stored beside the state).

### Decisions (2026-12-07, maintainer)

| # | Decision |
| --- | --- |
| D1 | The engine, its domain and its seams live in `content_model` (`src/sync/`), beside `MessageCatchUp`. No new package. |
| D2 | The server writes each update to every member's log: exact, and one difference catches up every chat. Big chats get their own box later (S12). |
| D3 | One gap wait on every platform: 1 s. |
| D4 | The jump-to-bottom counter is the chat's unread count from the server. |
| D5 | The update log keeps 30 days, plus the count cutoff on the first difference after launch (5000 on Wi-Fi, 1000 otherwise). Past either, the answer is too long. |
| D6 | `message_cache_drift` is renamed `account_cache_drift` (by S4). |
| D7 | The chat list's skin goes into `chat_ui` from the start. |
| D8 | On mobile a push is a sync trigger as well as the resume (S11). |
| D9 | Real Supabase users (anonymous auth at least) and a per-user log behind row-level security. |

## Consequences

- One difference request replaces one catch-up request per cached chat on
  each reconnect. `MessageCatchUp` runs only on the too-long path and, later,
  for big chats.
- Each message write costs one log row per member on the server (D2). That
  is fine for small chats and is why big chats get their own box.
- The app asks for a difference on every foreground. When nothing changed,
  that is one small request.
- A user who clears the message cache also loses the stored chat list and
  cursor; the next launch rebuilds both from the server.
- Unread counts are only as right as the server's triggers. The client stops
  computing them.
- The open backend chat stops listening on its own channel. A chat open
  before the engine is wired (the demo sources) keeps its current behaviour
  until S8.

## Rejected

| Alternative | Why not |
| --- | --- |
| A new `chat_sync` package for the engine (D1) | One more package and edge for code that sits beside `MessageCatchUp` and `ConnectionMonitor` and depends on nothing else |
| Per-chat counters only, with a dialogs feed (D2) | N requests for N chats on every reconnect: today's O8 cost. Kept for big chats only (S12) |
| A gap wait per platform, as the reference (D3) | Supabase delivers in commit order per channel, so a gap is rare and real; one value is simpler to test and to reason about |
| No difference on foreground (the reference clients' behaviour) | Their server replays a session's missed updates; ours buffers nothing, so a background socket death would lose updates until the next reconnect |
| A watchdog timer in the engine | No reference client polls; the realtime heartbeat already reports a dead link, and the resubscribe after it is a reconnect |
| Wiping the cache on too long (Android) or clearing everything (web) | The user loses what they could read offline; rows kept and revalidated on view (iOS) cost nothing extra here (ADR 051's refresh-on-serve) |
| Dropping live batches during a difference (web) | A dropped batch costs a second difference |
| A timestamp cursor (O8's `changed_at`) for the account log | Commit order is not timestamp order; a late commit with an early time is skipped. The per-user row lock gives a gapless cursor in commit order |
| A database sequence for `pts` | Not gapless (a rollback burns a value, which reads as a gap forever) and not in commit order |
| Paging the chat list by `(date, chat id)` on the client | Pages line up only if client and server sort chat ids the same way; an opaque server cursor needs no agreement |
| Keeping `message_cache_drift`'s name (D6) | It would hold the chat list and the sync state under a name that says messages |
| The chat list skin in the example until a second host (D7) | The maintainer's direction (ADR 020 rule 14): chat UI lands in `chat_ui` |

## Package topology

[ADR 020](020-package-topology.md) is amended (2026-12-07): `content_model`
gains the sync domain, its seams, the engine and the headless chat list,
with no edge change. `message_cache_drift`, renamed `account_cache_drift` by
S4, holds the sync tables. `chat_ui` gains the chat list skin under rule 14.
[ADR 051](051-local-message-cache.md) and
[ADR 023](023-data-layering-and-persistence.md) are amended with it.

## Amendment (2026-12-09): connecting from the transport's evidence

A device can report a network that carries nothing: a captive portal, mobile
data run out, an access point with no uplink. The status read online there,
because the demo's server link followed the device's network and the
backend's only link was the live feed, whose heartbeat takes tens of seconds
to notice. The reference clients read "connecting" from the transport alone:
the device's flag only decides "waiting for network", and a request that gets
nothing back within its wait drops the connection, which is retried with a
backoff (research: `.scratch/offline-first/telegram-research.md`, section 0
and B; the desktop session's receive timeout of 4 s doubling to 64 s and its
reconnect backoff, the web's check period up to 15 s).

- `content_model` gains `TransportLink` (with `LinkProbePolicy`), a
  `ConnectionMonitor` link its owner feeds with each request's outcome:
  answered (any answer, an error status included) or unanswered. One
  unanswered request takes it down; while down, and only while the device
  has a network, the owner's probe runs after 1 s, doubling to 16 s. The
  network going takes it down and stops probing; the network coming back
  probes at once (its last answer predates the change). The monitor's table
  and the platform grace are unchanged.
- The backend's calls go through `BackendTransport$Observed`, which feeds the
  backend's `TransportLink`; `BackendFailure$Unreachable.answered` (a 5xx, a
  transient slug, a database error) counts as reached. The probe is Auth's
  health endpoint with the publishable key. The live feed keeps its own
  link.
- The demo server's link is a `TransportLink` whose probe is the acted
  handshake. A second debug switch, "Silence the server", keeps the device's
  network and stops the server answering (connecting); the network cut keeps
  meaning no network (waiting for network).

| Device network | Transport evidence | Time | Status |
| --- | --- | --- | --- |
| none | any | any | waiting for network; no probe |
| up | the last request answered | any | online (or updating) |
| up | a request unanswered | from then | connecting; probes at 1, 3, 7, 15, 31 s, then every 16 s |
| up | a probe or a request answered | then | online (updating while a catch-up runs) |
| back after none | none yet | at once | connecting; a probe at once |

The rejected "watchdog timer in the engine" stands: the engine still does not
poll. The probe belongs to the link, runs only while the link is down and the
device has a network, and stops at the first answer.

## Amendment (2026-12-10): a chat reads what was on screen

On a device a chat on account sync was read whole as it opened, its new
messages below the fold too. The chat opened with no read mark (only the
backend's chat asked its server for one), so the page-down seeded its
baseline with the newest message, and the screen sent that baseline as the
read mark. The reference reads only rows on screen: in
`ChatActivity.updateMessagesVisiblePart` the max id among unread incoming
rows inside the list's clip (`ChatActivity.java:16609-16656`,
`:16681`, `:16872-16892`), only `!firstLoading && !paused &&
!inPreviewMode` (`:17218`).

| Item | Before | Now |
| --- | --- | --- |
| The mark a chat opens at | the backend's call only | the account's (`ChatSummary.readInboxMaxId`, with a read of this device not confirmed yet over it), mapped to the chat's rows; the backend's call first for its chat |
| The baseline the chat opens with | sent as a read mark | never sent: only a move past it (rows seen) is a read |
| A chat whose mark is unknown | read whole | reads nothing it has not shown |
| The read gate opening (expand, the app shown) | reads up to the baseline | reads the rows on screen as an open does |

## Amendment (2026-12-11): typing and online (S10)

S10 ("typing and online") is decided in [ADR 057](057-presence.md), not
here. What it changes of this ADR:

| Item | Before | Now |
| --- | --- | --- |
| Ephemeral signals (rule 1) | "not in the log", no home | `Presence` (`content_model`, `src/presence/`) over its own seam `PresenceSource`; never in the update log, the account cache or the sync engine |
| `ChatSummary` | no user for a direct chat | `peer` (`UserId?`): the other member of a direct chat, stored in `chat_summaries.peer_user_id` (nullable; an old row reads null, the next page fills it) |
| The sync engine | | unchanged: the host tells presence of each committed incoming message (`Presence.heardMessage`), the engine does not know presence |
| Resubscribe | the log's difference | presence also asks every watched status again (Realtime replays nothing, the same reason as rule 5) |

## Amendment (2026-12-11): notifications (S11)

S11 ("notifications") is decided in [ADR 058](058-message-notifications.md).
What it changes of this ADR:

| Item | Before | Now |
| --- | --- | --- |
| Rule 11 (notifications after a catch-up) | a rule, no home | `MessageNotifications` (`content_model`, `src/notifications/`) follows `followCommits`; a commit heard while the engine catches up posts its notices without an alert; reads (here or elsewhere), deletes, mutes and removals take them away |
| Update kinds | | `notify_settings` (`SyncUpdate.notifySettings(AccountNotifySettings)`): the account's per-kind notification settings, whole; the engine and the chat list ignore it, the host's settings store follows it; an older client skips it as unknown and still moves its cursor |
| D8 (a push is a sync trigger) | `pushed(pts)` | a running app's push goes through `MessageNotifications.pushed`, which only calls `engine.pushed(pts)` (an unreadable one: `pushed()`); the sync shows what the push said, by the same key |
| The sync engine | | unchanged: it does not know notifications |

## Amendment (2026-12-26, audio, proposed): content opened

A message's "listened" or "viewed" state is one flag, **content opened**
([ADR 063](063-audio-in-the-chat.md)), and it rides the log that already
carries read state, so every device of the account agrees and the sender sees
it on their own message.

| Item | Before | Now |
| --- | --- | --- |
| Update kinds | | content opened: a chat and a list of message ids. It moves the cursor like any update |
| The engine | | resolves it into the `SyncApplication`: those ids marked in the same transaction as the rest of the batch. It touches no summary: counters, the top message and read marks do not move |
| An id the cache does not hold | | skipped: the flag arrives with the row when its span is fetched (the cache answers only for complete spans, [ADR 051](051-local-message-cache.md)) |
| An older client | | skips the kind as `SyncUpdate.unknown` and still moves its cursor (Migrations, "Wire"); the flag reaches it with the next refresh of the span |
| The account cache | | `cached_messages` gains the column ([ADR 051](051-local-message-cache.md) amendment); `SyncStore.apply` writes it |
| The other direction | | a local play is reported through the content opened report seam of `content_model`, which the host sends in batches and retries offline. The engine does not send it and does not wait for its echo |

The mention-read rule of the reference (playing a voice clears its mention) is
out: it is the chat's read state, behind a host seam
([ADR 063](063-audio-in-the-chat.md)).

Fakes and contracts: `FakeSyncSource` can log the update; `FakeSyncStore`
records the opened ids of an application; `SyncStoreContract` gains "an
application's opened ids are marked with the rest, or not at all".

### What it changes above

| Where | Before | Now |
| --- | --- | --- |
| Rule 1 | "Every change the user must see (a new, edited or deleted message, read inbox and outbox, a pin, a folder, a draft, a chat's own changes)" | also a message's content opened |
| `SyncUpdate` | sealed: `newMessage`, `editMessage`, `deleteMessages`, `readInbox`, `readOutbox`, `chatSummary`, `chatRemoved`, `pinnedOrder`, `draft`, `chatTooLong`, `unknown` (and since then `notifySettings`, `messageReactions` and `filters`) | gains content opened for a chat and a list of message ids |
| `SyncApplication` | "messages put and deleted per chat, summaries upserted, chats removed, the new state" | gains the message ids marked content opened per chat |

### The backend contract (ours)

A host may plug any backend behind `SyncSource`. Ours gains:

| Piece | Shape |
| --- | --- |
| The flag | kept by the server per message or per member, by the open point below |
| The report | one function taking a chat and message ids; it sets the flag and appends the update inside the writer's transaction, as every writer does |
| Deno tests | for the new function, as for every new one |

### Consequences

- `content_model` (`src/sync/`): the update variant, the application's
  field, the engine's case, the fakes and both contract suites.
- A client that learns the kind in an app update need not force a reset:
  rows it skipped are corrected by the span's refresh.

### Open

- Who the update is written for. The audio map fixes only "the sender sees
  it on their own message" and that the opener's other devices agree. Decision
  D2 writes every update for every member of the chat; whether content
  opened in a group goes to every member or only to the opener and the
  sender is not stated by a ticket. Decided at the issue that builds the
  backend's side.
- Whether the update carries the ids as a list in one log row or one row
  per message (`user_updates` has one `message_id` column and a payload).
- How an open chat's rows and a playing queue learn of an applied update.
  Settled: both follow the chat (`SyncEngine.followChat`), whose
  `SyncChatChanges.opened` names the ids, apart from edits, as `reacted`
  does. The chat's source refetches the loaded rows among them from the
  cache (`CachedChatHistory.applyUpdates`); a queue reads the ids. A play on
  this device is told the same way (`SyncEngine.openedHere`), so neither has
  a second path.

## Amendment (2026-12-26): the user's rights and the saved chat in a summary

A chat list needs to know what the user may do in a chat without asking (a row
that takes dropped files), and an open chat must hear at once that a right was
taken away. The log already tells a chat again when it changes, so the
summary is where both are told.

| Item | Before | Now |
| --- | --- | --- |
| `ChatSummary.rights` | none; rights were asked of the server per chat | `EncodedChatRights?`, the host's text of them, opaque to the packages (rights are not content identity, [ADR 049](049-chat-capabilities.md)). Null: this server tells them another way |
| `ChatSummary.saved` | none; the host named the saved chat by id | whether the chat is the user's own saved one |
| `chat_summaries` | | `saved` and `rights`, added at the table's end by a step of the host's schema; a failed step drops the group, as any other |
| Update kinds | | unchanged: other rights are the chat's `chatSummary` again |
| Removal from a chat | `chatRemoved` | the same, and what an open chat reads it as: a chat that was in the list and left it is one the user is no longer in, until it is back |
| Whose a draft is | the account's for chats the host shipped, the device's for the rest | the account's for every chat of the list |

**Rejected.** Typed rights in `content_model`: the package would take an edge
to `chat_capabilities` or repeat its reasons. An update kind of its own for
rights: a client that does not know it would keep the old ones, while a
summary replaces the row whole.
