import 'package:account_cache_drift/account_cache_drift.dart';
import 'package:chat_scroll_view_example/src/common/platform/database.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.drift.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.steps.dart';
import 'package:chat_scroll_view_example/src/common/storage/ddl/kv.drift.dart';
import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// Small typed values read synchronously once the database is open: the
/// app's own bookkeeping (the version it migrated to, the last vacuum).
///
/// Not the stores' `KeyValueStore`: that one is asynchronous, namespaced and
/// versioned per value; this one is read during startup, before anything
/// awaits, and holds only what the app itself decides on.
abstract interface class IKeyValueStorage {
  /// Reads every value into memory; the getters answer from there after it.
  Future<void> refresh();

  /// The value of [key], or null when there is none or it is not a [T].
  T? getKey<T extends Object>(String key);

  /// Every value, or those of [keys].
  Map<String, Object> getAll([Set<String>? keys]);

  /// Sets [key] to [value] (a `String`, `int`, `double` or `bool`; null
  /// removes it). The getters see it at once; the future completes when it
  /// is stored.
  Future<void> setKey(String key, Object? value);

  /// Sets every key of [data] as [setKey] does, in one batch.
  Future<void> setAll(Map<String, Object?> data);

  /// Removes [key].
  Future<void> removeKey(String key);

  /// Removes every value, or those of [keys].
  Future<void> removeAll([Set<String>? keys]);
}

/// The app database: one SQLite database for the whole app, its tables
/// written as SQL in `.drift` files and included here.
///
/// | File | Tables | Disposable |
/// | --- | --- | --- |
/// | `ddl/kv.drift` | `kv`: the app's key-value values ([IKeyValueStorage]) | no |
/// | `account_cache_drift`'s `account_cache.drift` | the account cache: the messages (`DriftMessageCache`), the chat list and the sync state (`DriftSyncStore`) | yes, as one group: the server has it all |
///
/// A table of the app's own that extends the message cache (an extra per
/// message, keyed by `chat_id` and `id`) goes in a `.drift` file of its own
/// here; the account cache never reads, clears or drops it.
///
/// ## Versions
///
/// | Version | Change |
/// | --- | --- |
/// | 1 | `kv`, and the message cache's tables at their shape of the cache's schema 3 (`cached_messages`, `cached_messages_updated`, `complete_spans`, `chat_bounds`, `catch_up_cursors`) |
/// | 2 | The account cache's sync tables: `sync_state` and `chat_summaries` |
/// | 3 | `chat_summaries.peer_user_id`: a direct chat's other user |
/// | 4 | `chat_summaries.contact` and `.bot`, and `chat_filters`: the user's chat filters |
/// | 5 | `cached_messages.reactions`: a message's reactions |
/// | 6 | `chat_summaries.saved` and `.rights`: the user's own saved chat, and what the user may do in a chat |
/// | 7 | `cached_messages.content_opened`: whether a message's media was played or viewed |
/// | 8 | `cached_messages.content_opened_at`: when it was |
///
/// A new version raises [schemaVersion] and adds its step (see [migration]);
/// `dart run drift_dev make-migrations` writes the version's snapshot under
/// `drift_schemas/app/`, the step helpers (`database.steps.dart`) and the
/// migration test helpers under `test/drift/app/`, and the migration test
/// checks every older version against every newer one.
@DriftDatabase(
  include: {'ddl/kv.drift', 'package:account_cache_drift/account_cache.drift'},
)
final class Database extends $Database
    with _$DatabaseKeyValues
    implements IKeyValueStorage {
  /// The database [name] stored at [path] (the platform's default place
  /// when null; the browser's storage on the web), opened on its first
  /// query, which also makes or migrates it. [dropDatabase] deletes what
  /// is stored first. It closes itself when the app is detached.
  ///
  /// [onAccountCacheDropped] hears of the account cache's tables dropped and
  /// made anew by a migration that could not keep them.
  Database.lazy({
    String name = defaultName,
    String? path,
    bool logStatements = false,
    bool dropDatabase = false,
    AccountCacheDropped? onAccountCacheDropped,
  }) : _onAccountCacheDropped = onAccountCacheDropped,
       super(
         LazyDatabase(
           () => $createQueryExecutor(
             name,
             path: path,
             logStatements: logStatements,
             dropDatabase: dropDatabase,
           ),
         ),
       ) {
    _$lifecycle = AppLifecycleListener(onDetach: close);
  }

  /// A database [name] in memory, gone when it closes: under tests, and with
  /// the disk tiers off.
  Database.memory({
    String name = defaultName,
    bool logStatements = false,
    AccountCacheDropped? onAccountCacheDropped,
  }) : _onAccountCacheDropped = onAccountCacheDropped,
       super(
         LazyDatabase(
           () => $createQueryExecutor(
             name,
             logStatements: logStatements,
             memoryDatabase: true,
           ),
         ),
       );

  /// A database over an executor the caller opened (a test's file).
  Database.connect(super.executor, {AccountCacheDropped? onAccountCacheDropped})
    : _onAccountCacheDropped = onAccountCacheDropped;

  /// The app database's name.
  static const String defaultName = 'app';

  /// The [IKeyValueStorage] key of the last [vacuumIfDue], milliseconds
  /// since the epoch.
  static const String vacuumedAtKey = 'database.vacuumed_at';

  final AccountCacheDropped? _onAccountCacheDropped;
  AppLifecycleListener? _$lifecycle;
  Future<void>? _$closing;

  @override
  int get schemaVersion => 8;

  /// Made whole on the first open; moved one version at a time on an
  /// upgrade, in one transaction.
  ///
  /// The app's own tables and the account cache's take different failures.
  /// A step of the app's tables that fails fails the open: their data is not
  /// the server's, and dropping it would lose it silently. The account
  /// cache's part of a step runs in `AccountCacheMigration.step`: when it
  /// fails, or the step has none (`AccountCacheMigration.rebuild`), all of
  /// the account cache's tables (messages, chat list, sync state) are dropped
  /// and made anew, and the account fills them again from no sync state.
  ///
  /// A database newer than this build (a downgrade) fails the open too: no
  /// step leads back, and the app's tables are not dropped to make one.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from > to) {
        throw StateError(
          'The app database is at schema $from, newer than this build\'s $to',
        );
      }
      final account = AccountCacheMigration(
        m,
        onDropped: _onAccountCacheDropped,
      );
      await transaction(() async {
        await _steps(m, from, to, account);
        await account.finish(from, to);
      });
    },
  );

  // One step per version after the first, from `database.steps.dart`. A
  // step of the app's own tables runs bare; the account cache's part runs in
  // `account.step`.
  static Future<void> _steps(
    Migrator m,
    int from,
    int to,
    AccountCacheMigration account,
  ) => stepByStep(
    from1To2: (m, schema) => account.step(() async {
      await m.createTable(schema.syncState);
      await m.createTable(schema.chatSummaries);
    }),
    from2To3: (m, schema) => account.step(
      () => m.addColumn(schema.chatSummaries, schema.chatSummaries.peerUserId),
    ),
    from3To4: (m, schema) => account.step(() async {
      await m.addColumn(schema.chatSummaries, schema.chatSummaries.contact);
      await m.addColumn(schema.chatSummaries, schema.chatSummaries.bot);
      await m.createTable(schema.chatFilters);
    }),
    from4To5: (m, schema) => account.step(
      () => m.addColumn(schema.cachedMessages, schema.cachedMessages.reactions),
    ),
    from5To6: (m, schema) => account.step(() async {
      await m.addColumn(schema.chatSummaries, schema.chatSummaries.saved);
      await m.addColumn(schema.chatSummaries, schema.chatSummaries.rights);
    }),
    from6To7: (m, schema) => account.step(
      () => m.addColumn(
        schema.cachedMessages,
        schema.cachedMessages.contentOpened,
      ),
    ),
    from7To8: (m, schema) => account.step(
      () => m.addColumn(
        schema.cachedMessages,
        schema.cachedMessages.contentOpenedAt,
      ),
    ),
  )(m, from, to);

  /// Rewrites the file without its free pages (SQLite `VACUUM`) when the
  /// last time was [every] or more before [now], and records [now]; true
  /// when it ran. Not in a transaction: `VACUUM` cannot run in one.
  Future<bool> vacuumIfDue({
    required DateTime now,
    Duration every = const Duration(days: 7),
  }) async {
    if (getKey<int>(vacuumedAtKey) case final last?
        when now.difference(DateTime.fromMillisecondsSinceEpoch(last)) <
            every) {
      return false;
    }
    await customStatement('VACUUM');
    await setKey(vacuumedAtKey, now.millisecondsSinceEpoch);
    return true;
  }

  /// Closes the database; a second call waits for the first.
  @override
  Future<void> close() => _$closing ??= () {
    _$lifecycle?.dispose();
    return super.close();
  }();
}

/// [IKeyValueStorage] over the `kv` table: every value held in memory from
/// [refresh] on, so a read never waits, and every write stored behind it.
mixin _$DatabaseKeyValues on $Database implements IKeyValueStorage {
  final Map<String, Object> _$values = {};
  bool _$refreshed = false;

  @override
  Future<void> refresh() async {
    final rows = await select(kv).get();
    _$values
      ..clear()
      ..addAll({for (final row in rows) row.k: ?_$valueOf(row)});
    _$refreshed = true;
  }

  @override
  T? getKey<T extends Object>(String key) {
    _$checkRefreshed();
    return switch (_$values[key]) {
      final T value => value,
      _ => null,
    };
  }

  @override
  Map<String, Object> getAll([Set<String>? keys]) {
    _$checkRefreshed();
    return {
      for (final entry in _$values.entries)
        if (keys == null || keys.contains(entry.key)) entry.key: entry.value,
    };
  }

  @override
  Future<void> setKey(String key, Object? value) => setAll({key: value});

  @override
  Future<void> setAll(Map<String, Object?> data) {
    _$checkRefreshed();
    final removed = <String>{};
    final rows = <KvCompanion>[];
    for (final MapEntry(:key, :value) in data.entries) {
      if (value == null) {
        removed.add(key);
        _$values.remove(key);
      } else {
        rows.add(_$rowOf(key, value));
        _$values[key] = value;
      }
    }
    return batch(
      (b) => b
        ..deleteWhere(kv, (t) => t.k.isIn(removed))
        ..insertAllOnConflictUpdate(kv, rows),
    );
  }

  @override
  Future<void> removeKey(String key) => setAll({key: null});

  @override
  Future<void> removeAll([Set<String>? keys]) {
    _$checkRefreshed();
    if (keys == null) {
      _$values.clear();
      return delete(kv).go();
    }
    return setAll({for (final key in keys) key: null});
  }

  void _$checkRefreshed() {
    if (!_$refreshed) {
      throw StateError('The key-value values are read before refresh()');
    }
  }

  // Every value column is written, the unused ones null: an upsert that
  // changes a key's type must not leave the old column set beside the new.
  static KvCompanion _$rowOf(String key, Object value) => KvCompanion.insert(
    k: key,
    vstring: Value(switch (value) {
      final String v => v,
      _ => null,
    }),
    vint: Value(switch (value) {
      final int v => v,
      _ => null,
    }),
    vdouble: Value(switch (value) {
      final double v => v,
      _ => null,
    }),
    vbool: Value(switch (value) {
      final bool v => v,
      String() || int() || double() => null,
      _ => throw ArgumentError.value(
        value,
        key,
        'is not a String, int, double or bool',
      ),
    }),
  );

  static Object? _$valueOf(KvRow row) =>
      row.vstring ?? row.vint ?? row.vdouble ?? row.vbool;
}
