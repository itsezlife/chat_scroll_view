# Changelog

All notable changes to `message_cache_drift` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

### Added

- Schema version 3: `catch_up_cursors`, each chat's catch-up cursor
  (`readCursor` / `writeCursor`), and `readChats`. A version 2 database
  moves up with its rows and no cursors; migration tests from every older
  version.
- `DriftMessageCache`, the drift-backed `MessageCache` of `content_model`:
  messages with tombstones, complete spans and chat bounds in three SQLite
  tables, every multi-row change in one transaction. The host opens the
  executor for its platform.
- Schema version 2 (the `updated_at` index), with snapshots and migration
  tests from version 1. A database no step leads from, or whose step fails,
  is dropped and made anew (`MessageCacheDropped` is told).
