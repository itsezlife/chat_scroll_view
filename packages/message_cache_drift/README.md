# message_cache_drift

The drift-backed `MessageCache` from `content_model`: the device's copy of the
chats' messages in SQLite. It is pure Dart; the host opens the executor for its
platform (a file on native platforms, drift's WebAssembly build on the web) and
hands it to the cache.

## Types

| Type | Role |
| --- | --- |
| `DriftMessageCache` | A `MessageCache` over a drift `QueryExecutor`; `close` releases it. |
| `MessageCacheDropped` | The callback told when a database at another schema version was dropped and made anew. |

```dart
final MessageCache cache = DriftMessageCache(
  NativeDatabase.createInBackground(File('$directory/messages.sqlite')),
  onDropped: (from, to, error, stackTrace) => log('cache reset $from → $to'),
);
```

## Schema

Four tables; times are microseconds since the epoch.

| Table | Key | Columns |
| --- | --- | --- |
| `cached_messages` | `chat_id`, `id` | `sender`, `created_at`, `updated_at`, `deleted` (a tombstone), `body` (the host's encoding of the rest) |
| `complete_spans` | `chat_id`, `from_id` | `to_id`; disjoint, a write merges the spans it touches |
| `chat_bounds` | `chat_id` | `oldest_id`, `newest_id`, `reached_oldest`, `reached_newest` |
| `catch_up_cursors` | `chat_id` | `cursor`, the server's opaque catch-up cursor |

Version 2 adds the index `cached_messages_updated` on (`chat_id`, `updated_at`);
version 3 adds `catch_up_cursors`.

## Migrations

The cache is disposable: it holds only what the server has. An upgrade runs the
steps one version at a time; a database no step leads from (a downgrade, a
removed step) or a step that fails is dropped and made anew, and the chats fill
it again from the server.

A schema change:

1. Change the tables and raise `schemaVersion` in
   `lib/src/message_cache_database.dart`.
2. `dart run build_runner build`, then `dart run drift_dev make-migrations`:
   it writes the snapshot under `drift_schemas/`, the step helpers
   (`message_cache_database.steps.dart`) and the test schemas under
   `test/drift/`.
3. Write the step in `MessageCacheDatabase.migration`, and a data test for it
   in `test/drift/message_cache/migration_test.dart`.

`drift` and `drift_dev` are pinned to the same release (see the pubspec).

## Host contract

| The host provides | The host must not |
| --- | --- |
| The executor, opened once for the app, and `close` at shutdown. | Put the outbox's journal or any unsent action in it: a migration may drop it. |
| A stable chat key per chat (`CachedChatId`). | Read the tables directly; go through `MessageCache`. |

## Testing

`MessageCacheContract.run` from `content_model/testing.dart` runs against an
in-memory database; the migration tests check every schema version against
the snapshots, the data kept from version 1 to 2 and 2 to 3, and the drop of a database
no step leads from or whose step fails.

## Decisions

- [The local message cache](../../docs/adr/051-local-message-cache.md)
- [Data layering and persistence](../../docs/adr/023-data-layering-and-persistence.md)
