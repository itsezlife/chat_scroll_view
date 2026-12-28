# Changelog

All notable changes to `account_cache_drift` (named `message_cache_drift`
before the account sync) are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

- `cached_messages.content_opened_at`: when a message's content was opened, kept
  with the first word of it. A migration step of its own. A stored top message
  keeps how long its media stays and when that ends.

- A stored top message keeps `MessagePreview.spent`, left out when false; one
  written before it reads as false.

- `cached_messages.content_opened` (`NOT NULL DEFAULT FALSE`, the table's
  last column): `CachedMessage.contentOpened` stored and read back.
  `DriftSyncStore.apply` marks the opened messages an application carries in
  the same transaction, and `markOpened` those opened on this device; only
  messages held change. A host whose database already has the table adds the
  column in its next version's step, inside `AccountCacheMigration.step`; a
  row stored before it reads as not opened, and a failed step drops the
  group. A host without the step fails on the first read of a message.

- A stored top message keeps `MessagePreview.viewOnce`, left out when false;
  one written before it reads as false.

- `chat_summaries.saved` (`NOT NULL DEFAULT FALSE`) and `.rights` (nullable
  text), at the table's end: `ChatSummary.saved` and `ChatSummary.rights`
  stored and read back. A host whose database already has the table adds the
  two columns in its next version's step, inside
  `AccountCacheMigration.step`; a row stored before it reads not saved and
  null rights until the server tells the chat again. A failed step drops the
  group.

- `cached_messages.reactions` (nullable bytes, the table's last column):
  `CachedMessage.reactions` stored through `MessageReactionsCodec` and read
  back; bytes that do not decode read as none, with an
  `AccountCacheOp.reactionsUnreadable` event. `DriftSyncStore.apply` writes
  the reactions an application carries in the same transaction, through
  `DriftMessageCache.putReactions`: only messages held change, and neither
  their change time nor the complete spans move. A host whose database
  already has the table adds the column in its next version's step, inside
  `AccountCacheMigration.step`; a failed step drops the group.

- `chat_summaries.contact` and `.bot` (each `NOT NULL DEFAULT FALSE`, at
  the table's end) and the `chat_filters` table (one row per filter, its
  chat sets as JSON arrays; the generated table class is
  `ChatFilterTable`). `DriftSyncStore.readFilters` reads them in order;
  `apply` replaces them whole when the application carries them, in the
  same transaction; `reset` empties them. `AccountCacheMigration`'s group
  takes `chat_filters`. A host adds the two columns and creates the table
  in its next version's step inside `AccountCacheMigration.step`; a failed
  step drops the group.

- `chat_summaries.peer_user_id` (nullable, the table's last column):
  `ChatSummary.peer` stored and read back. A host whose database already
  has the table adds the column in its next version's step, inside
  `AccountCacheMigration.step`; a row stored before it reads a null peer.
  A host that has no step for it rebuilds the cache group.

- A stored top message is version 3: each thumb carries its descriptor
  (`ContentDescriptorCodec`'s form), so the chat list draws it from the
  device's copy before its chat opens. Versions 2 (thumbs by key alone) and
  1 still read; a descriptor that does not read, or names another key, is
  dropped and the thumb kept.

- A stored top message is version 2: its preview is the `MessagePreview`
  object (kind, count, rich text, thumbs, file name, emoji). A version 1
  row (a plain line) still reads, as words.

### Changed

- The generated table class of `sync_state` is `SyncStateTable` (the
  accessor `syncStateTable`, the companion `SyncStateTableCompanion`), no
  longer `SyncState`, which is the sync domain's name in `content_model`: a
  library that imports both no longer hides one. The SQL table and the
  schema are unchanged, so no migration step.
- Renamed from `message_cache_drift`: it holds the chat list and the sync
  state as well as the messages. Imports move to
  `package:account_cache_drift/account_cache_drift.dart`, the tables'
  file to `package:account_cache_drift/account_cache.drift` (a host's
  `@DriftDatabase(include: ...)` changes with it), and
  `MessageCacheMigration` / `MessageCacheDropped` to `AccountCacheMigration`
  / `AccountCacheDropped`. The message tables are unchanged.
- A failed or missing step now drops the whole account cache group, the two
  sync tables with the message tables, so a stored cursor never outlives
  the rows it vouches for.

- The tables move into the host's own database. The package ships them as
  SQL in `message_cache.drift` (`STRICT` tables, the same columns and index
  as schema 3), and the host includes the file in its `@DriftDatabase`
  (generated in drift_dev's modular mode). `DriftMessageCache` now takes
  the host's `GeneratedDatabase` instead of a `QueryExecutor`, and has no
  `close`: the host closes its database. Code that wrote
  `DriftMessageCache(executor, onDropped: ...)` makes a database that
  includes the file and passes it; `onDropped` moves to
  `MessageCacheMigration`.
- A failed migration drops only the cache's tables, through
  `MessageCacheMigration` in the host's `onUpgrade`; a failure of the
  host's own tables surfaces. The package's own `MessageCacheDatabase`,
  its schema snapshots and its migration tests are gone: the host's
  database carries the schema version.

### Added

- `sync_state` and `chat_summaries` in `account_cache.drift` (`STRICT`, with
  CHECKs). A host's database gains them with a schema step of its own,
  inside `AccountCacheMigration.step`.
- `DriftSyncStore`, the drift-backed `SyncStore` of `content_model`: the
  messages, the chat summaries and the state of one apply in one
  transaction; the chat list read in its order; `reset` empties the group.
  Its `messages` is the `DriftMessageCache` over the same database.
- The chat summary's top message and draft are stored as versioned JSON
  objects (`{"v": 1, ...}`), the draft's text in the rich-text wire.

- `DriftMessageCache.trim(maxMessages:)`: clears whole chats, the least
  recently changed first, until the cache fits.
- Schema version 3: `catch_up_cursors`, each chat's catch-up cursor
  (`readCursor` / `writeCursor`), and `readChats`. A version 2 database
  moves up with its rows and no cursors; migration tests from every older
  version.
- `DriftMessageCache`, the drift-backed `MessageCache` of `content_model`:
  messages with tombstones, complete spans and chat bounds in three SQLite
  tables, every multi-row change in one transaction.
- Schema version 2 (the `updated_at` index), with snapshots and migration
  tests from version 1. A database no step leads from, or whose step fails,
  is dropped and made anew (`MessageCacheDropped` is told).
