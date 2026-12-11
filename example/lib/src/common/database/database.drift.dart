// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:account_cache_drift/account_cache.drift.dart' as i1;
import 'package:chat_scroll_view_example/src/common/database/ddl/kv.drift.dart'
    as i2;

abstract class $Database extends i0.GeneratedDatabase {
  $Database(i0.QueryExecutor e) : super(e);
  $DatabaseManager get managers => $DatabaseManager(this);
  late final i1.CachedMessages cachedMessages = i1.CachedMessages(this);
  late final i1.CompleteSpans completeSpans = i1.CompleteSpans(this);
  late final i1.ChatBounds chatBounds = i1.ChatBounds(this);
  late final i1.CatchUpCursors catchUpCursors = i1.CatchUpCursors(this);
  late final i1.SyncStateTable syncStateTable = i1.SyncStateTable(this);
  late final i1.ChatSummaries chatSummaries = i1.ChatSummaries(this);
  late final i1.ChatFilterTable chatFilterTable = i1.ChatFilterTable(this);
  late final i2.Kv kv = i2.Kv(this);
  @override
  Iterable<i0.TableInfo<i0.Table, Object?>> get allTables =>
      allSchemaEntities.whereType<i0.TableInfo<i0.Table, Object?>>();
  @override
  List<i0.DatabaseSchemaEntity> get allSchemaEntities => [
    cachedMessages,
    i1.cachedMessagesUpdated,
    completeSpans,
    chatBounds,
    catchUpCursors,
    syncStateTable,
    chatSummaries,
    chatFilterTable,
    kv,
    i2.kvMetaUpdatedAtTrig,
  ];
  @override
  i0.StreamQueryUpdateRules get streamUpdateRules =>
      const i0.StreamQueryUpdateRules([
        i0.WritePropagation(
          on: i0.TableUpdateQuery.onTableName(
            'kv',
            limitUpdateKind: i0.UpdateKind.update,
          ),
          result: [i0.TableUpdate('kv', kind: i0.UpdateKind.update)],
        ),
      ]);
}

class $DatabaseManager {
  final $Database _db;
  $DatabaseManager(this._db);
  i1.$CachedMessagesTableManager get cachedMessages =>
      i1.$CachedMessagesTableManager(_db, _db.cachedMessages);
  i1.$CompleteSpansTableManager get completeSpans =>
      i1.$CompleteSpansTableManager(_db, _db.completeSpans);
  i1.$ChatBoundsTableManager get chatBounds =>
      i1.$ChatBoundsTableManager(_db, _db.chatBounds);
  i1.$CatchUpCursorsTableManager get catchUpCursors =>
      i1.$CatchUpCursorsTableManager(_db, _db.catchUpCursors);
  i1.$SyncStateTableTableManager get syncStateTable =>
      i1.$SyncStateTableTableManager(_db, _db.syncStateTable);
  i1.$ChatSummariesTableManager get chatSummaries =>
      i1.$ChatSummariesTableManager(_db, _db.chatSummaries);
  i1.$ChatFilterTableTableManager get chatFilterTable =>
      i1.$ChatFilterTableTableManager(_db, _db.chatFilterTable);
  i2.$KvTableManager get kv => i2.$KvTableManager(_db, _db.kv);
}
