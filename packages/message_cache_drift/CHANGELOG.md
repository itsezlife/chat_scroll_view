# Changelog

All notable changes to `message_cache_drift` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

### Changed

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

- `DriftMessageCache.trim(maxMessages:)`: clears whole chats, the least
  recently changed first, until the cache fits.

### Added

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
