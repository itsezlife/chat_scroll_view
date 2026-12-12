import 'package:drift/drift.dart';

/// Called when the account cache's tables were dropped and made anew, empty,
/// during a migration of the host's database from schema [from] to [to].
/// [error] is the failure of the step that could not move them, or null when
/// the host had no step for them ([AccountCacheMigration.rebuild]).
typedef AccountCacheDropped =
    void Function(int from, int to, Object? error, StackTrace? stackTrace);

/// The account cache's part of one migration of a host's database.
///
/// The cache's tables (the messages, the chat list and the sync state) are
/// disposable, since they hold only what the server has, and they are one
/// group: the sync state vouches for the rows beside it, so it is never kept
/// while they are dropped, nor they while it is. The host's own tables (the
/// outbox's journals among them) are not disposable. So a host's `onUpgrade` runs the steps of
/// its own tables as usual, where a failure must surface, and wraps the
/// steps that touch the cache's tables in [step]: a failure there is held,
/// the host's migration goes on, and [finish] drops the cache's tables and
/// makes them all at the database's current schema. The account fills them
/// again from the server, from no sync state; [onDropped] is told.
///
/// ```dart
/// onUpgrade: (m, from, to) async {
///   final account = AccountCacheMigration(m, onDropped: log);
///   await transaction(() async {
///     await stepByStep(
///       from1To2: (m, schema) async {
///         await m.addColumn(schema.drafts, schema.drafts.pinned); // the host's
///         await account.step(() => m.createIndex(schema.someCacheIndex));
///       },
///     )(m, from, to);
///     await account.finish(from, to);
///   });
/// },
/// ```
///
/// A host that has no step keeping the cache's rows across a change of its
/// tables (a new package release changed them) calls [rebuild] in that
/// version's step instead.
final class AccountCacheMigration {
  /// The cache's part of the migration [migrator] runs.
  AccountCacheMigration(Migrator migrator, {AccountCacheDropped? onDropped})
    : _migrator = migrator,
      _onDropped = onDropped;

  /// The tables, and the index, the account cache keeps in a host's
  /// database: the whole group a drop takes.
  static const Set<String> entityNames = {
    'cached_messages',
    'cached_messages_updated',
    'complete_spans',
    'chat_bounds',
    'catch_up_cursors',
    'sync_state',
    'chat_summaries',
    'chat_filters',
  };

  final Migrator _migrator;
  final AccountCacheDropped? _onDropped;
  ({Object error, StackTrace stackTrace})? _$failure;
  bool _$rebuild = false;

  /// Runs [body], the part of one step that changes the cache's tables, in
  /// a savepoint of its own. When it throws, its changes are undone, the
  /// failure is held for [finish], and the migration goes on.
  Future<void> step(Future<void> Function() body) async {
    if (_$rebuild) return;
    try {
      await _migrator.database.transaction(body);
    } on Object catch (error, stackTrace) {
      _$failure = (error: error, stackTrace: stackTrace);
      _$rebuild = true;
    }
  }

  /// Marks the cache's tables to be dropped and made anew by [finish]: the
  /// step for them is missing.
  void rebuild() => _$rebuild = true;

  /// Drops the cache's tables and makes them at the database's current
  /// schema when a [step] failed or [rebuild] was called; nothing otherwise.
  Future<void> finish(int from, int to) async {
    if (!_$rebuild) return;
    final database = _migrator.database;
    final present = await database
        .customSelect(
          "SELECT type, name FROM sqlite_master WHERE type IN ('table', 'index')",
        )
        .get();
    for (final row in present) {
      final name = row.read<String>('name');
      if (!entityNames.contains(name)) continue;
      // An index goes with its table; dropping one twice is harmless.
      await database.customStatement(switch (row.read<String>('type')) {
        'table' => 'DROP TABLE IF EXISTS "$name"',
        _ => 'DROP INDEX IF EXISTS "$name"',
      });
    }
    for (final entity in database.allSchemaEntities) {
      if (entityNames.contains(entity.entityName)) {
        await _migrator.create(entity);
      }
    }
    final failure = _$failure;
    _$rebuild = false;
    _$failure = null;
    _onDropped?.call(from, to, failure?.error, failure?.stackTrace);
  }
}
