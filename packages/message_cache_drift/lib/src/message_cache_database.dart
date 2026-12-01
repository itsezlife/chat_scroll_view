import 'package:drift/drift.dart';
import 'package:message_cache_drift/src/message_cache_database.steps.dart';

part 'message_cache_database.g.dart';

/// The cached messages, one row per chat and message id. Tombstones stay as
/// rows with [deleted] set.
///
/// Times are microseconds since the epoch: drift's own date columns keep
/// whole seconds, and a message's `updated_at` is compared exactly.
@DataClassName('MessageRow')
@TableIndex(name: 'cached_messages_updated', columns: {#chatId, #updatedAt})
class CachedMessages extends Table {
  /// The host's chat key.
  TextColumn get chatId => text()();

  /// The message id in its chat.
  IntColumn get id => integer()();

  /// The message's sender.
  TextColumn get sender => text()();

  /// When the message was made, microseconds since the epoch.
  IntColumn get createdAt => integer()();

  /// When the message last changed, microseconds since the epoch.
  IntColumn get updatedAt => integer()();

  /// Whether the message is a tombstone.
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  /// The host's encoding of the rest of the message.
  TextColumn get body => text()();

  @override
  Set<Column<Object>> get primaryKey => {chatId, id};
}

/// The complete spans of each chat: disjoint, never adjacent (a write merges
/// the spans it touches into one row).
@DataClassName('SpanRow')
class CompleteSpans extends Table {
  /// The host's chat key.
  TextColumn get chatId => text()();

  /// The first id of the span.
  IntColumn get fromId => integer()();

  /// The last id of the span.
  IntColumn get toId => integer()();

  @override
  Set<Column<Object>> get primaryKey => {chatId, fromId};
}

/// The known span of each chat, kept for a launch without a connection.
@DataClassName('BoundsRow')
class ChatBounds extends Table {
  /// The host's chat key.
  TextColumn get chatId => text()();

  /// The oldest id known.
  IntColumn get oldestId => integer().nullable()();

  /// The newest id known.
  IntColumn get newestId => integer().nullable()();

  /// Whether the oldest end of the chat was reached.
  BoolColumn get reachedOldest => boolean()();

  /// Whether the newest end of the chat was reached.
  BoolColumn get reachedNewest => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {chatId};
}

/// The catch-up cursor of each chat: the server's opaque mark of the last
/// change the cache has of it. Beside [ChatBounds] rather than in it: the
/// bounds are rewritten on every boundary change of an open chat, and a
/// cursor is written only by a catch-up.
@DataClassName('CursorRow')
class CatchUpCursors extends Table {
  /// The host's chat key.
  TextColumn get chatId => text()();

  /// The server's cursor, never read by the cache.
  TextColumn get cursor => text()();

  @override
  Set<Column<Object>> get primaryKey => {chatId};
}

/// Called when a database was found at another schema version and could
/// not be moved to this one: it was dropped and made anew, empty. [error] is
/// the migration's failure, or null when there was no step to take (a
/// version newer than this build's, or one older than the oldest step).
typedef MessageCacheDropped =
    void Function(int from, int to, Object? error, StackTrace? stackTrace);

/// The message cache's SQLite schema.
///
/// ## Versions
///
/// | Version | Change |
/// | --- | --- |
/// | 1 | `cached_messages`, `complete_spans`, `chat_bounds` |
/// | 2 | the index `cached_messages_updated` on (`chat_id`, `updated_at`), which a catch-up by change time reads |
/// | 3 | `catch_up_cursors`: each chat's catch-up cursor |
///
/// A new version adds a step to [migration] (`dart run drift_dev
/// make-migrations` writes the snapshot under `drift_schemas/` and the
/// generated helpers). An upgrade runs the steps one version at a time; a
/// database no step leads from (a downgrade, a removed step) or a step that
/// fails is dropped and made anew: the cache is disposable, and the chats
/// fill it again from the server ([onDropped] is told).
@DriftDatabase(
  tables: [CachedMessages, CompleteSpans, ChatBounds, CatchUpCursors],
)
class MessageCacheDatabase extends _$MessageCacheDatabase {
  /// The schema over [executor]; [onDropped] hears of a database dropped
  /// for a migration.
  MessageCacheDatabase(super.executor, {MessageCacheDropped? onDropped})
    : _onDropped = onDropped;

  final MessageCacheDropped? _onDropped;

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from > to) return _dropAndCreate(m, from, to, null, null);
      try {
        await transaction(() => _steps(m, from, to));
      } on Object catch (error, stackTrace) {
        await _dropAndCreate(m, from, to, error, stackTrace);
      }
    },
  );

  static final OnUpgrade _steps = stepByStep(
    from1To2: (m, schema) => m.createIndex(schema.cachedMessagesUpdated),
    from2To3: (m, schema) => m.createTable(schema.catchUpCursors),
  );

  Future<void> _dropAndCreate(
    Migrator m,
    int from,
    int to,
    Object? error,
    StackTrace? stackTrace,
  ) async {
    final entities = await customSelect(
      "SELECT type, name FROM sqlite_master WHERE type IN ('table', 'index') "
      "AND name NOT LIKE 'sqlite_%'",
    ).get();
    // Indexes go with their tables; dropping one twice is harmless.
    for (final row in entities) {
      final name = row.read<String>('name');
      final type = row.read<String>('type');
      await customStatement(
        type == 'table'
            ? 'DROP TABLE IF EXISTS "$name"'
            : 'DROP INDEX IF EXISTS "$name"',
      );
    }
    await m.createAll();
    _onDropped?.call(from, to, error, stackTrace);
  }
}
