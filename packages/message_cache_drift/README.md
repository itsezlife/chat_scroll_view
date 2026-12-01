# message_cache_drift

The drift-backed `MessageCache` from `content_model`: the device's copy of the
chats' messages in SQLite tables that live in the host's own database. The
package ships the tables as SQL (`message_cache.drift`); the host includes
them in its `@DriftDatabase`, opens, migrates and closes the database, and
hands it to the cache. It is pure Dart.

## Types

| Type | Role |
| --- | --- |
| `DriftMessageCache` | A `MessageCache` over any database that includes `message_cache.drift`; `trim(maxMessages:)` holds it to a size. |
| `MessageCacheMigration` | The cache's part of the host's `onUpgrade`: a failed or missing step drops only the cache's tables. |
| `MessageCacheDropped` | The callback told when the cache's tables were dropped and made anew. |

```dart
@DriftDatabase(
  include: {
    'package:message_cache_drift/message_cache.drift',
    'ddl/app_tables.drift',
  },
)
final class AppDatabase extends $AppDatabase { /* ... */ }

final MessageCache cache = DriftMessageCache(appDatabase);
```

The host generates its database in drift_dev's **modular** mode (as this
package does, see `build.yaml`): its generated code then imports the table
classes generated here, which the cache reads through. Non-modular
generation makes a second copy of the classes that the cache cannot use.

## Schema

`lib/message_cache.drift`: four `STRICT` tables; times are microseconds since
the epoch.

| Table | Key | Columns |
| --- | --- | --- |
| `cached_messages` | `chat_id`, `id` | `sender`, `created_at`, `updated_at`, `deleted` (a tombstone), `body` (the host's encoding of the rest); index `cached_messages_updated` on (`chat_id`, `updated_at`) |
| `complete_spans` | `chat_id`, `from_id` | `to_id`; disjoint, a write merges the spans it touches |
| `chat_bounds` | `chat_id` | `oldest_id`, `newest_id`, `reached_oldest`, `reached_newest` |
| `catch_up_cursors` | `chat_id` | `cursor`, the server's opaque catch-up cursor |

## Extending the cache in the host's database

The host's own tables, indexes and triggers sit in the same database. An
extra per message (a pin, a local note, a translation) is a table of the
host's keyed by (`chat_id`, `id`), joined to `cached_messages` in the host's
queries:

```sql
CREATE TABLE message_notes (
    chat_id TEXT NOT NULL,
    id INTEGER NOT NULL,
    note TEXT NOT NULL,
    PRIMARY KEY (chat_id, id)
) STRICT;
```

The cache never reads, clears or drops a table that is not its own: a
host's table survives `clear`, `clearChat`, `trim` and a dropped cache. A
host table whose rows only mean something beside the cached message clears
them with it.

## Migrations

The host's database has one `schemaVersion` and stepwise migrations. The
cache's tables are disposable, the host's are not, so the host wraps the
cache's part of each step:

```dart
onUpgrade: (m, from, to) async {
  final messages = MessageCacheMigration(m, onDropped: log);
  await transaction(() async {
    await stepByStep(
      from1To2: (m, schema) async {
        await m.addColumn(schema.notes, schema.notes.color); // the host's
        await messages.step(() => m.createIndex(schema.someCacheIndex));
      },
    )(m, from, to);
    await messages.finish(from, to);
  });
},
```

| A step | Outcome |
| --- | --- |
| of the host's tables fails | the open fails: the host's data must surface, not vanish |
| of the cache's tables fails (`step`) | its changes are undone, the migration goes on, and `finish` drops the cache's tables and makes them at the current schema |
| of the cache's tables is missing (`rebuild`) | the same drop |

When a release of this package changes `message_cache.drift`, the host's
`make-migrations` sees the change in its own schema; the host writes the step
that keeps the rows, or calls `rebuild`.

`drift` and `drift_dev` are pinned to the same release (see the pubspec).

## Host contract

| The host provides | The host must not |
| --- | --- |
| The database, including `message_cache.drift`, opened once for the app and closed at shutdown. | Put the outbox's journal or any unsent action in the cache's tables: a migration may drop them. |
| A stable chat key per chat (`CachedChatId`). | Write the cache's tables directly; go through `MessageCache`. |

## Testing

`MessageCacheContract.run` from `content_model/testing.dart` runs against an
in-memory host database (`test/support/`, which also has a table of the
host's own); the migration tests cover a cache step that succeeds, one that
fails (the cache's tables dropped, the host's kept), a missing one, and a
host step that fails (it surfaces).

## Decisions

- [The local message cache](../../docs/adr/051-local-message-cache.md)
- [Data layering and persistence](../../docs/adr/023-data-layering-and-persistence.md)
