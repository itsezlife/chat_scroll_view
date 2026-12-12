// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'message_extras.drift.dart' as i1;
import 'package:account_cache_drift/account_cache.drift.dart' as i2;

abstract class $TestDatabase extends i0.GeneratedDatabase {
  $TestDatabase(i0.QueryExecutor e) : super(e);
  $TestDatabaseManager get managers => $TestDatabaseManager(this);
  late final i1.MessageExtras messageExtras = i1.MessageExtras(this);
  late final i2.CachedMessages cachedMessages = i2.CachedMessages(this);
  late final i2.CompleteSpans completeSpans = i2.CompleteSpans(this);
  late final i2.ChatBounds chatBounds = i2.ChatBounds(this);
  late final i2.CatchUpCursors catchUpCursors = i2.CatchUpCursors(this);
  late final i2.SyncStateTable syncStateTable = i2.SyncStateTable(this);
  late final i2.ChatSummaries chatSummaries = i2.ChatSummaries(this);
  late final i2.ChatFilterTable chatFilterTable = i2.ChatFilterTable(this);
  @override
  Iterable<i0.TableInfo<i0.Table, Object?>> get allTables =>
      allSchemaEntities.whereType<i0.TableInfo<i0.Table, Object?>>();
  @override
  List<i0.DatabaseSchemaEntity> get allSchemaEntities => [
    messageExtras,
    cachedMessages,
    i2.cachedMessagesUpdated,
    completeSpans,
    chatBounds,
    catchUpCursors,
    syncStateTable,
    chatSummaries,
    chatFilterTable,
  ];
}

class $TestDatabaseManager {
  final $TestDatabase _db;
  $TestDatabaseManager(this._db);
  i1.$MessageExtrasTableManager get messageExtras =>
      i1.$MessageExtrasTableManager(_db, _db.messageExtras);
  i2.$CachedMessagesTableManager get cachedMessages =>
      i2.$CachedMessagesTableManager(_db, _db.cachedMessages);
  i2.$CompleteSpansTableManager get completeSpans =>
      i2.$CompleteSpansTableManager(_db, _db.completeSpans);
  i2.$ChatBoundsTableManager get chatBounds =>
      i2.$ChatBoundsTableManager(_db, _db.chatBounds);
  i2.$CatchUpCursorsTableManager get catchUpCursors =>
      i2.$CatchUpCursorsTableManager(_db, _db.catchUpCursors);
  i2.$SyncStateTableTableManager get syncStateTable =>
      i2.$SyncStateTableTableManager(_db, _db.syncStateTable);
  i2.$ChatSummariesTableManager get chatSummaries =>
      i2.$ChatSummariesTableManager(_db, _db.chatSummaries);
  i2.$ChatFilterTableTableManager get chatFilterTable =>
      i2.$ChatFilterTableTableManager(_db, _db.chatFilterTable);
}
