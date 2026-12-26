# ADR 051: The local message cache

A chat already read opens and scrolls without a connection, and after a
restart. The device keeps a **message cache**: rows by chat and message id,
plus the id spans known **complete** (written whole from the server; every
other id is a hole). A source answers a complete span from the cache at once
and refreshes it from the server behind. The cache is **disposable**: it
holds only what the server has, and a schema it cannot migrate is dropped and
filled again.

**Status**: Proposed (2026-12-01, offline-first spec ticket O7; the
migration rules were decided by the maintainer the same day)  
**Date**: 2026-12-01  
**Amended**: 2026-12-07 — the cache's tables join the **account cache** with the sync state and the chat summaries, and the catch-up becomes the chat-box tier ([ADR 053](053-account-sync.md)); see the amendment at the end  
**Amended**: 2026-12-26 (audio, proposed) — a cached message carries **content opened**; the account cache's message table gains the column in one migration step ([ADR 063](063-audio-in-the-chat.md), [ADR 053](053-account-sync.md) amendment); see the amendment at the end  
**Relates to**: [ADR 001](001-message-id-scheme.md) / [ADR 002](002-position-model.md)
(sequential ids per chat, full-chunk fetches, absent marking),
[ADR 020](020-package-topology.md) (amended below: `message_cache_drift`),
[ADR 023](023-data-layering-and-persistence.md) (seams in `content_model`, adapters in their own package),
[ADR 048](048-outgoing-messages.md) (the outbox's journal and the provisional tail),
[ADR 050](050-diagnostics-events.md) (diagnostics events)

Spec: `.scratch/offline-first/spec.md` (O7, "O7 migrations"); research:
`.scratch/offline-first/telegram-research.md` section C.

## Context

The viewport pages by full chunks through `fetchRange(fromId, toId)` and
marks an id missing from a fetched chunk absent. Every source read the
network on every fetch, so a chat showed nothing offline, and after a restart
nothing until the server answered.

The reference clients differ. Android keeps one SQLite database of messages
(the serialized message as a blob beside a few query columns) and a table of
**holes**, the id ranges it does not hold; it reads the database first and
asks the server when the window touches a hole, and a server page closes the
hole it covers (`MessagesStorage` `messages_v2` / `messages_holes`,
`putMessages` → `closeHolesInTable`). iOS keeps messages in Postbox with
holes per peer, fills a hole when a view reaches it, and when it cannot
replay what it missed it **validates the visible rows** by a hash of the
history and deletes ids the server no longer has
(`HistoryViewStateValidation`). iOS also **drops the database** when no
upgrade path exists (`Postbox.swift`, `Upgrades.swift`). Desktop keeps no
message database; web keeps the dialog list only.

Our backend has no update sequence to replay (Supabase realtime is best
effort), ids are sequential per chat, and chunks are the fetch unit, so a
span of chunks is the natural unit of "known".

## Decision

### The seam (`content_model`)

`MessageCache`, a pure-Dart seam with a fake and a contract suite, as every
data seam ([ADR 023](023-data-layering-and-persistence.md)):

| Member | Meaning |
| --- | --- |
| `read(chat, fromId, toId)` | the live rows of the span and whether it is `complete` |
| `write(chat, fromId, toId, rows)` | the server's answer for the span, in one step: rows stored, every other row of the span a tombstone, the span complete |
| `put(chat, rows)` / `delete(chat, ids)` | a row upserted / tombstoned without changing which spans are complete |
| `readBounds` / `writeBounds` | the chat's known span (oldest, newest, reached ends) for a launch without a connection |
| `clearChat` / `clear` | drop one chat / everything |

A row (`CachedMessage`) has the few fields the cache could query by (id,
sender, created and updated time; chat and the tombstone flag are the
store's) and a **body**: the host's encoding of the rest, versioned by the
host's codec. A model change goes through the codec; a body it cannot read
sends its span back to the server.

Holes are kept inverted, as complete spans: the cache answers only for a span
inside one, so there is no hole arithmetic below the chunk.

### The drift implementation (`message_cache_drift`)

*Renamed `account_cache_drift` (2026-12-07, ADR 053 ticket S4); see the
account cache amendment at the end. The names below are the ones of their
time.*

Three SQLite tables (`cached_messages`, `complete_spans` kept disjoint by
merging on write, `chat_bounds`), times in microseconds. drift's
`schemaVersion` with stepwise `onUpgrade` from the generated step helpers,
schema snapshots and migration tests from version 1 (`drift_dev
make-migrations`). Version 2 adds the `(chat_id, updated_at)` index the
catch-up reads by. **A database no step leads from (a downgrade, a removed
step) or a step that fails is dropped and made anew**; the host is told
(`MessageCacheDropped`). The package is pure Dart: the host opens the
executor (a file on a background isolate on native platforms; drift's
WebAssembly build on the web).

### Cache first, then refresh (`chat_scroll_view`, `CachedChatHistory`)

*Amendment 2026-12-02: the mixin moved from `chat_ui` to the root package, beside `ChatDataSource`. It is headless data-source behaviour, not UI; its behaviour is unchanged.*

A mixin on `ChatDataSource`: the source implements `fetchFromServer`, and
`fetchRange` becomes:

| The cache holds the span | `fetchRange` |
| --- | --- |
| complete, and every row decodes | the cache's rows at once; then a **refresh**: the server's span, compared with what was served |
| otherwise (a hole, a body that does not decode, the cache failing) | the server's answer, written back with `write`; a server failure fails the fetch as before |

A refresh that finds the server's span different writes it (tombstoning the
ids it lacks) and marks the span's loaded chunks stale with the new
`ChatDataSource.invalidateRange`. Their refetch is answered from the now
fresh cache and needs no second refresh. The change reaches the screen
through the viewport's own fetch path, so a deleted id goes absent, the
provisional tail is respected, and nothing new is invented for edits. The
viewport's `invalidate` on open, and any later `invalidate` (a reconnect, a
catch-up), therefore still freshen what is shown: each refetched span is
served from the cache and refreshed.

What the cache holds is only the server's: a provisional row (the outbox's,
`identityOf`) or a held row is never written. The mixin follows the chat's
own changes through the mutation listener: a confirmed row inserted, updated
or inserted by the tail move is `put`, a confirmed row removed is a
tombstone. A silent upsert (a realtime message) is written by
`rememberMessages`. The known span is kept on every boundary change and
seeded by `restoreBoundsFromCache` for a launch that cannot reach the server.
A cache that fails is reported (`CachedChatHistoryOp.cacheFailed`) and never
fails a fetch.

### Not in the cache

The outbox's publish journal and the pending action log
([ADR 048](048-outgoing-messages.md), O4, O5) hold the user's unsent actions.
They stay in their own versioned journals with strict codecs and are never
dropped; the cache may be.

### The example

The backend chat mixes in `CachedChatHistory` with a versioned JSON codec of
its messages (`ChatMessageCacheCodec`). Its connect falls back to the cached
known span when `load_chat` cannot be reached, or has not answered within the
open's deadline (the chat opens from the cache at once, online too, and the
late answer is read as a reconnect's), and counts its first realtime
subscribe as a reconnect (newest id read again, every loaded span refreshed).
A chat opened so does not wait for its read mark either: it opens at its
saved reading position.
Its open window (the warm of the rows a chat opens at) reads the cache. The
read mark, offline, is none: the saved reading position still opens the
chat. The cache is a SQLite file in the app's cache folder; the chat list's
"Clear message cache" action clears it.

## Consequences

- A chat read before opens offline at its saved reading position with its
  last rows; a span never read fails offline as before (retry on reconnect).
- A request that spans a hole and a complete chunk goes to the server whole:
  offline, the complete chunk beside a hole is not shown until the hole is
  read. Answering part of a request would mark the hole's ids absent.
- A refresh costs one server read per span served from the cache. The cache
  replaces no fetch; it puts the cached answer before it.
- A confirmed message the user edits is written as edited at once. A pending
  edit (O4) that the server later refuses is reverted through
  `updateMessage`, which writes the confirmed text back.
- The web opens no cache until the app ships drift's WebAssembly files; it
  reads every chat from the server as before.
- A message with media is not cached by the example's codec (no stored form
  of a media item yet); a span holding one stays the server's.

## Seam for the catch-up (O8)

O8 adds a per-chat change cursor and server tombstones. It writes what it
learns with `put` and `delete` (inserts, edits and tombstones outside a
chunk fetch), keeps its cursor beside the bounds, reads by the
`updated_at` index, and then calls `invalidate` (or `invalidateRange` for
the spans it touched) so the shown spans are served again. A gap too large to
replay marks spans stale instead of wiping: the mixin's refresh-on-serve
already revalidates every span shown.

## Rejected

| Alternative | Why not |
| --- | --- |
| A table of holes (what is missing) | The complete spans are the same fact inverted, and a read asks the one question the cache answers: "is this span complete?" |
| Applying a refresh's changes as mutations (`updateMessages`, `removeMessages`) | A second path beside the fetch for the provisional tail, absent marking and held rows; the refetch from the fresh cache gives the same result through the path that already handles them |
| One column per message field | Every model change becomes a schema migration of a cache that is thrown away on failure anyway |
| The outbox's rows in the cache | A migration may drop the cache; unsent actions must never be dropped |
| Serving a complete span with no refresh for a while (a freshness window) | The viewport's `invalidate` on open would no longer freshen the window |
| The caching layer as a decorator `ChatDataSource` | A data source owns chunks and boundaries; two of them would hold two copies of the chat's state |

## Package topology

`message_cache_drift` joins the graph ([ADR 020](020-package-topology.md),
amendment of 2026-12-01): `content_model` and `drift` only, nothing in the
workspace depends on it but the example.

## Amendment (2026-12-01, proposed): media, the web, the catch-up

Spec tickets O7b, O7c and O8 (`.scratch/offline-first/spec.md`); research
section C (C.1 Android's `getDifference` / `channelDifferenceTooLong`, C.3
iOS's `differenceTooLong` holes and `HistoryViewStateValidation`).

### Media messages (O7b)

`content_model` gains `MediaItemCodec`: a media item and its descriptor
as a JSON-ready map (id, kind, spoiler, key, kinds, size, byte size,
duration, thumbnail, the small preview as base64 or an outline, names,
pack, MIME type), unversioned on its own: the record that embeds it is
versioned. The example's body format moves to version 2 with a `media`
list; version 1 rows (no media) are still read, so a cache written before
needs no migration. A span holding an album is now served offline.

### The web (O7c)

The example ships drift's `sqlite3.wasm` (sqlite3 3.5.2) and
`drift_worker.js` (drift 2.34.0) under `web/vendor/drift/`, fetched by
`tool/fetch_drift_web_assets.sh` with pinned versions and checksums. A
test fails when a file is missing, differs from its pin, or its pin leaves
the lock file; at runtime a browser that cannot load them, or keeps the
database only in memory, logs why and reads every chat from the server.
The "web opens no cache" consequence above no longer holds.

### The catch-up (O8)

The reference clients replay what they missed from an update sequence
(`getDifference`); when the gap is too long, iOS marks the history a hole
and keeps its rows, revalidating the visible ones (Android's per-channel
path wipes the chat instead, Desktop only logs it). Our backend has no
update sequence, so it keeps a **change cursor** per chat instead:

| Part | Decision |
| --- | --- |
| Server | `messages.changed_at` (set by a trigger on every insert and update, `edit_message`'s included), `message_tombstones` (a trigger on delete; a row flagged `DELETED` counts as a delete), `changes_since(chat, cursor)` answering each message's latest change since `(changed_at, id)`, oldest first, or **too far** with the chat's present cursor (no cursor; one from before the tombstone purge horizon; more than 500 changes) |
| Seam | `MessageCache.readCursor` / `writeCursor` (opaque) and `readChats`; drift schema **version 3** adds `catch_up_cursors`, a table of its own beside `chat_bounds` (the bounds are rewritten on every boundary change of an open chat; the cursor only by a catch-up) |
| Engine | `MessageCatchUp` (`content_model`): per chat, ask, `put` / `delete` each message's last change, then write the cursor (rows first: a run cut short repeats harmlessly); runs one at a time; open chats `follow` their chat |
| Window | `CachedChatHistory.applyCatchUp` / `followCatchUp` (`chat_scroll_view`) |
| Trigger | the example's `DemoConnection.addCatchUp`: at launch online and on each reconnect, a `ConnectionMonitor` catch-up begun before the server link reports up (Updating), ended when the run ends; the acted catch-up stays for the demo sources |

Outcomes, one policy (the engine's table, table-tested):

| The server answers | The cache | The cursor | The loaded window |
| --- | --- | --- | --- |
| changes | each message's last change stored or tombstoned | the answer's | the chunks holding a changed id refetched from the cache, with no refresh; a newer id at the chat's end moves it |
| no changes | untouched | the answer's | untouched |
| too far | rows kept | the server's present one | every loaded chunk refetched: served from the cache and refreshed as shown |
| not reached (offline mid-catch-up) | untouched | kept | untouched; the chats after it are not asked; the next reconnect runs again |
| a refusal or server error, or the cache failing | what was written stays | kept | untouched; the next reconnect runs again |

"Too far" needs no stale mark in the cache: every span served from the
cache is refreshed from the server when shown (the refresh-on-serve
above), which is exactly iOS's "revalidate on view", and the rows stay
readable offline meanwhile. A chat first cached during a session has no
cursor until the next catch-up, whose first answer is too far. The
client's `(chat_id, updated_at)` index (version 2) is not what the
catch-up reads by: the server orders the changes, and the device keeps
only its cursor.

Rejected: `updated_at` as the cursor (a client sets it; `changed_at` is the
server's own clock and does not change what the app shows as edited);
wiping a chat on too far (Android's per-channel path) — offline reading
would lose the chat; a cursor age as "too far" (an idle chat would be too
far forever) — the purge horizon is what makes a delete unknowable; a
column in `chat_bounds` (its non-null reach flags would make a bounds row
appear for a chat that only has a cursor).

## Amendment (2026-12-01): the app-owned database

The cache's tables move into the host's own database, which the example
owns (`example/lib/src/common/storage/`), shaped after a reference app the
maintainer chose (an SQL-first drift database with a key-value table and an
app migrator).

### Layout

| Part | Decision |
| --- | --- |
| DDL | The package ships its tables as SQL: `package:message_cache_drift/message_cache.drift` (`cached_messages`, the `(chat_id, updated_at)` index, `complete_spans`, `chat_bounds`, `catch_up_cursors`), all `STRICT`, with `CHECK`s on the keys and flags. No `updated_at` trigger: `updated_at` is the server's change time, written as received |
| Generation | drift_dev in **modular** mode in the package and in the host: the host's `@DriftDatabase(include: {'package:message_cache_drift/message_cache.drift', ...})` imports the table classes the package generated instead of generating a second copy |
| Cache | `DriftMessageCache(GeneratedDatabase)`: any database that includes the file; it reads its tables through a `@DriftAccessor` (`resultSet` by name). The host opens, migrates and closes the database; the cache owns nothing. `trim(maxMessages:)` clears whole chats, least recently changed first |
| Extension point | A host adds its own tables, columns-by-join and indexes in the same database, e.g. an extra per message keyed by (`chat_id`, `id`) in a `.drift` file of its own. The cache never reads, clears or drops them, so they survive a dropped cache (a host's table that must follow the cache's rows keys them and clears with them itself) |
| Example | One database (`Database`): `kv` (`ddl/kv.drift`, `STRICT`, a `meta_updated_at` trigger) with a key-value mixin read synchronously after `refresh()`, plus the cache's tables. `Database.lazy` / `.memory` / `.connect`; `$createQueryExecutor` in `platform/database{,_vm,_js}.dart` (a background isolate on native, `closeExistingInstances` for a debug hot restart, `WasmDatabase.open` over the vendored files on the web, the missing browser features logged); closed on `AppLifecycleState.detached` |
| Where | The platform's application support folder: kept across launches (a cache folder may be purged, and the database now holds the app's own values), not shown to the user as documents are. In memory under tests and with `DISK_CACHE=false`, where the cache lasts the launch |

### Versioning

The database keeps drift's `schemaVersion` with stepwise `onUpgrade`
(`database.steps.dart`, snapshots under `example/drift_schemas/app/`, the
migration test over every version pair). It is a new lineage at version 1:
the old standalone `messages.sqlite` (schema 3) is not migrated but
deleted on the first launch of the new layout, by the app migrator; the
cache refills from the server.

The disposable rule is narrowed to the cache's tables:

| A migration step | Fails | Outcome |
| --- | --- | --- |
| of the app's own tables | yes | the open fails ("Connect to database"): the data is not the server's |
| of the cache's tables, run in `MessageCacheMigration.step` (a savepoint) | yes | held; after the steps `finish` drops the cache's tables and makes them at the current schema; `MessageCacheDropped` is told |
| of the cache's tables | missing (`MessageCacheMigration.rebuild`) | the same drop, told without an error |
| any | the database is newer than the build (a downgrade) | the open fails: no step leads back, and the app's tables are not dropped to make one |

### Startup

The example's steps, after the diagnostics journal: **Connect to database**
(open, migrate, read the key-value values, make the cache), **Shrink
database** (the cache trimmed to 20,000 messages; `VACUUM` at most weekly,
its time in the key-value table), **Migrate app from previous version**
(`AppMigrator`, keyed by the app version in the key-value table, separate
from schema migrations: the first launch deletes the legacy cache file),
then the rest as before; "Open the message cache" is gone, and the
catch-up runs over the same cache. The cache is never null.

### Consequences

- The web app needs the vendored drift files to start at all, where it
  used to read every chat from the server without them; their pin test is
  what guards that.
- The cache is in memory, not absent, under tests and `DISK_CACHE=false`.
- A downgrade across a schema change fails the start until the app's data
  is cleared.

Rejected: the package keeping a database of its own (a host's extras per
message would live in a second file, with no join and two migrations);
non-modular generation (each database generates its own table classes,
which the package's queries cannot read through); dropping the whole
database on a failed migration (the key-value values are the app's); a
version of the cache's tables of its own inside the host's database (a
second version beside drift's, for tables the host already versions).

## Amendment (2026-12-07): the account cache and the catch-up tier

[ADR 053](053-account-sync.md) (account sync) changes two things here.

- **The disposal group widens.** The cache's tables, the sync state and the
  chat summaries are one disposable group, the **account cache**. A failed
  or missing step of any of them, "Clear message cache", or
  `SyncStore.reset()` drops all three, so a sync cursor never outlives the
  rows it vouches for. The outbox's journals stay outside it. The package is
  renamed `account_cache_drift` by the ticket that adds the sync tables
  (S4), with `MessageCacheMigration` / `MessageCacheDropped` renamed to
  match.
- **Landed (S4, 2026-12-07).** `packages/account_cache_drift` ships
  `account_cache.drift` (the message tables unchanged, plus `sync_state`,
  one row, and `chat_summaries`, the top message and the draft as versioned
  JSON), `DriftSyncStore` (one transaction per apply; `reset` empties the
  group; `messages` is its `DriftMessageCache`), and
  `AccountCacheMigration` / `AccountCacheDropped`, whose drop takes the
  whole group. The example's database moved to schema 2, whose step makes
  the two sync tables inside `AccountCacheMigration.step`; "Clear message
  cache" resets the whole group; "Shrink database" still trims only the
  messages (the chat list and the state are small, and a chat cleared there
  keeps its row in the list).
- **The catch-up becomes the chat-box tier.** `MessageCatchUp` no longer
  runs for every cached chat on every reconnect: one account difference
  covers them. It runs for every cached chat when the account log answers
  too long, and later for a big chat with its own box (S12). Its cursor
  table and `changes_since` stay. The open chat's own realtime channel and
  its reconnect re-read retire when the engine is wired (S9).

## Amendment (2026-12-25, proposed): one history for every server

- **One source.** The example's chats open through one `ChatHistory` over
  the account's `ChatHistoryRemote` and the message cache, whichever server
  the account is on. The in-process server's bundled messages are what its
  chats start with, so those chats open from the cache first too.
- **Rows the device numbers.** Where the outbox numbers the sent messages
  itself (`OutboxNumbering.local`), an id past the last message the server
  shares means one thing in the log's rows and another in the chat. The
  history then reads and writes the cache up to that message only, and
  serves the rows past it from those the outbox placed. Where the server
  numbers them the whole cache is the chat's.
- **Reads beside the viewport's.** A search or a media list takes a span the
  cache holds whole (`cachedSpan`) and hands the server's answer back to it
  otherwise (`rememberSpan`; `askSpan` since 2026-12-26, which asks too, so
  that a change made meanwhile wins over the answer).

## Amendment (2026-12-26, audio, proposed): content opened

A message can be **content opened**: its media was played or viewed
([ADR 063](063-audio-in-the-chat.md)). The flag arrives three ways, and the
cache holds it outside the body so that all three can write it:

| Writer | How |
| --- | --- |
| The server's span | `write(chat, fromId, toId, rows)`: each row carries the flag as the wire gave it |
| Account sync | The content opened update for a list of message ids, applied with the rest of the batch in the store's one transaction ([ADR 053](053-account-sync.md) amendment). The engine has no codec for the body, so the flag cannot live in it |
| A local play | Set at once, where the platform's policy says so (the listened policy, V-24), then reported through the content opened report seam of `content_model` |

| Area | Decision |
| --- | --- |
| `CachedMessage` | Gains the field. `read` returns it; `write` and `put` store it |
| The table | `cached_messages` gains the column. A tombstone keeps no meaning for it |
| Migration | One step of the account cache's tables, run in `AccountCacheMigration.step` with its snapshot and migration test. A failed or missing step drops the whole group and the cache refills, as for every step of the group. The host's database moves one schema version |
| Readers | The row's listened dot, a queue's "unlistened only" rule and a view-once item's "already played", all through the host's mapping of the cached row |
| Fake and contract | `FakeMessageCache` and `MessageCacheContract` gain the field: it survives `write`, `put` and a restart, and a row is not otherwise changed by setting it |

The cache stays disposable. A dropped cache loses nothing the server does
not hold: the flag comes back with each span, and an opened id the report
had not yet sent is the report seam's to keep, not the cache's.

In *The seam*, a row gains this field beside those the cache can query by, as
it gained the message's reactions ([ADR 061](061-message-reactions.md)); in
the drift implementation `cached_messages` gains one column. "One column per
message field" stays rejected: this is one flag the store must change without
the host's codec.

### Consequences

- `content_model`: `CachedMessage`, the fake and the contract suite change.
- `account_cache_drift`: the column, the step, a schema snapshot, a
  migration test. The example's database gains one version.
- A host's row codec does not change for the flag; its mapping reads the
  field beside the body.

### Open

- The column's value for rows written before the step. Taken: not opened,
  until the span's next refresh writes the server's value.
- How a local play writes the flag. Settled: `SyncStore.markOpened(chat,
  ids)`, by id and without reading the rows, reached through
  `SyncEngine.openedHere`, which also tells the open chat. Not a `put`: a row
  read and put back would undo a write of account sync in between. Not a
  member of `MessageCache`: only the account store marks, and `put` and
  `write` already carry the field. A span or an edit the server sent before
  it knew of the play still writes its older flag, until the update comes.
- Whether the refresh's comparison of a served span with the server's
  (`CachedChatHistory`) counts a changed flag as a changed row. Taken: yes,
  the row is what was served.

## Amendment (2026-12-26, proposed): deletes, arrivals and answers on their way

- **A deleted row is removed, by `removeMessages`.** A refetch writes the rows
  it is answered and leaves the others in place, so a row deleted on the
  server stayed on the screen until its chunk was evicted: "a deleted id goes
  absent" above was never true of a loaded row. Such a row now leaves the
  loaded window by one `RemoveBatchMutation`, whose `reason` says how the
  delete became known:

  | `CachedChatRemoval` | Known from | The unread boundary (`UnreadBoundaryController`) |
  | --- | --- | --- |
  | `reported` | account sync, a catch-up: the server says the message was deleted | cleared, as for any delete |
  | `missing` | a refresh whose answer lacks a row the cache served | stays; one whose own row is gone moves to the next unread message |

  Every other listener treats both as a delete: an edit of the message ends,
  the media viewer's list loses its media, the viewport keeps its anchor. The
  cache is not written again for them. A row at an id the outbox holds
  (provisional, or held) is not removed. Edits keep the refetch: the rejected
  alternative above stands for them.
- **Only the server's word removes a row.** A row the cache lacks is not
  deleted: a row that did not encode or was not stored is on the screen and
  not in the cache.
- **A new message refetches the loaded chunk it falls in.** The places past
  the chat's end were marked absent when that chunk was fetched, and moving
  the end alone never filled them. The first message of an empty chat is both
  of its ends.
- **A change wins over an answer made before it.** Rows changed since the
  server was asked (account sync, a catch-up, `rememberMessages`, a removal in
  the chat) are put into its answer: a changed row as the cache has it, a
  deleted one left out. A row the cache does not return keeps the answer's.
  When the cache cannot be read, or returns a changed row that does not
  decode, the answer is shown and the span is not written; it is asked for
  again. So it is when a row changes while the span is being written.

Not taken for the first point: **a fetch's landing clears the confirmed rows
its answer lacks**. It is one path for provisional rows, held rows and absent
marks, which is what the rejected alternative above asks for, and it needs no
mutation. It was tried and left:

| | Removal by `removeMessages` (taken) | Landing clears |
| --- | --- | --- |
| What removes a row | the server's word for that id | any answer without the id, the cache's too: a row the cache failed to keep leaves the screen, and a refresh that cannot write does not bring it back |
| Who hears | every mutation listener | nobody: an edit of a deleted message stays open, the media viewer keeps its photo |
| Which chats change | those over the message cache | every data source; one that does not serve the confirmed rows its host placed loses them at the next `invalidate` (a test of `chat_outbox` does) |
| A chunk not in view | changes at once | changes when it is next fetched |
| Costs | a second path, with its own filter of the outbox's rows; an id removed so stays removed for the open (removal staging), even if the server has it again | a contract change of the package |
