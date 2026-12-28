# account_cache_drift

The drift-backed account cache of `content_model`: the device's copy of the
account (the chats' messages, the chat list and the place in the account's
update log) in SQLite tables that live in the host's own database. The
package ships the tables as SQL (`account_cache.drift`); the host includes
them in its `@DriftDatabase`, opens, migrates and closes the database, and
hands it to the stores. It is pure Dart.

Every table here is one disposable group: it holds only what the server has,
and the sync state vouches for the rows beside it, so the tables are dropped
together (a failed migration, a reset, the user clearing the cache) and the
account fills them again from no sync state.

## Types

| Type | Role |
| --- | --- |
| `DriftSyncStore` | A `SyncStore` over any database that includes `account_cache.drift`: `apply` writes the messages, their reactions and opened flags, the chat summaries and the sync state in one transaction; `reset` empties the whole group; `messages` is its `DriftMessageCache`. |
| `DriftMessageCache` | A `MessageCache` over the same tables; `putReactions` changes the reactions of messages held, `markOpened` marks them as opened; `trim(maxMessages:)` holds it to a size. |
| `AccountCacheMigration` | The account cache's part of the host's `onUpgrade`: a failed or missing step drops the whole group, never the host's tables. |
| `AccountCacheDropped` | The callback told when the group was dropped and made anew. |

```dart
@DriftDatabase(
  include: {
    'package:account_cache_drift/account_cache.drift',
    'ddl/app_tables.drift',
  },
)
final class AppDatabase extends $AppDatabase { /* ... */ }

final SyncStore store = DriftSyncStore(appDatabase);
final MessageCache cache = store.messages;
```

The host generates its database in drift_dev's **modular** mode (as this
package does, see `build.yaml`): its generated code then imports the table
classes generated here, which the cache reads through. Non-modular
generation makes a second copy of the classes that the cache cannot use.

## Schema

`lib/account_cache.drift`: seven `STRICT` tables; times are microseconds since
the epoch.

| Table | Key | Columns |
| --- | --- | --- |
| `cached_messages` | `chat_id`, `id` | `sender`, `created_at`, `updated_at`, `deleted` (a tombstone), `body` (the host's encoding of the rest), `reactions` (the bytes of `MessageReactionsCodec`, null without any), `content_opened`; index `cached_messages_updated` on (`chat_id`, `updated_at`) |
| `complete_spans` | `chat_id`, `from_id` | `to_id`; disjoint, a write merges the spans it touches |
| `chat_bounds` | `chat_id` | `oldest_id`, `newest_id`, `reached_oldest`, `reached_newest` |
| `catch_up_cursors` | `chat_id` | `cursor`, the server's opaque catch-up cursor |
| `sync_state` | `id` (always 0: one row) | `pts`, `server_date`; none before the first sync or after a reset |
| `chat_summaries` | `chat_id` | `title`, `kind` (`direct` / `group` / `channel`), `avatar_version`, `top_message` (JSON), the server's counters (`unread_count`, `unread_mentions`, `unread_reactions`), `read_inbox_max_id`, `read_outbox_max_id`, `marked_unread`, `pinned_rank`, `folder`, `draft` (JSON), `muted`, `peer_user_id`, `contact`, `bot`, `saved`, `rights` (the host's encoding, null where the server does not tell it with the chat) |
| `chat_filters` | `id` | `position`, `title`, `kinds`, `exclude_muted`, `exclude_read`, `exclude_archived`, `always_chats`, `never_chats`, `pinned_chats` (JSON arrays) |

The chat list is read whole and sorted on the device by the summary's order
(pinned rank, date, chat id); the table keeps no order column. The two JSON
columns of a summary are versioned objects (`{"v": 1, ...}`); the draft's text is the
rich-text wire of `RichText.toJson`. A version a build does not read fails the
read; the table is dropped with the group rather than migrated in place.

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

The stores never read, clear or drop a table that is not the account
cache's: a host's table survives `clear`, `clearChat`, `trim`, `reset` and a
dropped group. A
host table whose rows only mean something beside the cached message clears
them with it.

## Migrations

The host's database has one `schemaVersion` and stepwise migrations. The
account cache's tables are disposable, the host's are not, so the host wraps
the account cache's part of each step:

```dart
onUpgrade: (m, from, to) async {
  final account = AccountCacheMigration(m, onDropped: log);
  await transaction(() async {
    await stepByStep(
      from1To2: (m, schema) async {
        await m.addColumn(schema.notes, schema.notes.color); // the host's
        await account.step(() => m.createIndex(schema.someCacheIndex));
      },
    )(m, from, to);
    await account.finish(from, to);
  });
},
```

| A step | Outcome |
| --- | --- |
| of the host's tables fails | the open fails: the host's data must surface, not vanish |
| of the account cache's tables fails (`step`) | its changes are undone, the migration goes on, and `finish` drops every table of the group (messages, chat list, sync state) and makes them at the current schema |
| of the account cache's tables is missing (`rebuild`) | the same drop |

When a release of this package changes `account_cache.drift`, the host's
`make-migrations` sees the change in its own schema; the host writes the step
that keeps the rows, or calls `rebuild`.

`drift` and `drift_dev` are pinned to the same release (see the pubspec).

## Host contract

| The host provides | The host must not |
| --- | --- |
| The database, including `account_cache.drift`, opened once for the app and closed at shutdown. | Put the outbox's journal or any unsent action in the account cache's tables: a migration or a reset may drop them. |
| A stable chat key per chat (`CachedChatId`). | Write the account cache's tables directly; go through `SyncStore` and `MessageCache`. |

## Testing

`MessageCacheContract.run` and `SyncStoreContract.run` from
`content_model/testing.dart` run against an in-memory host database
(`test/support/`, which also has a table of the host's own). The store's own
tests cover an apply that fails part way (nothing of it stays), the tables'
`STRICT` types and CHECKs, and a reset that empties every table of the group
and none of the host's; the codec tests cover both JSON parts. The migration
tests cover a step that succeeds, one that fails (the whole group dropped,
the host's tables kept), a missing one, and a host step that fails (it
surfaces).

## Decisions

- [The local message cache](../../docs/adr/051-local-message-cache.md)
- [Account sync](../../docs/adr/053-account-sync.md)
- [Data layering and persistence](../../docs/adr/023-data-layering-and-persistence.md)
