// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:drift/src/runtime/api/runtime_api.dart' as i1;
import 'package:account_cache_drift/account_cache.drift.dart' as i2;
import 'package:drift/internal/modular.dart' as i3;

mixin $AccountCacheTablesMixin on i0.DatabaseAccessor<i1.GeneratedDatabase> {
  i2.CachedMessages get cachedMessages => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.CachedMessages>('cached_messages');
  i2.CompleteSpans get completeSpans => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.CompleteSpans>('complete_spans');
  i2.ChatBounds get chatBounds => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.ChatBounds>('chat_bounds');
  i2.CatchUpCursors get catchUpCursors => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.CatchUpCursors>('catch_up_cursors');
  i2.SyncStateTable get syncStateTable => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.SyncStateTable>('sync_state');
  i2.ChatSummaries get chatSummaries => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.ChatSummaries>('chat_summaries');
  i2.ChatFilterTable get chatFilterTable => i3.ReadDatabaseContainer(
    attachedDatabase,
  ).resultSet<i2.ChatFilterTable>('chat_filters');
  AccountCacheTablesManager get managers => AccountCacheTablesManager(this);
}

class AccountCacheTablesManager {
  final $AccountCacheTablesMixin _db;
  AccountCacheTablesManager(this._db);
  i2.$CachedMessagesTableManager get cachedMessages =>
      i2.$CachedMessagesTableManager(_db.attachedDatabase, _db.cachedMessages);
  i2.$CompleteSpansTableManager get completeSpans =>
      i2.$CompleteSpansTableManager(_db.attachedDatabase, _db.completeSpans);
  i2.$ChatBoundsTableManager get chatBounds =>
      i2.$ChatBoundsTableManager(_db.attachedDatabase, _db.chatBounds);
  i2.$CatchUpCursorsTableManager get catchUpCursors =>
      i2.$CatchUpCursorsTableManager(_db.attachedDatabase, _db.catchUpCursors);
  i2.$SyncStateTableTableManager get syncStateTable =>
      i2.$SyncStateTableTableManager(_db.attachedDatabase, _db.syncStateTable);
  i2.$ChatSummariesTableManager get chatSummaries =>
      i2.$ChatSummariesTableManager(_db.attachedDatabase, _db.chatSummaries);
  i2.$ChatFilterTableTableManager get chatFilterTable => i2
      .$ChatFilterTableTableManager(_db.attachedDatabase, _db.chatFilterTable);
}
