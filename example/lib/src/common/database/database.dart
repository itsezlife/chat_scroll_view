import 'package:chat_scroll_view_example/src/common/database/database.drift.dart';
import 'package:chat_scroll_view_example/src/common/database/ddl/kv.drift.dart';
import 'package:chat_scroll_view_example/src/common/database/platform/database.dart';
import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:message_cache_drift/message_cache_drift.dart';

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
/// | `message_cache_drift`'s `message_cache.drift` | the message cache (`DriftMessageCache`) | yes: the server has it all |
///
/// A table of the app's own that extends the message cache (an extra per
/// message, keyed by `chat_id` and `id`) goes in a `.drift` file of its own
/// here; the cache never reads, clears or drops it.
///
/// ## Versions
///
/// | Version | Change |
/// | --- | --- |
/// | 1 | `kv`, and the message cache's tables at their shape of the cache's schema 3 (`cached_messages`, `cached_messages_updated`, `complete_spans`, `chat_bounds`, `catch_up_cursors`) |
///
/// A new version raises [schemaVersion] and adds its step (see [migration]);
/// `dart run drift_dev make-migrations` writes the version's snapshot under
/// `drift_schemas/app/`, the step helpers (`database.steps.dart`) and the
/// migration test helpers under `test/drift/app/`, and the migration test
/// checks every older version against every newer one.
@DriftDatabase(
  include: {'ddl/kv.drift', 'package:message_cache_drift/message_cache.drift'},
)
final class Database extends $Database
    with _$DatabaseKeyValues
    implements IKeyValueStorage {
  /// The database [name] stored at [path] (the platform's default place
  /// when null; the browser's storage on the web), opened on its first
  /// query, which also makes or migrates it. [dropDatabase] deletes what
  /// is stored first. It closes itself when the app is detached.
  ///
  /// [onMessageCacheDropped] hears of the message cache's tables dropped and
  /// made anew by a migration that could not keep them.
  Database.lazy({
    String name = defaultName,
    String? path,
    bool logStatements = false,
    bool dropDatabase = false,
    MessageCacheDropped? onMessageCacheDropped,
  }) : _onMessageCacheDropped = onMessageCacheDropped,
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
    MessageCacheDropped? onMessageCacheDropped,
  }) : _onMessageCacheDropped = onMessageCacheDropped,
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
  Database.connect(super.executor, {MessageCacheDropped? onMessageCacheDropped})
    : _onMessageCacheDropped = onMessageCacheDropped;

  /// The app database's name.
  static const String defaultName = 'app';

  /// The [IKeyValueStorage] key of the last [vacuumIfDue], milliseconds
  /// since the epoch.
  static const String vacuumedAtKey = 'database.vacuumed_at';

  final MessageCacheDropped? _onMessageCacheDropped;
  AppLifecycleListener? _$lifecycle;
  Future<void>? _$closing;

  @override
  int get schemaVersion => 1;

  /// Made whole on the first open; moved one version at a time on an
  /// upgrade, in one transaction.
  ///
  /// The app's own tables and the message cache's take different failures.
  /// A step of the app's tables that fails fails the open: their data is not
  /// the server's, and dropping it would lose it silently. The message
  /// cache's part of a step runs in `MessageCacheMigration.step`: when it
  /// fails, or the step has none (`MessageCacheMigration.rebuild`), the
  /// cache's tables are dropped and made anew and the chats fill them again.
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
      final messages = MessageCacheMigration(
        m,
        onDropped: _onMessageCacheDropped,
      );
      await transaction(() async {
        await _steps(m, from, to, messages);
        await messages.finish(from, to);
      });
    },
  );

  // One step per version after the first, from `database.steps.dart`:
  //
  //   await stepByStep(
  //     from1To2: (m, schema) async {
  //       await m.addColumn(schema.kv, schema.kv.vblob); // the app's
  //       await messages.step(() => m.createIndex(schema.someIndex));
  //     },
  //   )(m, from, to);
  //
  // Version 1 is the first: an upgrade cannot reach here yet.
  static Future<void> _steps(
    Migrator m,
    int from,
    int to,
    MessageCacheMigration messages,
  ) async => throw StateError('No step leads from schema $from to $to');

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
