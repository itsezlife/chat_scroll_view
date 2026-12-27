// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:account_cache_drift/account_cache.drift.dart' as i1;
import 'dart:typed_data' as i2;

typedef $CachedMessagesCreateCompanionBuilder =
    i1.CachedMessagesCompanion Function({
      required String chatId,
      required int id,
      required String sender,
      required int createdAt,
      required int updatedAt,
      i0.Value<bool> deleted,
      required String body,
      i0.Value<i2.Uint8List?> reactions,
      i0.Value<bool> contentOpened,
      i0.Value<int?> contentOpenedAt,
      i0.Value<int> rowid,
    });
typedef $CachedMessagesUpdateCompanionBuilder =
    i1.CachedMessagesCompanion Function({
      i0.Value<String> chatId,
      i0.Value<int> id,
      i0.Value<String> sender,
      i0.Value<int> createdAt,
      i0.Value<int> updatedAt,
      i0.Value<bool> deleted,
      i0.Value<String> body,
      i0.Value<i2.Uint8List?> reactions,
      i0.Value<bool> contentOpened,
      i0.Value<int?> contentOpenedAt,
      i0.Value<int> rowid,
    });

class $CachedMessagesFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CachedMessages> {
  $CachedMessagesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<i2.Uint8List> get reactions => $composableBuilder(
    column: $table.reactions,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get contentOpened => $composableBuilder(
    column: $table.contentOpened,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get contentOpenedAt => $composableBuilder(
    column: $table.contentOpenedAt,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $CachedMessagesOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CachedMessages> {
  $CachedMessagesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<i2.Uint8List> get reactions => $composableBuilder(
    column: $table.reactions,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get contentOpened => $composableBuilder(
    column: $table.contentOpened,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get contentOpenedAt => $composableBuilder(
    column: $table.contentOpenedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $CachedMessagesAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CachedMessages> {
  $CachedMessagesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  i0.GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  i0.GeneratedColumn<String> get sender =>
      $composableBuilder(column: $table.sender, builder: (column) => column);

  i0.GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  i0.GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  i0.GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  i0.GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  i0.GeneratedColumn<i2.Uint8List> get reactions =>
      $composableBuilder(column: $table.reactions, builder: (column) => column);

  i0.GeneratedColumn<bool> get contentOpened => $composableBuilder(
    column: $table.contentOpened,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get contentOpenedAt => $composableBuilder(
    column: $table.contentOpenedAt,
    builder: (column) => column,
  );
}

class $CachedMessagesTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.CachedMessages,
          i1.MessageRow,
          i1.$CachedMessagesFilterComposer,
          i1.$CachedMessagesOrderingComposer,
          i1.$CachedMessagesAnnotationComposer,
          $CachedMessagesCreateCompanionBuilder,
          $CachedMessagesUpdateCompanionBuilder,
          (
            i1.MessageRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.CachedMessages,
              i1.MessageRow
            >,
          ),
          i1.MessageRow,
          i0.PrefetchHooks Function()
        > {
  $CachedMessagesTableManager(i0.GeneratedDatabase db, i1.CachedMessages table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$CachedMessagesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$CachedMessagesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$CachedMessagesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> chatId = const i0.Value.absent(),
                i0.Value<int> id = const i0.Value.absent(),
                i0.Value<String> sender = const i0.Value.absent(),
                i0.Value<int> createdAt = const i0.Value.absent(),
                i0.Value<int> updatedAt = const i0.Value.absent(),
                i0.Value<bool> deleted = const i0.Value.absent(),
                i0.Value<String> body = const i0.Value.absent(),
                i0.Value<i2.Uint8List?> reactions = const i0.Value.absent(),
                i0.Value<bool> contentOpened = const i0.Value.absent(),
                i0.Value<int?> contentOpenedAt = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CachedMessagesCompanion(
                chatId: chatId,
                id: id,
                sender: sender,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deleted: deleted,
                body: body,
                reactions: reactions,
                contentOpened: contentOpened,
                contentOpenedAt: contentOpenedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                required int id,
                required String sender,
                required int createdAt,
                required int updatedAt,
                i0.Value<bool> deleted = const i0.Value.absent(),
                required String body,
                i0.Value<i2.Uint8List?> reactions = const i0.Value.absent(),
                i0.Value<bool> contentOpened = const i0.Value.absent(),
                i0.Value<int?> contentOpenedAt = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CachedMessagesCompanion.insert(
                chatId: chatId,
                id: id,
                sender: sender,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deleted: deleted,
                body: body,
                reactions: reactions,
                contentOpened: contentOpened,
                contentOpenedAt: contentOpenedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $CachedMessagesProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.CachedMessages,
      i1.MessageRow,
      i1.$CachedMessagesFilterComposer,
      i1.$CachedMessagesOrderingComposer,
      i1.$CachedMessagesAnnotationComposer,
      $CachedMessagesCreateCompanionBuilder,
      $CachedMessagesUpdateCompanionBuilder,
      (
        i1.MessageRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.CachedMessages,
          i1.MessageRow
        >,
      ),
      i1.MessageRow,
      i0.PrefetchHooks Function()
    >;
typedef $CompleteSpansCreateCompanionBuilder =
    i1.CompleteSpansCompanion Function({
      required String chatId,
      required int fromId,
      required int toId,
      i0.Value<int> rowid,
    });
typedef $CompleteSpansUpdateCompanionBuilder =
    i1.CompleteSpansCompanion Function({
      i0.Value<String> chatId,
      i0.Value<int> fromId,
      i0.Value<int> toId,
      i0.Value<int> rowid,
    });

class $CompleteSpansFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CompleteSpans> {
  $CompleteSpansFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get fromId => $composableBuilder(
    column: $table.fromId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get toId => $composableBuilder(
    column: $table.toId,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $CompleteSpansOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CompleteSpans> {
  $CompleteSpansOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get fromId => $composableBuilder(
    column: $table.fromId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get toId => $composableBuilder(
    column: $table.toId,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $CompleteSpansAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CompleteSpans> {
  $CompleteSpansAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  i0.GeneratedColumn<int> get fromId =>
      $composableBuilder(column: $table.fromId, builder: (column) => column);

  i0.GeneratedColumn<int> get toId =>
      $composableBuilder(column: $table.toId, builder: (column) => column);
}

class $CompleteSpansTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.CompleteSpans,
          i1.SpanRow,
          i1.$CompleteSpansFilterComposer,
          i1.$CompleteSpansOrderingComposer,
          i1.$CompleteSpansAnnotationComposer,
          $CompleteSpansCreateCompanionBuilder,
          $CompleteSpansUpdateCompanionBuilder,
          (
            i1.SpanRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.CompleteSpans,
              i1.SpanRow
            >,
          ),
          i1.SpanRow,
          i0.PrefetchHooks Function()
        > {
  $CompleteSpansTableManager(i0.GeneratedDatabase db, i1.CompleteSpans table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$CompleteSpansFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$CompleteSpansOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$CompleteSpansAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> chatId = const i0.Value.absent(),
                i0.Value<int> fromId = const i0.Value.absent(),
                i0.Value<int> toId = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CompleteSpansCompanion(
                chatId: chatId,
                fromId: fromId,
                toId: toId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                required int fromId,
                required int toId,
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CompleteSpansCompanion.insert(
                chatId: chatId,
                fromId: fromId,
                toId: toId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $CompleteSpansProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.CompleteSpans,
      i1.SpanRow,
      i1.$CompleteSpansFilterComposer,
      i1.$CompleteSpansOrderingComposer,
      i1.$CompleteSpansAnnotationComposer,
      $CompleteSpansCreateCompanionBuilder,
      $CompleteSpansUpdateCompanionBuilder,
      (
        i1.SpanRow,
        i0.BaseReferences<i0.GeneratedDatabase, i1.CompleteSpans, i1.SpanRow>,
      ),
      i1.SpanRow,
      i0.PrefetchHooks Function()
    >;
typedef $ChatBoundsCreateCompanionBuilder =
    i1.ChatBoundsCompanion Function({
      required String chatId,
      i0.Value<int?> oldestId,
      i0.Value<int?> newestId,
      required bool reachedOldest,
      required bool reachedNewest,
      i0.Value<int> rowid,
    });
typedef $ChatBoundsUpdateCompanionBuilder =
    i1.ChatBoundsCompanion Function({
      i0.Value<String> chatId,
      i0.Value<int?> oldestId,
      i0.Value<int?> newestId,
      i0.Value<bool> reachedOldest,
      i0.Value<bool> reachedNewest,
      i0.Value<int> rowid,
    });

class $ChatBoundsFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatBounds> {
  $ChatBoundsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get oldestId => $composableBuilder(
    column: $table.oldestId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get newestId => $composableBuilder(
    column: $table.newestId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get reachedOldest => $composableBuilder(
    column: $table.reachedOldest,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get reachedNewest => $composableBuilder(
    column: $table.reachedNewest,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $ChatBoundsOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatBounds> {
  $ChatBoundsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get oldestId => $composableBuilder(
    column: $table.oldestId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get newestId => $composableBuilder(
    column: $table.newestId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get reachedOldest => $composableBuilder(
    column: $table.reachedOldest,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get reachedNewest => $composableBuilder(
    column: $table.reachedNewest,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $ChatBoundsAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatBounds> {
  $ChatBoundsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  i0.GeneratedColumn<int> get oldestId =>
      $composableBuilder(column: $table.oldestId, builder: (column) => column);

  i0.GeneratedColumn<int> get newestId =>
      $composableBuilder(column: $table.newestId, builder: (column) => column);

  i0.GeneratedColumn<bool> get reachedOldest => $composableBuilder(
    column: $table.reachedOldest,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get reachedNewest => $composableBuilder(
    column: $table.reachedNewest,
    builder: (column) => column,
  );
}

class $ChatBoundsTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.ChatBounds,
          i1.BoundsRow,
          i1.$ChatBoundsFilterComposer,
          i1.$ChatBoundsOrderingComposer,
          i1.$ChatBoundsAnnotationComposer,
          $ChatBoundsCreateCompanionBuilder,
          $ChatBoundsUpdateCompanionBuilder,
          (
            i1.BoundsRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.ChatBounds,
              i1.BoundsRow
            >,
          ),
          i1.BoundsRow,
          i0.PrefetchHooks Function()
        > {
  $ChatBoundsTableManager(i0.GeneratedDatabase db, i1.ChatBounds table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$ChatBoundsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$ChatBoundsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$ChatBoundsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> chatId = const i0.Value.absent(),
                i0.Value<int?> oldestId = const i0.Value.absent(),
                i0.Value<int?> newestId = const i0.Value.absent(),
                i0.Value<bool> reachedOldest = const i0.Value.absent(),
                i0.Value<bool> reachedNewest = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.ChatBoundsCompanion(
                chatId: chatId,
                oldestId: oldestId,
                newestId: newestId,
                reachedOldest: reachedOldest,
                reachedNewest: reachedNewest,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                i0.Value<int?> oldestId = const i0.Value.absent(),
                i0.Value<int?> newestId = const i0.Value.absent(),
                required bool reachedOldest,
                required bool reachedNewest,
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.ChatBoundsCompanion.insert(
                chatId: chatId,
                oldestId: oldestId,
                newestId: newestId,
                reachedOldest: reachedOldest,
                reachedNewest: reachedNewest,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ChatBoundsProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.ChatBounds,
      i1.BoundsRow,
      i1.$ChatBoundsFilterComposer,
      i1.$ChatBoundsOrderingComposer,
      i1.$ChatBoundsAnnotationComposer,
      $ChatBoundsCreateCompanionBuilder,
      $ChatBoundsUpdateCompanionBuilder,
      (
        i1.BoundsRow,
        i0.BaseReferences<i0.GeneratedDatabase, i1.ChatBounds, i1.BoundsRow>,
      ),
      i1.BoundsRow,
      i0.PrefetchHooks Function()
    >;
typedef $CatchUpCursorsCreateCompanionBuilder =
    i1.CatchUpCursorsCompanion Function({
      required String chatId,
      required String cursor,
      i0.Value<int> rowid,
    });
typedef $CatchUpCursorsUpdateCompanionBuilder =
    i1.CatchUpCursorsCompanion Function({
      i0.Value<String> chatId,
      i0.Value<String> cursor,
      i0.Value<int> rowid,
    });

class $CatchUpCursorsFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CatchUpCursors> {
  $CatchUpCursorsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $CatchUpCursorsOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CatchUpCursors> {
  $CatchUpCursorsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $CatchUpCursorsAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.CatchUpCursors> {
  $CatchUpCursorsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  i0.GeneratedColumn<String> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);
}

class $CatchUpCursorsTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.CatchUpCursors,
          i1.CursorRow,
          i1.$CatchUpCursorsFilterComposer,
          i1.$CatchUpCursorsOrderingComposer,
          i1.$CatchUpCursorsAnnotationComposer,
          $CatchUpCursorsCreateCompanionBuilder,
          $CatchUpCursorsUpdateCompanionBuilder,
          (
            i1.CursorRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.CatchUpCursors,
              i1.CursorRow
            >,
          ),
          i1.CursorRow,
          i0.PrefetchHooks Function()
        > {
  $CatchUpCursorsTableManager(i0.GeneratedDatabase db, i1.CatchUpCursors table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$CatchUpCursorsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$CatchUpCursorsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$CatchUpCursorsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> chatId = const i0.Value.absent(),
                i0.Value<String> cursor = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CatchUpCursorsCompanion(
                chatId: chatId,
                cursor: cursor,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                required String cursor,
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CatchUpCursorsCompanion.insert(
                chatId: chatId,
                cursor: cursor,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $CatchUpCursorsProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.CatchUpCursors,
      i1.CursorRow,
      i1.$CatchUpCursorsFilterComposer,
      i1.$CatchUpCursorsOrderingComposer,
      i1.$CatchUpCursorsAnnotationComposer,
      $CatchUpCursorsCreateCompanionBuilder,
      $CatchUpCursorsUpdateCompanionBuilder,
      (
        i1.CursorRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.CatchUpCursors,
          i1.CursorRow
        >,
      ),
      i1.CursorRow,
      i0.PrefetchHooks Function()
    >;
typedef $SyncStateTableCreateCompanionBuilder =
    i1.SyncStateTableCompanion Function({
      i0.Value<int> id,
      required int pts,
      required int serverDate,
    });
typedef $SyncStateTableUpdateCompanionBuilder =
    i1.SyncStateTableCompanion Function({
      i0.Value<int> id,
      i0.Value<int> pts,
      i0.Value<int> serverDate,
    });

class $SyncStateTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.SyncStateTable> {
  $SyncStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get pts => $composableBuilder(
    column: $table.pts,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get serverDate => $composableBuilder(
    column: $table.serverDate,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $SyncStateTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.SyncStateTable> {
  $SyncStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get pts => $composableBuilder(
    column: $table.pts,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get serverDate => $composableBuilder(
    column: $table.serverDate,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $SyncStateTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.SyncStateTable> {
  $SyncStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  i0.GeneratedColumn<int> get pts =>
      $composableBuilder(column: $table.pts, builder: (column) => column);

  i0.GeneratedColumn<int> get serverDate => $composableBuilder(
    column: $table.serverDate,
    builder: (column) => column,
  );
}

class $SyncStateTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.SyncStateTable,
          i1.SyncStateRow,
          i1.$SyncStateTableFilterComposer,
          i1.$SyncStateTableOrderingComposer,
          i1.$SyncStateTableAnnotationComposer,
          $SyncStateTableCreateCompanionBuilder,
          $SyncStateTableUpdateCompanionBuilder,
          (
            i1.SyncStateRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.SyncStateTable,
              i1.SyncStateRow
            >,
          ),
          i1.SyncStateRow,
          i0.PrefetchHooks Function()
        > {
  $SyncStateTableTableManager(i0.GeneratedDatabase db, i1.SyncStateTable table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$SyncStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$SyncStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$SyncStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<int> id = const i0.Value.absent(),
                i0.Value<int> pts = const i0.Value.absent(),
                i0.Value<int> serverDate = const i0.Value.absent(),
              }) => i1.SyncStateTableCompanion(
                id: id,
                pts: pts,
                serverDate: serverDate,
              ),
          createCompanionCallback:
              ({
                i0.Value<int> id = const i0.Value.absent(),
                required int pts,
                required int serverDate,
              }) => i1.SyncStateTableCompanion.insert(
                id: id,
                pts: pts,
                serverDate: serverDate,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $SyncStateTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.SyncStateTable,
      i1.SyncStateRow,
      i1.$SyncStateTableFilterComposer,
      i1.$SyncStateTableOrderingComposer,
      i1.$SyncStateTableAnnotationComposer,
      $SyncStateTableCreateCompanionBuilder,
      $SyncStateTableUpdateCompanionBuilder,
      (
        i1.SyncStateRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.SyncStateTable,
          i1.SyncStateRow
        >,
      ),
      i1.SyncStateRow,
      i0.PrefetchHooks Function()
    >;
typedef $ChatSummariesCreateCompanionBuilder =
    i1.ChatSummariesCompanion Function({
      required String chatId,
      required String title,
      required String kind,
      i0.Value<int?> avatarVersion,
      i0.Value<String?> topMessage,
      required int unreadCount,
      required int unreadMentions,
      required int unreadReactions,
      required int readInboxMaxId,
      required int readOutboxMaxId,
      required bool markedUnread,
      i0.Value<int?> pinnedRank,
      required int folder,
      i0.Value<String?> draft,
      required bool muted,
      i0.Value<int?> peerUserId,
      i0.Value<bool> contact,
      i0.Value<bool> bot,
      i0.Value<bool> saved,
      i0.Value<String?> rights,
      i0.Value<int> rowid,
    });
typedef $ChatSummariesUpdateCompanionBuilder =
    i1.ChatSummariesCompanion Function({
      i0.Value<String> chatId,
      i0.Value<String> title,
      i0.Value<String> kind,
      i0.Value<int?> avatarVersion,
      i0.Value<String?> topMessage,
      i0.Value<int> unreadCount,
      i0.Value<int> unreadMentions,
      i0.Value<int> unreadReactions,
      i0.Value<int> readInboxMaxId,
      i0.Value<int> readOutboxMaxId,
      i0.Value<bool> markedUnread,
      i0.Value<int?> pinnedRank,
      i0.Value<int> folder,
      i0.Value<String?> draft,
      i0.Value<bool> muted,
      i0.Value<int?> peerUserId,
      i0.Value<bool> contact,
      i0.Value<bool> bot,
      i0.Value<bool> saved,
      i0.Value<String?> rights,
      i0.Value<int> rowid,
    });

class $ChatSummariesFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatSummaries> {
  $ChatSummariesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get avatarVersion => $composableBuilder(
    column: $table.avatarVersion,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get topMessage => $composableBuilder(
    column: $table.topMessage,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get unreadMentions => $composableBuilder(
    column: $table.unreadMentions,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get unreadReactions => $composableBuilder(
    column: $table.unreadReactions,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get readInboxMaxId => $composableBuilder(
    column: $table.readInboxMaxId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get readOutboxMaxId => $composableBuilder(
    column: $table.readOutboxMaxId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get markedUnread => $composableBuilder(
    column: $table.markedUnread,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get pinnedRank => $composableBuilder(
    column: $table.pinnedRank,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get folder => $composableBuilder(
    column: $table.folder,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get draft => $composableBuilder(
    column: $table.draft,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get muted => $composableBuilder(
    column: $table.muted,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get peerUserId => $composableBuilder(
    column: $table.peerUserId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get contact => $composableBuilder(
    column: $table.contact,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get bot => $composableBuilder(
    column: $table.bot,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get saved => $composableBuilder(
    column: $table.saved,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get rights => $composableBuilder(
    column: $table.rights,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $ChatSummariesOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatSummaries> {
  $ChatSummariesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get avatarVersion => $composableBuilder(
    column: $table.avatarVersion,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get topMessage => $composableBuilder(
    column: $table.topMessage,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get unreadMentions => $composableBuilder(
    column: $table.unreadMentions,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get unreadReactions => $composableBuilder(
    column: $table.unreadReactions,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get readInboxMaxId => $composableBuilder(
    column: $table.readInboxMaxId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get readOutboxMaxId => $composableBuilder(
    column: $table.readOutboxMaxId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get markedUnread => $composableBuilder(
    column: $table.markedUnread,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get pinnedRank => $composableBuilder(
    column: $table.pinnedRank,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get folder => $composableBuilder(
    column: $table.folder,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get draft => $composableBuilder(
    column: $table.draft,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get muted => $composableBuilder(
    column: $table.muted,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get peerUserId => $composableBuilder(
    column: $table.peerUserId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get contact => $composableBuilder(
    column: $table.contact,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get bot => $composableBuilder(
    column: $table.bot,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get saved => $composableBuilder(
    column: $table.saved,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get rights => $composableBuilder(
    column: $table.rights,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $ChatSummariesAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatSummaries> {
  $ChatSummariesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  i0.GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  i0.GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  i0.GeneratedColumn<int> get avatarVersion => $composableBuilder(
    column: $table.avatarVersion,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get topMessage => $composableBuilder(
    column: $table.topMessage,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get unreadMentions => $composableBuilder(
    column: $table.unreadMentions,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get unreadReactions => $composableBuilder(
    column: $table.unreadReactions,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get readInboxMaxId => $composableBuilder(
    column: $table.readInboxMaxId,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get readOutboxMaxId => $composableBuilder(
    column: $table.readOutboxMaxId,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get markedUnread => $composableBuilder(
    column: $table.markedUnread,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get pinnedRank => $composableBuilder(
    column: $table.pinnedRank,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get folder =>
      $composableBuilder(column: $table.folder, builder: (column) => column);

  i0.GeneratedColumn<String> get draft =>
      $composableBuilder(column: $table.draft, builder: (column) => column);

  i0.GeneratedColumn<bool> get muted =>
      $composableBuilder(column: $table.muted, builder: (column) => column);

  i0.GeneratedColumn<int> get peerUserId => $composableBuilder(
    column: $table.peerUserId,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get contact =>
      $composableBuilder(column: $table.contact, builder: (column) => column);

  i0.GeneratedColumn<bool> get bot =>
      $composableBuilder(column: $table.bot, builder: (column) => column);

  i0.GeneratedColumn<bool> get saved =>
      $composableBuilder(column: $table.saved, builder: (column) => column);

  i0.GeneratedColumn<String> get rights =>
      $composableBuilder(column: $table.rights, builder: (column) => column);
}

class $ChatSummariesTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.ChatSummaries,
          i1.ChatSummaryRow,
          i1.$ChatSummariesFilterComposer,
          i1.$ChatSummariesOrderingComposer,
          i1.$ChatSummariesAnnotationComposer,
          $ChatSummariesCreateCompanionBuilder,
          $ChatSummariesUpdateCompanionBuilder,
          (
            i1.ChatSummaryRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.ChatSummaries,
              i1.ChatSummaryRow
            >,
          ),
          i1.ChatSummaryRow,
          i0.PrefetchHooks Function()
        > {
  $ChatSummariesTableManager(i0.GeneratedDatabase db, i1.ChatSummaries table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$ChatSummariesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$ChatSummariesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$ChatSummariesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> chatId = const i0.Value.absent(),
                i0.Value<String> title = const i0.Value.absent(),
                i0.Value<String> kind = const i0.Value.absent(),
                i0.Value<int?> avatarVersion = const i0.Value.absent(),
                i0.Value<String?> topMessage = const i0.Value.absent(),
                i0.Value<int> unreadCount = const i0.Value.absent(),
                i0.Value<int> unreadMentions = const i0.Value.absent(),
                i0.Value<int> unreadReactions = const i0.Value.absent(),
                i0.Value<int> readInboxMaxId = const i0.Value.absent(),
                i0.Value<int> readOutboxMaxId = const i0.Value.absent(),
                i0.Value<bool> markedUnread = const i0.Value.absent(),
                i0.Value<int?> pinnedRank = const i0.Value.absent(),
                i0.Value<int> folder = const i0.Value.absent(),
                i0.Value<String?> draft = const i0.Value.absent(),
                i0.Value<bool> muted = const i0.Value.absent(),
                i0.Value<int?> peerUserId = const i0.Value.absent(),
                i0.Value<bool> contact = const i0.Value.absent(),
                i0.Value<bool> bot = const i0.Value.absent(),
                i0.Value<bool> saved = const i0.Value.absent(),
                i0.Value<String?> rights = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.ChatSummariesCompanion(
                chatId: chatId,
                title: title,
                kind: kind,
                avatarVersion: avatarVersion,
                topMessage: topMessage,
                unreadCount: unreadCount,
                unreadMentions: unreadMentions,
                unreadReactions: unreadReactions,
                readInboxMaxId: readInboxMaxId,
                readOutboxMaxId: readOutboxMaxId,
                markedUnread: markedUnread,
                pinnedRank: pinnedRank,
                folder: folder,
                draft: draft,
                muted: muted,
                peerUserId: peerUserId,
                contact: contact,
                bot: bot,
                saved: saved,
                rights: rights,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                required String title,
                required String kind,
                i0.Value<int?> avatarVersion = const i0.Value.absent(),
                i0.Value<String?> topMessage = const i0.Value.absent(),
                required int unreadCount,
                required int unreadMentions,
                required int unreadReactions,
                required int readInboxMaxId,
                required int readOutboxMaxId,
                required bool markedUnread,
                i0.Value<int?> pinnedRank = const i0.Value.absent(),
                required int folder,
                i0.Value<String?> draft = const i0.Value.absent(),
                required bool muted,
                i0.Value<int?> peerUserId = const i0.Value.absent(),
                i0.Value<bool> contact = const i0.Value.absent(),
                i0.Value<bool> bot = const i0.Value.absent(),
                i0.Value<bool> saved = const i0.Value.absent(),
                i0.Value<String?> rights = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.ChatSummariesCompanion.insert(
                chatId: chatId,
                title: title,
                kind: kind,
                avatarVersion: avatarVersion,
                topMessage: topMessage,
                unreadCount: unreadCount,
                unreadMentions: unreadMentions,
                unreadReactions: unreadReactions,
                readInboxMaxId: readInboxMaxId,
                readOutboxMaxId: readOutboxMaxId,
                markedUnread: markedUnread,
                pinnedRank: pinnedRank,
                folder: folder,
                draft: draft,
                muted: muted,
                peerUserId: peerUserId,
                contact: contact,
                bot: bot,
                saved: saved,
                rights: rights,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ChatSummariesProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.ChatSummaries,
      i1.ChatSummaryRow,
      i1.$ChatSummariesFilterComposer,
      i1.$ChatSummariesOrderingComposer,
      i1.$ChatSummariesAnnotationComposer,
      $ChatSummariesCreateCompanionBuilder,
      $ChatSummariesUpdateCompanionBuilder,
      (
        i1.ChatSummaryRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.ChatSummaries,
          i1.ChatSummaryRow
        >,
      ),
      i1.ChatSummaryRow,
      i0.PrefetchHooks Function()
    >;
typedef $ChatFilterTableCreateCompanionBuilder =
    i1.ChatFilterTableCompanion Function({
      i0.Value<int> id,
      required int position,
      required String title,
      required int kinds,
      required bool excludeMuted,
      required bool excludeRead,
      required bool excludeArchived,
      required String alwaysChats,
      required String neverChats,
      required String pinnedChats,
    });
typedef $ChatFilterTableUpdateCompanionBuilder =
    i1.ChatFilterTableCompanion Function({
      i0.Value<int> id,
      i0.Value<int> position,
      i0.Value<String> title,
      i0.Value<int> kinds,
      i0.Value<bool> excludeMuted,
      i0.Value<bool> excludeRead,
      i0.Value<bool> excludeArchived,
      i0.Value<String> alwaysChats,
      i0.Value<String> neverChats,
      i0.Value<String> pinnedChats,
    });

class $ChatFilterTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatFilterTable> {
  $ChatFilterTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get kinds => $composableBuilder(
    column: $table.kinds,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get excludeMuted => $composableBuilder(
    column: $table.excludeMuted,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get excludeRead => $composableBuilder(
    column: $table.excludeRead,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get excludeArchived => $composableBuilder(
    column: $table.excludeArchived,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get alwaysChats => $composableBuilder(
    column: $table.alwaysChats,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get neverChats => $composableBuilder(
    column: $table.neverChats,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get pinnedChats => $composableBuilder(
    column: $table.pinnedChats,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $ChatFilterTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatFilterTable> {
  $ChatFilterTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get kinds => $composableBuilder(
    column: $table.kinds,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get excludeMuted => $composableBuilder(
    column: $table.excludeMuted,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get excludeRead => $composableBuilder(
    column: $table.excludeRead,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get excludeArchived => $composableBuilder(
    column: $table.excludeArchived,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get alwaysChats => $composableBuilder(
    column: $table.alwaysChats,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get neverChats => $composableBuilder(
    column: $table.neverChats,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get pinnedChats => $composableBuilder(
    column: $table.pinnedChats,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $ChatFilterTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.ChatFilterTable> {
  $ChatFilterTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  i0.GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  i0.GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  i0.GeneratedColumn<int> get kinds =>
      $composableBuilder(column: $table.kinds, builder: (column) => column);

  i0.GeneratedColumn<bool> get excludeMuted => $composableBuilder(
    column: $table.excludeMuted,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get excludeRead => $composableBuilder(
    column: $table.excludeRead,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get excludeArchived => $composableBuilder(
    column: $table.excludeArchived,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get alwaysChats => $composableBuilder(
    column: $table.alwaysChats,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get neverChats => $composableBuilder(
    column: $table.neverChats,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get pinnedChats => $composableBuilder(
    column: $table.pinnedChats,
    builder: (column) => column,
  );
}

class $ChatFilterTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.ChatFilterTable,
          i1.ChatFilterRow,
          i1.$ChatFilterTableFilterComposer,
          i1.$ChatFilterTableOrderingComposer,
          i1.$ChatFilterTableAnnotationComposer,
          $ChatFilterTableCreateCompanionBuilder,
          $ChatFilterTableUpdateCompanionBuilder,
          (
            i1.ChatFilterRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.ChatFilterTable,
              i1.ChatFilterRow
            >,
          ),
          i1.ChatFilterRow,
          i0.PrefetchHooks Function()
        > {
  $ChatFilterTableTableManager(
    i0.GeneratedDatabase db,
    i1.ChatFilterTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$ChatFilterTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$ChatFilterTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$ChatFilterTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<int> id = const i0.Value.absent(),
                i0.Value<int> position = const i0.Value.absent(),
                i0.Value<String> title = const i0.Value.absent(),
                i0.Value<int> kinds = const i0.Value.absent(),
                i0.Value<bool> excludeMuted = const i0.Value.absent(),
                i0.Value<bool> excludeRead = const i0.Value.absent(),
                i0.Value<bool> excludeArchived = const i0.Value.absent(),
                i0.Value<String> alwaysChats = const i0.Value.absent(),
                i0.Value<String> neverChats = const i0.Value.absent(),
                i0.Value<String> pinnedChats = const i0.Value.absent(),
              }) => i1.ChatFilterTableCompanion(
                id: id,
                position: position,
                title: title,
                kinds: kinds,
                excludeMuted: excludeMuted,
                excludeRead: excludeRead,
                excludeArchived: excludeArchived,
                alwaysChats: alwaysChats,
                neverChats: neverChats,
                pinnedChats: pinnedChats,
              ),
          createCompanionCallback:
              ({
                i0.Value<int> id = const i0.Value.absent(),
                required int position,
                required String title,
                required int kinds,
                required bool excludeMuted,
                required bool excludeRead,
                required bool excludeArchived,
                required String alwaysChats,
                required String neverChats,
                required String pinnedChats,
              }) => i1.ChatFilterTableCompanion.insert(
                id: id,
                position: position,
                title: title,
                kinds: kinds,
                excludeMuted: excludeMuted,
                excludeRead: excludeRead,
                excludeArchived: excludeArchived,
                alwaysChats: alwaysChats,
                neverChats: neverChats,
                pinnedChats: pinnedChats,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ChatFilterTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.ChatFilterTable,
      i1.ChatFilterRow,
      i1.$ChatFilterTableFilterComposer,
      i1.$ChatFilterTableOrderingComposer,
      i1.$ChatFilterTableAnnotationComposer,
      $ChatFilterTableCreateCompanionBuilder,
      $ChatFilterTableUpdateCompanionBuilder,
      (
        i1.ChatFilterRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.ChatFilterTable,
          i1.ChatFilterRow
        >,
      ),
      i1.ChatFilterRow,
      i0.PrefetchHooks Function()
    >;

class CachedMessages extends i0.Table
    with i0.TableInfo<CachedMessages, i1.MessageRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  CachedMessages(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _chatIdMeta = const i0.VerificationMeta(
    'chatId',
  );
  late final i0.GeneratedColumn<String> chatId = i0.GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (chat_id <> \'\')',
  );
  static const i0.VerificationMeta _idMeta = const i0.VerificationMeta('id');
  late final i0.GeneratedColumn<int> id = i0.GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _senderMeta = const i0.VerificationMeta(
    'sender',
  );
  late final i0.GeneratedColumn<String> sender = i0.GeneratedColumn<String>(
    'sender',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _createdAtMeta = const i0.VerificationMeta(
    'createdAt',
  );
  late final i0.GeneratedColumn<int> createdAt = i0.GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _updatedAtMeta = const i0.VerificationMeta(
    'updatedAt',
  );
  late final i0.GeneratedColumn<int> updatedAt = i0.GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _deletedMeta = const i0.VerificationMeta(
    'deleted',
  );
  late final i0.GeneratedColumn<bool> deleted = i0.GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE CHECK (deleted IN (0, 1))',
    defaultValue: const i0.CustomExpression('FALSE'),
  );
  static const i0.VerificationMeta _bodyMeta = const i0.VerificationMeta(
    'body',
  );
  late final i0.GeneratedColumn<String> body = i0.GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _reactionsMeta = const i0.VerificationMeta(
    'reactions',
  );
  late final i0.GeneratedColumn<i2.Uint8List> reactions =
      i0.GeneratedColumn<i2.Uint8List>(
        'reactions',
        aliasedName,
        true,
        type: i0.DriftSqlType.blob,
        requiredDuringInsert: false,
        $customConstraints: '',
      );
  static const i0.VerificationMeta _contentOpenedMeta =
      const i0.VerificationMeta('contentOpened');
  late final i0.GeneratedColumn<bool> contentOpened = i0.GeneratedColumn<bool>(
    'content_opened',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints:
        'NOT NULL DEFAULT FALSE CHECK (content_opened IN (0, 1))',
    defaultValue: const i0.CustomExpression('FALSE'),
  );
  static const i0.VerificationMeta _contentOpenedAtMeta =
      const i0.VerificationMeta('contentOpenedAt');
  late final i0.GeneratedColumn<int> contentOpenedAt = i0.GeneratedColumn<int>(
    'content_opened_at',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    chatId,
    id,
    sender,
    createdAt,
    updatedAt,
    deleted,
    body,
    reactions,
    contentOpened,
    contentOpenedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_messages';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.MessageRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('chat_id')) {
      context.handle(
        _chatIdMeta,
        chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sender')) {
      context.handle(
        _senderMeta,
        sender.isAcceptableOrUnknown(data['sender']!, _senderMeta),
      );
    } else if (isInserting) {
      context.missing(_senderMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('reactions')) {
      context.handle(
        _reactionsMeta,
        reactions.isAcceptableOrUnknown(data['reactions']!, _reactionsMeta),
      );
    }
    if (data.containsKey('content_opened')) {
      context.handle(
        _contentOpenedMeta,
        contentOpened.isAcceptableOrUnknown(
          data['content_opened']!,
          _contentOpenedMeta,
        ),
      );
    }
    if (data.containsKey('content_opened_at')) {
      context.handle(
        _contentOpenedAtMeta,
        contentOpenedAt.isAcceptableOrUnknown(
          data['content_opened_at']!,
          _contentOpenedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {chatId, id};
  @override
  i1.MessageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.MessageRow(
      chatId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sender: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}sender'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      body: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      reactions: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.blob,
        data['${effectivePrefix}reactions'],
      ),
      contentOpened: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}content_opened'],
      )!,
      contentOpenedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}content_opened_at'],
      ),
    );
  }

  @override
  CachedMessages createAlias(String alias) {
    return CachedMessages(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  List<String> get customConstraints => const ['PRIMARY KEY(chat_id, id)'];
  @override
  bool get dontWriteConstraints => true;
}

class MessageRow extends i0.DataClass implements i0.Insertable<i1.MessageRow> {
  /// The host's chat key.
  final String chatId;

  /// The message id in its chat.
  final int id;

  /// The message's sender.
  final String sender;

  /// When the message was made.
  final int createdAt;

  /// When the message last changed on the server.
  final int updatedAt;

  /// Whether the message is a tombstone.
  final bool deleted;

  /// The host's encoding of the rest of the message.
  final String body;

  /// The message's reactions, the bytes of `MessageReactionsCodec`; null
  /// without any, and for a row stored before the column was added (the
  /// next fetch of the message fills it). A host's step adds it to a table
  /// an older version made, at its end.
  final i2.Uint8List? reactions;

  /// Whether the message's media was played or viewed; false for a row
  /// stored before the column was added, until the message is fetched
  /// again. At the end, for the same reason.
  final bool contentOpened;

  /// When it was, by the server's clock, in microseconds; null while it was
  /// not, when nobody said when, and for a row stored before the column was
  /// added. Last, for the same reason.
  final int? contentOpenedAt;
  const MessageRow({
    required this.chatId,
    required this.id,
    required this.sender,
    required this.createdAt,
    required this.updatedAt,
    required this.deleted,
    required this.body,
    this.reactions,
    required this.contentOpened,
    this.contentOpenedAt,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['chat_id'] = i0.Variable<String>(chatId);
    map['id'] = i0.Variable<int>(id);
    map['sender'] = i0.Variable<String>(sender);
    map['created_at'] = i0.Variable<int>(createdAt);
    map['updated_at'] = i0.Variable<int>(updatedAt);
    map['deleted'] = i0.Variable<bool>(deleted);
    map['body'] = i0.Variable<String>(body);
    if (!nullToAbsent || reactions != null) {
      map['reactions'] = i0.Variable<i2.Uint8List>(reactions);
    }
    map['content_opened'] = i0.Variable<bool>(contentOpened);
    if (!nullToAbsent || contentOpenedAt != null) {
      map['content_opened_at'] = i0.Variable<int>(contentOpenedAt);
    }
    return map;
  }

  i1.CachedMessagesCompanion toCompanion(bool nullToAbsent) {
    return i1.CachedMessagesCompanion(
      chatId: i0.Value(chatId),
      id: i0.Value(id),
      sender: i0.Value(sender),
      createdAt: i0.Value(createdAt),
      updatedAt: i0.Value(updatedAt),
      deleted: i0.Value(deleted),
      body: i0.Value(body),
      reactions: reactions == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(reactions),
      contentOpened: i0.Value(contentOpened),
      contentOpenedAt: contentOpenedAt == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(contentOpenedAt),
    );
  }

  factory MessageRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return MessageRow(
      chatId: serializer.fromJson<String>(json['chat_id']),
      id: serializer.fromJson<int>(json['id']),
      sender: serializer.fromJson<String>(json['sender']),
      createdAt: serializer.fromJson<int>(json['created_at']),
      updatedAt: serializer.fromJson<int>(json['updated_at']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      body: serializer.fromJson<String>(json['body']),
      reactions: serializer.fromJson<i2.Uint8List?>(json['reactions']),
      contentOpened: serializer.fromJson<bool>(json['content_opened']),
      contentOpenedAt: serializer.fromJson<int?>(json['content_opened_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chat_id': serializer.toJson<String>(chatId),
      'id': serializer.toJson<int>(id),
      'sender': serializer.toJson<String>(sender),
      'created_at': serializer.toJson<int>(createdAt),
      'updated_at': serializer.toJson<int>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'body': serializer.toJson<String>(body),
      'reactions': serializer.toJson<i2.Uint8List?>(reactions),
      'content_opened': serializer.toJson<bool>(contentOpened),
      'content_opened_at': serializer.toJson<int?>(contentOpenedAt),
    };
  }

  i1.MessageRow copyWith({
    String? chatId,
    int? id,
    String? sender,
    int? createdAt,
    int? updatedAt,
    bool? deleted,
    String? body,
    i0.Value<i2.Uint8List?> reactions = const i0.Value.absent(),
    bool? contentOpened,
    i0.Value<int?> contentOpenedAt = const i0.Value.absent(),
  }) => i1.MessageRow(
    chatId: chatId ?? this.chatId,
    id: id ?? this.id,
    sender: sender ?? this.sender,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    body: body ?? this.body,
    reactions: reactions.present ? reactions.value : this.reactions,
    contentOpened: contentOpened ?? this.contentOpened,
    contentOpenedAt: contentOpenedAt.present
        ? contentOpenedAt.value
        : this.contentOpenedAt,
  );
  MessageRow copyWithCompanion(i1.CachedMessagesCompanion data) {
    return MessageRow(
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      id: data.id.present ? data.id.value : this.id,
      sender: data.sender.present ? data.sender.value : this.sender,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      body: data.body.present ? data.body.value : this.body,
      reactions: data.reactions.present ? data.reactions.value : this.reactions,
      contentOpened: data.contentOpened.present
          ? data.contentOpened.value
          : this.contentOpened,
      contentOpenedAt: data.contentOpenedAt.present
          ? data.contentOpenedAt.value
          : this.contentOpenedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MessageRow(')
          ..write('chatId: $chatId, ')
          ..write('id: $id, ')
          ..write('sender: $sender, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('body: $body, ')
          ..write('reactions: $reactions, ')
          ..write('contentOpened: $contentOpened, ')
          ..write('contentOpenedAt: $contentOpenedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    chatId,
    id,
    sender,
    createdAt,
    updatedAt,
    deleted,
    body,
    i0.$driftBlobEquality.hash(reactions),
    contentOpened,
    contentOpenedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.MessageRow &&
          other.chatId == this.chatId &&
          other.id == this.id &&
          other.sender == this.sender &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.body == this.body &&
          i0.$driftBlobEquality.equals(other.reactions, this.reactions) &&
          other.contentOpened == this.contentOpened &&
          other.contentOpenedAt == this.contentOpenedAt);
}

class CachedMessagesCompanion extends i0.UpdateCompanion<i1.MessageRow> {
  final i0.Value<String> chatId;
  final i0.Value<int> id;
  final i0.Value<String> sender;
  final i0.Value<int> createdAt;
  final i0.Value<int> updatedAt;
  final i0.Value<bool> deleted;
  final i0.Value<String> body;
  final i0.Value<i2.Uint8List?> reactions;
  final i0.Value<bool> contentOpened;
  final i0.Value<int?> contentOpenedAt;
  final i0.Value<int> rowid;
  const CachedMessagesCompanion({
    this.chatId = const i0.Value.absent(),
    this.id = const i0.Value.absent(),
    this.sender = const i0.Value.absent(),
    this.createdAt = const i0.Value.absent(),
    this.updatedAt = const i0.Value.absent(),
    this.deleted = const i0.Value.absent(),
    this.body = const i0.Value.absent(),
    this.reactions = const i0.Value.absent(),
    this.contentOpened = const i0.Value.absent(),
    this.contentOpenedAt = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  CachedMessagesCompanion.insert({
    required String chatId,
    required int id,
    required String sender,
    required int createdAt,
    required int updatedAt,
    this.deleted = const i0.Value.absent(),
    required String body,
    this.reactions = const i0.Value.absent(),
    this.contentOpened = const i0.Value.absent(),
    this.contentOpenedAt = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : chatId = i0.Value(chatId),
       id = i0.Value(id),
       sender = i0.Value(sender),
       createdAt = i0.Value(createdAt),
       updatedAt = i0.Value(updatedAt),
       body = i0.Value(body);
  static i0.Insertable<i1.MessageRow> custom({
    i0.Expression<String>? chatId,
    i0.Expression<int>? id,
    i0.Expression<String>? sender,
    i0.Expression<int>? createdAt,
    i0.Expression<int>? updatedAt,
    i0.Expression<bool>? deleted,
    i0.Expression<String>? body,
    i0.Expression<i2.Uint8List>? reactions,
    i0.Expression<bool>? contentOpened,
    i0.Expression<int>? contentOpenedAt,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (id != null) 'id': id,
      if (sender != null) 'sender': sender,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (body != null) 'body': body,
      if (reactions != null) 'reactions': reactions,
      if (contentOpened != null) 'content_opened': contentOpened,
      if (contentOpenedAt != null) 'content_opened_at': contentOpenedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.CachedMessagesCompanion copyWith({
    i0.Value<String>? chatId,
    i0.Value<int>? id,
    i0.Value<String>? sender,
    i0.Value<int>? createdAt,
    i0.Value<int>? updatedAt,
    i0.Value<bool>? deleted,
    i0.Value<String>? body,
    i0.Value<i2.Uint8List?>? reactions,
    i0.Value<bool>? contentOpened,
    i0.Value<int?>? contentOpenedAt,
    i0.Value<int>? rowid,
  }) {
    return i1.CachedMessagesCompanion(
      chatId: chatId ?? this.chatId,
      id: id ?? this.id,
      sender: sender ?? this.sender,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      body: body ?? this.body,
      reactions: reactions ?? this.reactions,
      contentOpened: contentOpened ?? this.contentOpened,
      contentOpenedAt: contentOpenedAt ?? this.contentOpenedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (chatId.present) {
      map['chat_id'] = i0.Variable<String>(chatId.value);
    }
    if (id.present) {
      map['id'] = i0.Variable<int>(id.value);
    }
    if (sender.present) {
      map['sender'] = i0.Variable<String>(sender.value);
    }
    if (createdAt.present) {
      map['created_at'] = i0.Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = i0.Variable<int>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = i0.Variable<bool>(deleted.value);
    }
    if (body.present) {
      map['body'] = i0.Variable<String>(body.value);
    }
    if (reactions.present) {
      map['reactions'] = i0.Variable<i2.Uint8List>(reactions.value);
    }
    if (contentOpened.present) {
      map['content_opened'] = i0.Variable<bool>(contentOpened.value);
    }
    if (contentOpenedAt.present) {
      map['content_opened_at'] = i0.Variable<int>(contentOpenedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessagesCompanion(')
          ..write('chatId: $chatId, ')
          ..write('id: $id, ')
          ..write('sender: $sender, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('body: $body, ')
          ..write('reactions: $reactions, ')
          ..write('contentOpened: $contentOpened, ')
          ..write('contentOpenedAt: $contentOpenedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

i0.Index get cachedMessagesUpdated => i0.Index(
  'cached_messages_updated',
  'CREATE INDEX IF NOT EXISTS cached_messages_updated ON cached_messages (chat_id, updated_at)',
);

class CompleteSpans extends i0.Table
    with i0.TableInfo<CompleteSpans, i1.SpanRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  CompleteSpans(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _chatIdMeta = const i0.VerificationMeta(
    'chatId',
  );
  late final i0.GeneratedColumn<String> chatId = i0.GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (chat_id <> \'\')',
  );
  static const i0.VerificationMeta _fromIdMeta = const i0.VerificationMeta(
    'fromId',
  );
  late final i0.GeneratedColumn<int> fromId = i0.GeneratedColumn<int>(
    'from_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _toIdMeta = const i0.VerificationMeta(
    'toId',
  );
  late final i0.GeneratedColumn<int> toId = i0.GeneratedColumn<int>(
    'to_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (to_id >= from_id)',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [chatId, fromId, toId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'complete_spans';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.SpanRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('chat_id')) {
      context.handle(
        _chatIdMeta,
        chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('from_id')) {
      context.handle(
        _fromIdMeta,
        fromId.isAcceptableOrUnknown(data['from_id']!, _fromIdMeta),
      );
    } else if (isInserting) {
      context.missing(_fromIdMeta);
    }
    if (data.containsKey('to_id')) {
      context.handle(
        _toIdMeta,
        toId.isAcceptableOrUnknown(data['to_id']!, _toIdMeta),
      );
    } else if (isInserting) {
      context.missing(_toIdMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {chatId, fromId};
  @override
  i1.SpanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.SpanRow(
      chatId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      fromId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}from_id'],
      )!,
      toId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}to_id'],
      )!,
    );
  }

  @override
  CompleteSpans createAlias(String alias) {
    return CompleteSpans(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  List<String> get customConstraints => const ['PRIMARY KEY(chat_id, from_id)'];
  @override
  bool get dontWriteConstraints => true;
}

class SpanRow extends i0.DataClass implements i0.Insertable<i1.SpanRow> {
  /// The host's chat key.
  final String chatId;

  /// The first id of the span.
  final int fromId;

  /// The last id of the span.
  final int toId;
  const SpanRow({
    required this.chatId,
    required this.fromId,
    required this.toId,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['chat_id'] = i0.Variable<String>(chatId);
    map['from_id'] = i0.Variable<int>(fromId);
    map['to_id'] = i0.Variable<int>(toId);
    return map;
  }

  i1.CompleteSpansCompanion toCompanion(bool nullToAbsent) {
    return i1.CompleteSpansCompanion(
      chatId: i0.Value(chatId),
      fromId: i0.Value(fromId),
      toId: i0.Value(toId),
    );
  }

  factory SpanRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return SpanRow(
      chatId: serializer.fromJson<String>(json['chat_id']),
      fromId: serializer.fromJson<int>(json['from_id']),
      toId: serializer.fromJson<int>(json['to_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chat_id': serializer.toJson<String>(chatId),
      'from_id': serializer.toJson<int>(fromId),
      'to_id': serializer.toJson<int>(toId),
    };
  }

  i1.SpanRow copyWith({String? chatId, int? fromId, int? toId}) => i1.SpanRow(
    chatId: chatId ?? this.chatId,
    fromId: fromId ?? this.fromId,
    toId: toId ?? this.toId,
  );
  SpanRow copyWithCompanion(i1.CompleteSpansCompanion data) {
    return SpanRow(
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      fromId: data.fromId.present ? data.fromId.value : this.fromId,
      toId: data.toId.present ? data.toId.value : this.toId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SpanRow(')
          ..write('chatId: $chatId, ')
          ..write('fromId: $fromId, ')
          ..write('toId: $toId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(chatId, fromId, toId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.SpanRow &&
          other.chatId == this.chatId &&
          other.fromId == this.fromId &&
          other.toId == this.toId);
}

class CompleteSpansCompanion extends i0.UpdateCompanion<i1.SpanRow> {
  final i0.Value<String> chatId;
  final i0.Value<int> fromId;
  final i0.Value<int> toId;
  final i0.Value<int> rowid;
  const CompleteSpansCompanion({
    this.chatId = const i0.Value.absent(),
    this.fromId = const i0.Value.absent(),
    this.toId = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  CompleteSpansCompanion.insert({
    required String chatId,
    required int fromId,
    required int toId,
    this.rowid = const i0.Value.absent(),
  }) : chatId = i0.Value(chatId),
       fromId = i0.Value(fromId),
       toId = i0.Value(toId);
  static i0.Insertable<i1.SpanRow> custom({
    i0.Expression<String>? chatId,
    i0.Expression<int>? fromId,
    i0.Expression<int>? toId,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (fromId != null) 'from_id': fromId,
      if (toId != null) 'to_id': toId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.CompleteSpansCompanion copyWith({
    i0.Value<String>? chatId,
    i0.Value<int>? fromId,
    i0.Value<int>? toId,
    i0.Value<int>? rowid,
  }) {
    return i1.CompleteSpansCompanion(
      chatId: chatId ?? this.chatId,
      fromId: fromId ?? this.fromId,
      toId: toId ?? this.toId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (chatId.present) {
      map['chat_id'] = i0.Variable<String>(chatId.value);
    }
    if (fromId.present) {
      map['from_id'] = i0.Variable<int>(fromId.value);
    }
    if (toId.present) {
      map['to_id'] = i0.Variable<int>(toId.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CompleteSpansCompanion(')
          ..write('chatId: $chatId, ')
          ..write('fromId: $fromId, ')
          ..write('toId: $toId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ChatBounds extends i0.Table with i0.TableInfo<ChatBounds, i1.BoundsRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  ChatBounds(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _chatIdMeta = const i0.VerificationMeta(
    'chatId',
  );
  late final i0.GeneratedColumn<String> chatId = i0.GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (chat_id <> \'\')',
  );
  static const i0.VerificationMeta _oldestIdMeta = const i0.VerificationMeta(
    'oldestId',
  );
  late final i0.GeneratedColumn<int> oldestId = i0.GeneratedColumn<int>(
    'oldest_id',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _newestIdMeta = const i0.VerificationMeta(
    'newestId',
  );
  late final i0.GeneratedColumn<int> newestId = i0.GeneratedColumn<int>(
    'newest_id',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _reachedOldestMeta =
      const i0.VerificationMeta('reachedOldest');
  late final i0.GeneratedColumn<bool> reachedOldest = i0.GeneratedColumn<bool>(
    'reached_oldest',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (reached_oldest IN (0, 1))',
  );
  static const i0.VerificationMeta _reachedNewestMeta =
      const i0.VerificationMeta('reachedNewest');
  late final i0.GeneratedColumn<bool> reachedNewest = i0.GeneratedColumn<bool>(
    'reached_newest',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (reached_newest IN (0, 1))',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    chatId,
    oldestId,
    newestId,
    reachedOldest,
    reachedNewest,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chat_bounds';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.BoundsRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('chat_id')) {
      context.handle(
        _chatIdMeta,
        chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('oldest_id')) {
      context.handle(
        _oldestIdMeta,
        oldestId.isAcceptableOrUnknown(data['oldest_id']!, _oldestIdMeta),
      );
    }
    if (data.containsKey('newest_id')) {
      context.handle(
        _newestIdMeta,
        newestId.isAcceptableOrUnknown(data['newest_id']!, _newestIdMeta),
      );
    }
    if (data.containsKey('reached_oldest')) {
      context.handle(
        _reachedOldestMeta,
        reachedOldest.isAcceptableOrUnknown(
          data['reached_oldest']!,
          _reachedOldestMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reachedOldestMeta);
    }
    if (data.containsKey('reached_newest')) {
      context.handle(
        _reachedNewestMeta,
        reachedNewest.isAcceptableOrUnknown(
          data['reached_newest']!,
          _reachedNewestMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reachedNewestMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {chatId};
  @override
  i1.BoundsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.BoundsRow(
      chatId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      oldestId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}oldest_id'],
      ),
      newestId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}newest_id'],
      ),
      reachedOldest: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}reached_oldest'],
      )!,
      reachedNewest: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}reached_newest'],
      )!,
    );
  }

  @override
  ChatBounds createAlias(String alias) {
    return ChatBounds(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  bool get dontWriteConstraints => true;
}

class BoundsRow extends i0.DataClass implements i0.Insertable<i1.BoundsRow> {
  /// The host's chat key.
  final String chatId;

  /// The oldest id known.
  final int? oldestId;

  /// The newest id known.
  final int? newestId;

  /// Whether the oldest end of the chat was reached.
  final bool reachedOldest;

  /// Whether the newest end of the chat was reached.
  final bool reachedNewest;
  const BoundsRow({
    required this.chatId,
    this.oldestId,
    this.newestId,
    required this.reachedOldest,
    required this.reachedNewest,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['chat_id'] = i0.Variable<String>(chatId);
    if (!nullToAbsent || oldestId != null) {
      map['oldest_id'] = i0.Variable<int>(oldestId);
    }
    if (!nullToAbsent || newestId != null) {
      map['newest_id'] = i0.Variable<int>(newestId);
    }
    map['reached_oldest'] = i0.Variable<bool>(reachedOldest);
    map['reached_newest'] = i0.Variable<bool>(reachedNewest);
    return map;
  }

  i1.ChatBoundsCompanion toCompanion(bool nullToAbsent) {
    return i1.ChatBoundsCompanion(
      chatId: i0.Value(chatId),
      oldestId: oldestId == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(oldestId),
      newestId: newestId == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(newestId),
      reachedOldest: i0.Value(reachedOldest),
      reachedNewest: i0.Value(reachedNewest),
    );
  }

  factory BoundsRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return BoundsRow(
      chatId: serializer.fromJson<String>(json['chat_id']),
      oldestId: serializer.fromJson<int?>(json['oldest_id']),
      newestId: serializer.fromJson<int?>(json['newest_id']),
      reachedOldest: serializer.fromJson<bool>(json['reached_oldest']),
      reachedNewest: serializer.fromJson<bool>(json['reached_newest']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chat_id': serializer.toJson<String>(chatId),
      'oldest_id': serializer.toJson<int?>(oldestId),
      'newest_id': serializer.toJson<int?>(newestId),
      'reached_oldest': serializer.toJson<bool>(reachedOldest),
      'reached_newest': serializer.toJson<bool>(reachedNewest),
    };
  }

  i1.BoundsRow copyWith({
    String? chatId,
    i0.Value<int?> oldestId = const i0.Value.absent(),
    i0.Value<int?> newestId = const i0.Value.absent(),
    bool? reachedOldest,
    bool? reachedNewest,
  }) => i1.BoundsRow(
    chatId: chatId ?? this.chatId,
    oldestId: oldestId.present ? oldestId.value : this.oldestId,
    newestId: newestId.present ? newestId.value : this.newestId,
    reachedOldest: reachedOldest ?? this.reachedOldest,
    reachedNewest: reachedNewest ?? this.reachedNewest,
  );
  BoundsRow copyWithCompanion(i1.ChatBoundsCompanion data) {
    return BoundsRow(
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      oldestId: data.oldestId.present ? data.oldestId.value : this.oldestId,
      newestId: data.newestId.present ? data.newestId.value : this.newestId,
      reachedOldest: data.reachedOldest.present
          ? data.reachedOldest.value
          : this.reachedOldest,
      reachedNewest: data.reachedNewest.present
          ? data.reachedNewest.value
          : this.reachedNewest,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BoundsRow(')
          ..write('chatId: $chatId, ')
          ..write('oldestId: $oldestId, ')
          ..write('newestId: $newestId, ')
          ..write('reachedOldest: $reachedOldest, ')
          ..write('reachedNewest: $reachedNewest')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(chatId, oldestId, newestId, reachedOldest, reachedNewest);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.BoundsRow &&
          other.chatId == this.chatId &&
          other.oldestId == this.oldestId &&
          other.newestId == this.newestId &&
          other.reachedOldest == this.reachedOldest &&
          other.reachedNewest == this.reachedNewest);
}

class ChatBoundsCompanion extends i0.UpdateCompanion<i1.BoundsRow> {
  final i0.Value<String> chatId;
  final i0.Value<int?> oldestId;
  final i0.Value<int?> newestId;
  final i0.Value<bool> reachedOldest;
  final i0.Value<bool> reachedNewest;
  final i0.Value<int> rowid;
  const ChatBoundsCompanion({
    this.chatId = const i0.Value.absent(),
    this.oldestId = const i0.Value.absent(),
    this.newestId = const i0.Value.absent(),
    this.reachedOldest = const i0.Value.absent(),
    this.reachedNewest = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  ChatBoundsCompanion.insert({
    required String chatId,
    this.oldestId = const i0.Value.absent(),
    this.newestId = const i0.Value.absent(),
    required bool reachedOldest,
    required bool reachedNewest,
    this.rowid = const i0.Value.absent(),
  }) : chatId = i0.Value(chatId),
       reachedOldest = i0.Value(reachedOldest),
       reachedNewest = i0.Value(reachedNewest);
  static i0.Insertable<i1.BoundsRow> custom({
    i0.Expression<String>? chatId,
    i0.Expression<int>? oldestId,
    i0.Expression<int>? newestId,
    i0.Expression<bool>? reachedOldest,
    i0.Expression<bool>? reachedNewest,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (oldestId != null) 'oldest_id': oldestId,
      if (newestId != null) 'newest_id': newestId,
      if (reachedOldest != null) 'reached_oldest': reachedOldest,
      if (reachedNewest != null) 'reached_newest': reachedNewest,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.ChatBoundsCompanion copyWith({
    i0.Value<String>? chatId,
    i0.Value<int?>? oldestId,
    i0.Value<int?>? newestId,
    i0.Value<bool>? reachedOldest,
    i0.Value<bool>? reachedNewest,
    i0.Value<int>? rowid,
  }) {
    return i1.ChatBoundsCompanion(
      chatId: chatId ?? this.chatId,
      oldestId: oldestId ?? this.oldestId,
      newestId: newestId ?? this.newestId,
      reachedOldest: reachedOldest ?? this.reachedOldest,
      reachedNewest: reachedNewest ?? this.reachedNewest,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (chatId.present) {
      map['chat_id'] = i0.Variable<String>(chatId.value);
    }
    if (oldestId.present) {
      map['oldest_id'] = i0.Variable<int>(oldestId.value);
    }
    if (newestId.present) {
      map['newest_id'] = i0.Variable<int>(newestId.value);
    }
    if (reachedOldest.present) {
      map['reached_oldest'] = i0.Variable<bool>(reachedOldest.value);
    }
    if (reachedNewest.present) {
      map['reached_newest'] = i0.Variable<bool>(reachedNewest.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatBoundsCompanion(')
          ..write('chatId: $chatId, ')
          ..write('oldestId: $oldestId, ')
          ..write('newestId: $newestId, ')
          ..write('reachedOldest: $reachedOldest, ')
          ..write('reachedNewest: $reachedNewest, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class CatchUpCursors extends i0.Table
    with i0.TableInfo<CatchUpCursors, i1.CursorRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  CatchUpCursors(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _chatIdMeta = const i0.VerificationMeta(
    'chatId',
  );
  late final i0.GeneratedColumn<String> chatId = i0.GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (chat_id <> \'\')',
  );
  static const i0.VerificationMeta _cursorMeta = const i0.VerificationMeta(
    'cursor',
  );
  late final i0.GeneratedColumn<String> cursor = i0.GeneratedColumn<String>(
    'cursor',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [chatId, cursor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catch_up_cursors';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.CursorRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('chat_id')) {
      context.handle(
        _chatIdMeta,
        chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('cursor')) {
      context.handle(
        _cursorMeta,
        cursor.isAcceptableOrUnknown(data['cursor']!, _cursorMeta),
      );
    } else if (isInserting) {
      context.missing(_cursorMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {chatId};
  @override
  i1.CursorRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.CursorRow(
      chatId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}cursor'],
      )!,
    );
  }

  @override
  CatchUpCursors createAlias(String alias) {
    return CatchUpCursors(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  bool get dontWriteConstraints => true;
}

class CursorRow extends i0.DataClass implements i0.Insertable<i1.CursorRow> {
  /// The host's chat key.
  final String chatId;

  /// The server's cursor, never read by the cache.
  final String cursor;
  const CursorRow({required this.chatId, required this.cursor});
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['chat_id'] = i0.Variable<String>(chatId);
    map['cursor'] = i0.Variable<String>(cursor);
    return map;
  }

  i1.CatchUpCursorsCompanion toCompanion(bool nullToAbsent) {
    return i1.CatchUpCursorsCompanion(
      chatId: i0.Value(chatId),
      cursor: i0.Value(cursor),
    );
  }

  factory CursorRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return CursorRow(
      chatId: serializer.fromJson<String>(json['chat_id']),
      cursor: serializer.fromJson<String>(json['cursor']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chat_id': serializer.toJson<String>(chatId),
      'cursor': serializer.toJson<String>(cursor),
    };
  }

  i1.CursorRow copyWith({String? chatId, String? cursor}) => i1.CursorRow(
    chatId: chatId ?? this.chatId,
    cursor: cursor ?? this.cursor,
  );
  CursorRow copyWithCompanion(i1.CatchUpCursorsCompanion data) {
    return CursorRow(
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CursorRow(')
          ..write('chatId: $chatId, ')
          ..write('cursor: $cursor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(chatId, cursor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.CursorRow &&
          other.chatId == this.chatId &&
          other.cursor == this.cursor);
}

class CatchUpCursorsCompanion extends i0.UpdateCompanion<i1.CursorRow> {
  final i0.Value<String> chatId;
  final i0.Value<String> cursor;
  final i0.Value<int> rowid;
  const CatchUpCursorsCompanion({
    this.chatId = const i0.Value.absent(),
    this.cursor = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  CatchUpCursorsCompanion.insert({
    required String chatId,
    required String cursor,
    this.rowid = const i0.Value.absent(),
  }) : chatId = i0.Value(chatId),
       cursor = i0.Value(cursor);
  static i0.Insertable<i1.CursorRow> custom({
    i0.Expression<String>? chatId,
    i0.Expression<String>? cursor,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (cursor != null) 'cursor': cursor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.CatchUpCursorsCompanion copyWith({
    i0.Value<String>? chatId,
    i0.Value<String>? cursor,
    i0.Value<int>? rowid,
  }) {
    return i1.CatchUpCursorsCompanion(
      chatId: chatId ?? this.chatId,
      cursor: cursor ?? this.cursor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (chatId.present) {
      map['chat_id'] = i0.Variable<String>(chatId.value);
    }
    if (cursor.present) {
      map['cursor'] = i0.Variable<String>(cursor.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CatchUpCursorsCompanion(')
          ..write('chatId: $chatId, ')
          ..write('cursor: $cursor, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class SyncStateTable extends i0.Table
    with i0.TableInfo<SyncStateTable, i1.SyncStateRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  SyncStateTable(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _idMeta = const i0.VerificationMeta('id');
  late final i0.GeneratedColumn<int> id = i0.GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (id = 0)',
  );
  static const i0.VerificationMeta _ptsMeta = const i0.VerificationMeta('pts');
  late final i0.GeneratedColumn<int> pts = i0.GeneratedColumn<int>(
    'pts',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (pts >= 0)',
  );
  static const i0.VerificationMeta _serverDateMeta = const i0.VerificationMeta(
    'serverDate',
  );
  late final i0.GeneratedColumn<int> serverDate = i0.GeneratedColumn<int>(
    'server_date',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [id, pts, serverDate];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.SyncStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pts')) {
      context.handle(
        _ptsMeta,
        pts.isAcceptableOrUnknown(data['pts']!, _ptsMeta),
      );
    } else if (isInserting) {
      context.missing(_ptsMeta);
    }
    if (data.containsKey('server_date')) {
      context.handle(
        _serverDateMeta,
        serverDate.isAcceptableOrUnknown(data['server_date']!, _serverDateMeta),
      );
    } else if (isInserting) {
      context.missing(_serverDateMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {id};
  @override
  i1.SyncStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.SyncStateRow(
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      pts: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}pts'],
      )!,
      serverDate: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}server_date'],
      )!,
    );
  }

  @override
  SyncStateTable createAlias(String alias) {
    return SyncStateTable(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  bool get dontWriteConstraints => true;
}

class SyncStateRow extends i0.DataClass
    implements i0.Insertable<i1.SyncStateRow> {
  /// Always 0: the table holds one row.
  final int id;

  /// The cursor of the last change applied.
  final int pts;

  /// The server's time at that place.
  final int serverDate;
  const SyncStateRow({
    required this.id,
    required this.pts,
    required this.serverDate,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['id'] = i0.Variable<int>(id);
    map['pts'] = i0.Variable<int>(pts);
    map['server_date'] = i0.Variable<int>(serverDate);
    return map;
  }

  i1.SyncStateTableCompanion toCompanion(bool nullToAbsent) {
    return i1.SyncStateTableCompanion(
      id: i0.Value(id),
      pts: i0.Value(pts),
      serverDate: i0.Value(serverDate),
    );
  }

  factory SyncStateRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return SyncStateRow(
      id: serializer.fromJson<int>(json['id']),
      pts: serializer.fromJson<int>(json['pts']),
      serverDate: serializer.fromJson<int>(json['server_date']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'pts': serializer.toJson<int>(pts),
      'server_date': serializer.toJson<int>(serverDate),
    };
  }

  i1.SyncStateRow copyWith({int? id, int? pts, int? serverDate}) =>
      i1.SyncStateRow(
        id: id ?? this.id,
        pts: pts ?? this.pts,
        serverDate: serverDate ?? this.serverDate,
      );
  SyncStateRow copyWithCompanion(i1.SyncStateTableCompanion data) {
    return SyncStateRow(
      id: data.id.present ? data.id.value : this.id,
      pts: data.pts.present ? data.pts.value : this.pts,
      serverDate: data.serverDate.present
          ? data.serverDate.value
          : this.serverDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateRow(')
          ..write('id: $id, ')
          ..write('pts: $pts, ')
          ..write('serverDate: $serverDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, pts, serverDate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.SyncStateRow &&
          other.id == this.id &&
          other.pts == this.pts &&
          other.serverDate == this.serverDate);
}

class SyncStateTableCompanion extends i0.UpdateCompanion<i1.SyncStateRow> {
  final i0.Value<int> id;
  final i0.Value<int> pts;
  final i0.Value<int> serverDate;
  const SyncStateTableCompanion({
    this.id = const i0.Value.absent(),
    this.pts = const i0.Value.absent(),
    this.serverDate = const i0.Value.absent(),
  });
  SyncStateTableCompanion.insert({
    this.id = const i0.Value.absent(),
    required int pts,
    required int serverDate,
  }) : pts = i0.Value(pts),
       serverDate = i0.Value(serverDate);
  static i0.Insertable<i1.SyncStateRow> custom({
    i0.Expression<int>? id,
    i0.Expression<int>? pts,
    i0.Expression<int>? serverDate,
  }) {
    return i0.RawValuesInsertable({
      if (id != null) 'id': id,
      if (pts != null) 'pts': pts,
      if (serverDate != null) 'server_date': serverDate,
    });
  }

  i1.SyncStateTableCompanion copyWith({
    i0.Value<int>? id,
    i0.Value<int>? pts,
    i0.Value<int>? serverDate,
  }) {
    return i1.SyncStateTableCompanion(
      id: id ?? this.id,
      pts: pts ?? this.pts,
      serverDate: serverDate ?? this.serverDate,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (id.present) {
      map['id'] = i0.Variable<int>(id.value);
    }
    if (pts.present) {
      map['pts'] = i0.Variable<int>(pts.value);
    }
    if (serverDate.present) {
      map['server_date'] = i0.Variable<int>(serverDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateTableCompanion(')
          ..write('id: $id, ')
          ..write('pts: $pts, ')
          ..write('serverDate: $serverDate')
          ..write(')'))
        .toString();
  }
}

class ChatSummaries extends i0.Table
    with i0.TableInfo<ChatSummaries, i1.ChatSummaryRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  ChatSummaries(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _chatIdMeta = const i0.VerificationMeta(
    'chatId',
  );
  late final i0.GeneratedColumn<String> chatId = i0.GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (chat_id <> \'\')',
  );
  static const i0.VerificationMeta _titleMeta = const i0.VerificationMeta(
    'title',
  );
  late final i0.GeneratedColumn<String> title = i0.GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _kindMeta = const i0.VerificationMeta(
    'kind',
  );
  late final i0.GeneratedColumn<String> kind = i0.GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (kind IN (\'direct\', \'group\', \'channel\'))',
  );
  static const i0.VerificationMeta _avatarVersionMeta =
      const i0.VerificationMeta('avatarVersion');
  late final i0.GeneratedColumn<int> avatarVersion = i0.GeneratedColumn<int>(
    'avatar_version',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _topMessageMeta = const i0.VerificationMeta(
    'topMessage',
  );
  late final i0.GeneratedColumn<String> topMessage = i0.GeneratedColumn<String>(
    'top_message',
    aliasedName,
    true,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'CHECK (top_message IS NULL OR json_valid(top_message))',
  );
  static const i0.VerificationMeta _unreadCountMeta = const i0.VerificationMeta(
    'unreadCount',
  );
  late final i0.GeneratedColumn<int> unreadCount = i0.GeneratedColumn<int>(
    'unread_count',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (unread_count >= 0)',
  );
  static const i0.VerificationMeta _unreadMentionsMeta =
      const i0.VerificationMeta('unreadMentions');
  late final i0.GeneratedColumn<int> unreadMentions = i0.GeneratedColumn<int>(
    'unread_mentions',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (unread_mentions >= 0)',
  );
  static const i0.VerificationMeta _unreadReactionsMeta =
      const i0.VerificationMeta('unreadReactions');
  late final i0.GeneratedColumn<int> unreadReactions = i0.GeneratedColumn<int>(
    'unread_reactions',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (unread_reactions >= 0)',
  );
  static const i0.VerificationMeta _readInboxMaxIdMeta =
      const i0.VerificationMeta('readInboxMaxId');
  late final i0.GeneratedColumn<int> readInboxMaxId = i0.GeneratedColumn<int>(
    'read_inbox_max_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (read_inbox_max_id >= 0)',
  );
  static const i0.VerificationMeta _readOutboxMaxIdMeta =
      const i0.VerificationMeta('readOutboxMaxId');
  late final i0.GeneratedColumn<int> readOutboxMaxId = i0.GeneratedColumn<int>(
    'read_outbox_max_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (read_outbox_max_id >= 0)',
  );
  static const i0.VerificationMeta _markedUnreadMeta =
      const i0.VerificationMeta('markedUnread');
  late final i0.GeneratedColumn<bool> markedUnread = i0.GeneratedColumn<bool>(
    'marked_unread',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (marked_unread IN (0, 1))',
  );
  static const i0.VerificationMeta _pinnedRankMeta = const i0.VerificationMeta(
    'pinnedRank',
  );
  late final i0.GeneratedColumn<int> pinnedRank = i0.GeneratedColumn<int>(
    'pinned_rank',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (pinned_rank IS NULL OR pinned_rank >= 0)',
  );
  static const i0.VerificationMeta _folderMeta = const i0.VerificationMeta(
    'folder',
  );
  late final i0.GeneratedColumn<int> folder = i0.GeneratedColumn<int>(
    'folder',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _draftMeta = const i0.VerificationMeta(
    'draft',
  );
  late final i0.GeneratedColumn<String> draft = i0.GeneratedColumn<String>(
    'draft',
    aliasedName,
    true,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (draft IS NULL OR json_valid(draft))',
  );
  static const i0.VerificationMeta _mutedMeta = const i0.VerificationMeta(
    'muted',
  );
  late final i0.GeneratedColumn<bool> muted = i0.GeneratedColumn<bool>(
    'muted',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (muted IN (0, 1))',
  );
  static const i0.VerificationMeta _peerUserIdMeta = const i0.VerificationMeta(
    'peerUserId',
  );
  late final i0.GeneratedColumn<int> peerUserId = i0.GeneratedColumn<int>(
    'peer_user_id',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _contactMeta = const i0.VerificationMeta(
    'contact',
  );
  late final i0.GeneratedColumn<bool> contact = i0.GeneratedColumn<bool>(
    'contact',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE CHECK (contact IN (0, 1))',
    defaultValue: const i0.CustomExpression('FALSE'),
  );
  static const i0.VerificationMeta _botMeta = const i0.VerificationMeta('bot');
  late final i0.GeneratedColumn<bool> bot = i0.GeneratedColumn<bool>(
    'bot',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE CHECK (bot IN (0, 1))',
    defaultValue: const i0.CustomExpression('FALSE'),
  );
  static const i0.VerificationMeta _savedMeta = const i0.VerificationMeta(
    'saved',
  );
  late final i0.GeneratedColumn<bool> saved = i0.GeneratedColumn<bool>(
    'saved',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE CHECK (saved IN (0, 1))',
    defaultValue: const i0.CustomExpression('FALSE'),
  );
  static const i0.VerificationMeta _rightsMeta = const i0.VerificationMeta(
    'rights',
  );
  late final i0.GeneratedColumn<String> rights = i0.GeneratedColumn<String>(
    'rights',
    aliasedName,
    true,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    chatId,
    title,
    kind,
    avatarVersion,
    topMessage,
    unreadCount,
    unreadMentions,
    unreadReactions,
    readInboxMaxId,
    readOutboxMaxId,
    markedUnread,
    pinnedRank,
    folder,
    draft,
    muted,
    peerUserId,
    contact,
    bot,
    saved,
    rights,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chat_summaries';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.ChatSummaryRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('chat_id')) {
      context.handle(
        _chatIdMeta,
        chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('avatar_version')) {
      context.handle(
        _avatarVersionMeta,
        avatarVersion.isAcceptableOrUnknown(
          data['avatar_version']!,
          _avatarVersionMeta,
        ),
      );
    }
    if (data.containsKey('top_message')) {
      context.handle(
        _topMessageMeta,
        topMessage.isAcceptableOrUnknown(data['top_message']!, _topMessageMeta),
      );
    }
    if (data.containsKey('unread_count')) {
      context.handle(
        _unreadCountMeta,
        unreadCount.isAcceptableOrUnknown(
          data['unread_count']!,
          _unreadCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_unreadCountMeta);
    }
    if (data.containsKey('unread_mentions')) {
      context.handle(
        _unreadMentionsMeta,
        unreadMentions.isAcceptableOrUnknown(
          data['unread_mentions']!,
          _unreadMentionsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_unreadMentionsMeta);
    }
    if (data.containsKey('unread_reactions')) {
      context.handle(
        _unreadReactionsMeta,
        unreadReactions.isAcceptableOrUnknown(
          data['unread_reactions']!,
          _unreadReactionsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_unreadReactionsMeta);
    }
    if (data.containsKey('read_inbox_max_id')) {
      context.handle(
        _readInboxMaxIdMeta,
        readInboxMaxId.isAcceptableOrUnknown(
          data['read_inbox_max_id']!,
          _readInboxMaxIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readInboxMaxIdMeta);
    }
    if (data.containsKey('read_outbox_max_id')) {
      context.handle(
        _readOutboxMaxIdMeta,
        readOutboxMaxId.isAcceptableOrUnknown(
          data['read_outbox_max_id']!,
          _readOutboxMaxIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readOutboxMaxIdMeta);
    }
    if (data.containsKey('marked_unread')) {
      context.handle(
        _markedUnreadMeta,
        markedUnread.isAcceptableOrUnknown(
          data['marked_unread']!,
          _markedUnreadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_markedUnreadMeta);
    }
    if (data.containsKey('pinned_rank')) {
      context.handle(
        _pinnedRankMeta,
        pinnedRank.isAcceptableOrUnknown(data['pinned_rank']!, _pinnedRankMeta),
      );
    }
    if (data.containsKey('folder')) {
      context.handle(
        _folderMeta,
        folder.isAcceptableOrUnknown(data['folder']!, _folderMeta),
      );
    } else if (isInserting) {
      context.missing(_folderMeta);
    }
    if (data.containsKey('draft')) {
      context.handle(
        _draftMeta,
        draft.isAcceptableOrUnknown(data['draft']!, _draftMeta),
      );
    }
    if (data.containsKey('muted')) {
      context.handle(
        _mutedMeta,
        muted.isAcceptableOrUnknown(data['muted']!, _mutedMeta),
      );
    } else if (isInserting) {
      context.missing(_mutedMeta);
    }
    if (data.containsKey('peer_user_id')) {
      context.handle(
        _peerUserIdMeta,
        peerUserId.isAcceptableOrUnknown(
          data['peer_user_id']!,
          _peerUserIdMeta,
        ),
      );
    }
    if (data.containsKey('contact')) {
      context.handle(
        _contactMeta,
        contact.isAcceptableOrUnknown(data['contact']!, _contactMeta),
      );
    }
    if (data.containsKey('bot')) {
      context.handle(
        _botMeta,
        bot.isAcceptableOrUnknown(data['bot']!, _botMeta),
      );
    }
    if (data.containsKey('saved')) {
      context.handle(
        _savedMeta,
        saved.isAcceptableOrUnknown(data['saved']!, _savedMeta),
      );
    }
    if (data.containsKey('rights')) {
      context.handle(
        _rightsMeta,
        rights.isAcceptableOrUnknown(data['rights']!, _rightsMeta),
      );
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {chatId};
  @override
  i1.ChatSummaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.ChatSummaryRow(
      chatId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      avatarVersion: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}avatar_version'],
      ),
      topMessage: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}top_message'],
      ),
      unreadCount: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}unread_count'],
      )!,
      unreadMentions: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}unread_mentions'],
      )!,
      unreadReactions: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}unread_reactions'],
      )!,
      readInboxMaxId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}read_inbox_max_id'],
      )!,
      readOutboxMaxId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}read_outbox_max_id'],
      )!,
      markedUnread: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}marked_unread'],
      )!,
      pinnedRank: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}pinned_rank'],
      ),
      folder: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}folder'],
      )!,
      draft: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}draft'],
      ),
      muted: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}muted'],
      )!,
      peerUserId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}peer_user_id'],
      ),
      contact: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}contact'],
      )!,
      bot: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}bot'],
      )!,
      saved: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}saved'],
      )!,
      rights: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}rights'],
      ),
    );
  }

  @override
  ChatSummaries createAlias(String alias) {
    return ChatSummaries(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  bool get dontWriteConstraints => true;
}

class ChatSummaryRow extends i0.DataClass
    implements i0.Insertable<i1.ChatSummaryRow> {
  /// The host's chat key.
  final String chatId;

  /// The chat's title.
  final String title;

  /// What kind of chat it is.
  final String kind;

  /// Changes whenever the chat's picture changes; null without one.
  final int? avatarVersion;

  /// The newest message as the list shows it, JSON in the summary codec's
  /// format; null when the chat has none.
  final String? topMessage;

  /// The server's counters.
  final int unreadCount;
  final int unreadMentions;
  final int unreadReactions;

  /// The newest incoming message read, and the newest own message the
  /// others read.
  final int readInboxMaxId;
  final int readOutboxMaxId;

  /// Whether the user marked the chat unread by hand.
  final bool markedUnread;

  /// The place among the pinned chats (0 on top); null when not pinned.
  final int? pinnedRank;

  /// The folder (0 the main list, 1 the archive, past it the user's own).
  final int folder;

  /// The unsent draft, JSON in the summary codec's format; null without one.
  final String? draft;

  /// Whether the user muted the chat.
  final bool muted;

  /// The other user of a direct chat (whose status the row shows); null
  /// for a group, a channel, the saved chat, and a row stored before the
  /// column was added (the next page of the list fills it). Last: a host's
  /// step adds it to a table an older version made, at its end.
  final int? peerUserId;

  /// Whether a direct chat's other user is a contact, and whether a bot
  /// (chat filters include by them). Added after `peer_user_id`, each at
  /// the table's end with a default, so a host's step adds them to an
  /// older table.
  final bool contact;
  final bool bot;

  /// Whether it is the user's own saved chat, and what the user may do in
  /// the chat, the host's encoding: null where the server does not tell it
  /// with the chat, and for a row stored before the column was added (the
  /// server's next word on the chat fills both). Added after `bot`, at the
  /// table's end.
  final bool saved;
  final String? rights;
  const ChatSummaryRow({
    required this.chatId,
    required this.title,
    required this.kind,
    this.avatarVersion,
    this.topMessage,
    required this.unreadCount,
    required this.unreadMentions,
    required this.unreadReactions,
    required this.readInboxMaxId,
    required this.readOutboxMaxId,
    required this.markedUnread,
    this.pinnedRank,
    required this.folder,
    this.draft,
    required this.muted,
    this.peerUserId,
    required this.contact,
    required this.bot,
    required this.saved,
    this.rights,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['chat_id'] = i0.Variable<String>(chatId);
    map['title'] = i0.Variable<String>(title);
    map['kind'] = i0.Variable<String>(kind);
    if (!nullToAbsent || avatarVersion != null) {
      map['avatar_version'] = i0.Variable<int>(avatarVersion);
    }
    if (!nullToAbsent || topMessage != null) {
      map['top_message'] = i0.Variable<String>(topMessage);
    }
    map['unread_count'] = i0.Variable<int>(unreadCount);
    map['unread_mentions'] = i0.Variable<int>(unreadMentions);
    map['unread_reactions'] = i0.Variable<int>(unreadReactions);
    map['read_inbox_max_id'] = i0.Variable<int>(readInboxMaxId);
    map['read_outbox_max_id'] = i0.Variable<int>(readOutboxMaxId);
    map['marked_unread'] = i0.Variable<bool>(markedUnread);
    if (!nullToAbsent || pinnedRank != null) {
      map['pinned_rank'] = i0.Variable<int>(pinnedRank);
    }
    map['folder'] = i0.Variable<int>(folder);
    if (!nullToAbsent || draft != null) {
      map['draft'] = i0.Variable<String>(draft);
    }
    map['muted'] = i0.Variable<bool>(muted);
    if (!nullToAbsent || peerUserId != null) {
      map['peer_user_id'] = i0.Variable<int>(peerUserId);
    }
    map['contact'] = i0.Variable<bool>(contact);
    map['bot'] = i0.Variable<bool>(bot);
    map['saved'] = i0.Variable<bool>(saved);
    if (!nullToAbsent || rights != null) {
      map['rights'] = i0.Variable<String>(rights);
    }
    return map;
  }

  i1.ChatSummariesCompanion toCompanion(bool nullToAbsent) {
    return i1.ChatSummariesCompanion(
      chatId: i0.Value(chatId),
      title: i0.Value(title),
      kind: i0.Value(kind),
      avatarVersion: avatarVersion == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(avatarVersion),
      topMessage: topMessage == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(topMessage),
      unreadCount: i0.Value(unreadCount),
      unreadMentions: i0.Value(unreadMentions),
      unreadReactions: i0.Value(unreadReactions),
      readInboxMaxId: i0.Value(readInboxMaxId),
      readOutboxMaxId: i0.Value(readOutboxMaxId),
      markedUnread: i0.Value(markedUnread),
      pinnedRank: pinnedRank == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(pinnedRank),
      folder: i0.Value(folder),
      draft: draft == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(draft),
      muted: i0.Value(muted),
      peerUserId: peerUserId == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(peerUserId),
      contact: i0.Value(contact),
      bot: i0.Value(bot),
      saved: i0.Value(saved),
      rights: rights == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(rights),
    );
  }

  factory ChatSummaryRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return ChatSummaryRow(
      chatId: serializer.fromJson<String>(json['chat_id']),
      title: serializer.fromJson<String>(json['title']),
      kind: serializer.fromJson<String>(json['kind']),
      avatarVersion: serializer.fromJson<int?>(json['avatar_version']),
      topMessage: serializer.fromJson<String?>(json['top_message']),
      unreadCount: serializer.fromJson<int>(json['unread_count']),
      unreadMentions: serializer.fromJson<int>(json['unread_mentions']),
      unreadReactions: serializer.fromJson<int>(json['unread_reactions']),
      readInboxMaxId: serializer.fromJson<int>(json['read_inbox_max_id']),
      readOutboxMaxId: serializer.fromJson<int>(json['read_outbox_max_id']),
      markedUnread: serializer.fromJson<bool>(json['marked_unread']),
      pinnedRank: serializer.fromJson<int?>(json['pinned_rank']),
      folder: serializer.fromJson<int>(json['folder']),
      draft: serializer.fromJson<String?>(json['draft']),
      muted: serializer.fromJson<bool>(json['muted']),
      peerUserId: serializer.fromJson<int?>(json['peer_user_id']),
      contact: serializer.fromJson<bool>(json['contact']),
      bot: serializer.fromJson<bool>(json['bot']),
      saved: serializer.fromJson<bool>(json['saved']),
      rights: serializer.fromJson<String?>(json['rights']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chat_id': serializer.toJson<String>(chatId),
      'title': serializer.toJson<String>(title),
      'kind': serializer.toJson<String>(kind),
      'avatar_version': serializer.toJson<int?>(avatarVersion),
      'top_message': serializer.toJson<String?>(topMessage),
      'unread_count': serializer.toJson<int>(unreadCount),
      'unread_mentions': serializer.toJson<int>(unreadMentions),
      'unread_reactions': serializer.toJson<int>(unreadReactions),
      'read_inbox_max_id': serializer.toJson<int>(readInboxMaxId),
      'read_outbox_max_id': serializer.toJson<int>(readOutboxMaxId),
      'marked_unread': serializer.toJson<bool>(markedUnread),
      'pinned_rank': serializer.toJson<int?>(pinnedRank),
      'folder': serializer.toJson<int>(folder),
      'draft': serializer.toJson<String?>(draft),
      'muted': serializer.toJson<bool>(muted),
      'peer_user_id': serializer.toJson<int?>(peerUserId),
      'contact': serializer.toJson<bool>(contact),
      'bot': serializer.toJson<bool>(bot),
      'saved': serializer.toJson<bool>(saved),
      'rights': serializer.toJson<String?>(rights),
    };
  }

  i1.ChatSummaryRow copyWith({
    String? chatId,
    String? title,
    String? kind,
    i0.Value<int?> avatarVersion = const i0.Value.absent(),
    i0.Value<String?> topMessage = const i0.Value.absent(),
    int? unreadCount,
    int? unreadMentions,
    int? unreadReactions,
    int? readInboxMaxId,
    int? readOutboxMaxId,
    bool? markedUnread,
    i0.Value<int?> pinnedRank = const i0.Value.absent(),
    int? folder,
    i0.Value<String?> draft = const i0.Value.absent(),
    bool? muted,
    i0.Value<int?> peerUserId = const i0.Value.absent(),
    bool? contact,
    bool? bot,
    bool? saved,
    i0.Value<String?> rights = const i0.Value.absent(),
  }) => i1.ChatSummaryRow(
    chatId: chatId ?? this.chatId,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    avatarVersion: avatarVersion.present
        ? avatarVersion.value
        : this.avatarVersion,
    topMessage: topMessage.present ? topMessage.value : this.topMessage,
    unreadCount: unreadCount ?? this.unreadCount,
    unreadMentions: unreadMentions ?? this.unreadMentions,
    unreadReactions: unreadReactions ?? this.unreadReactions,
    readInboxMaxId: readInboxMaxId ?? this.readInboxMaxId,
    readOutboxMaxId: readOutboxMaxId ?? this.readOutboxMaxId,
    markedUnread: markedUnread ?? this.markedUnread,
    pinnedRank: pinnedRank.present ? pinnedRank.value : this.pinnedRank,
    folder: folder ?? this.folder,
    draft: draft.present ? draft.value : this.draft,
    muted: muted ?? this.muted,
    peerUserId: peerUserId.present ? peerUserId.value : this.peerUserId,
    contact: contact ?? this.contact,
    bot: bot ?? this.bot,
    saved: saved ?? this.saved,
    rights: rights.present ? rights.value : this.rights,
  );
  ChatSummaryRow copyWithCompanion(i1.ChatSummariesCompanion data) {
    return ChatSummaryRow(
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      title: data.title.present ? data.title.value : this.title,
      kind: data.kind.present ? data.kind.value : this.kind,
      avatarVersion: data.avatarVersion.present
          ? data.avatarVersion.value
          : this.avatarVersion,
      topMessage: data.topMessage.present
          ? data.topMessage.value
          : this.topMessage,
      unreadCount: data.unreadCount.present
          ? data.unreadCount.value
          : this.unreadCount,
      unreadMentions: data.unreadMentions.present
          ? data.unreadMentions.value
          : this.unreadMentions,
      unreadReactions: data.unreadReactions.present
          ? data.unreadReactions.value
          : this.unreadReactions,
      readInboxMaxId: data.readInboxMaxId.present
          ? data.readInboxMaxId.value
          : this.readInboxMaxId,
      readOutboxMaxId: data.readOutboxMaxId.present
          ? data.readOutboxMaxId.value
          : this.readOutboxMaxId,
      markedUnread: data.markedUnread.present
          ? data.markedUnread.value
          : this.markedUnread,
      pinnedRank: data.pinnedRank.present
          ? data.pinnedRank.value
          : this.pinnedRank,
      folder: data.folder.present ? data.folder.value : this.folder,
      draft: data.draft.present ? data.draft.value : this.draft,
      muted: data.muted.present ? data.muted.value : this.muted,
      peerUserId: data.peerUserId.present
          ? data.peerUserId.value
          : this.peerUserId,
      contact: data.contact.present ? data.contact.value : this.contact,
      bot: data.bot.present ? data.bot.value : this.bot,
      saved: data.saved.present ? data.saved.value : this.saved,
      rights: data.rights.present ? data.rights.value : this.rights,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChatSummaryRow(')
          ..write('chatId: $chatId, ')
          ..write('title: $title, ')
          ..write('kind: $kind, ')
          ..write('avatarVersion: $avatarVersion, ')
          ..write('topMessage: $topMessage, ')
          ..write('unreadCount: $unreadCount, ')
          ..write('unreadMentions: $unreadMentions, ')
          ..write('unreadReactions: $unreadReactions, ')
          ..write('readInboxMaxId: $readInboxMaxId, ')
          ..write('readOutboxMaxId: $readOutboxMaxId, ')
          ..write('markedUnread: $markedUnread, ')
          ..write('pinnedRank: $pinnedRank, ')
          ..write('folder: $folder, ')
          ..write('draft: $draft, ')
          ..write('muted: $muted, ')
          ..write('peerUserId: $peerUserId, ')
          ..write('contact: $contact, ')
          ..write('bot: $bot, ')
          ..write('saved: $saved, ')
          ..write('rights: $rights')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    chatId,
    title,
    kind,
    avatarVersion,
    topMessage,
    unreadCount,
    unreadMentions,
    unreadReactions,
    readInboxMaxId,
    readOutboxMaxId,
    markedUnread,
    pinnedRank,
    folder,
    draft,
    muted,
    peerUserId,
    contact,
    bot,
    saved,
    rights,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.ChatSummaryRow &&
          other.chatId == this.chatId &&
          other.title == this.title &&
          other.kind == this.kind &&
          other.avatarVersion == this.avatarVersion &&
          other.topMessage == this.topMessage &&
          other.unreadCount == this.unreadCount &&
          other.unreadMentions == this.unreadMentions &&
          other.unreadReactions == this.unreadReactions &&
          other.readInboxMaxId == this.readInboxMaxId &&
          other.readOutboxMaxId == this.readOutboxMaxId &&
          other.markedUnread == this.markedUnread &&
          other.pinnedRank == this.pinnedRank &&
          other.folder == this.folder &&
          other.draft == this.draft &&
          other.muted == this.muted &&
          other.peerUserId == this.peerUserId &&
          other.contact == this.contact &&
          other.bot == this.bot &&
          other.saved == this.saved &&
          other.rights == this.rights);
}

class ChatSummariesCompanion extends i0.UpdateCompanion<i1.ChatSummaryRow> {
  final i0.Value<String> chatId;
  final i0.Value<String> title;
  final i0.Value<String> kind;
  final i0.Value<int?> avatarVersion;
  final i0.Value<String?> topMessage;
  final i0.Value<int> unreadCount;
  final i0.Value<int> unreadMentions;
  final i0.Value<int> unreadReactions;
  final i0.Value<int> readInboxMaxId;
  final i0.Value<int> readOutboxMaxId;
  final i0.Value<bool> markedUnread;
  final i0.Value<int?> pinnedRank;
  final i0.Value<int> folder;
  final i0.Value<String?> draft;
  final i0.Value<bool> muted;
  final i0.Value<int?> peerUserId;
  final i0.Value<bool> contact;
  final i0.Value<bool> bot;
  final i0.Value<bool> saved;
  final i0.Value<String?> rights;
  final i0.Value<int> rowid;
  const ChatSummariesCompanion({
    this.chatId = const i0.Value.absent(),
    this.title = const i0.Value.absent(),
    this.kind = const i0.Value.absent(),
    this.avatarVersion = const i0.Value.absent(),
    this.topMessage = const i0.Value.absent(),
    this.unreadCount = const i0.Value.absent(),
    this.unreadMentions = const i0.Value.absent(),
    this.unreadReactions = const i0.Value.absent(),
    this.readInboxMaxId = const i0.Value.absent(),
    this.readOutboxMaxId = const i0.Value.absent(),
    this.markedUnread = const i0.Value.absent(),
    this.pinnedRank = const i0.Value.absent(),
    this.folder = const i0.Value.absent(),
    this.draft = const i0.Value.absent(),
    this.muted = const i0.Value.absent(),
    this.peerUserId = const i0.Value.absent(),
    this.contact = const i0.Value.absent(),
    this.bot = const i0.Value.absent(),
    this.saved = const i0.Value.absent(),
    this.rights = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  ChatSummariesCompanion.insert({
    required String chatId,
    required String title,
    required String kind,
    this.avatarVersion = const i0.Value.absent(),
    this.topMessage = const i0.Value.absent(),
    required int unreadCount,
    required int unreadMentions,
    required int unreadReactions,
    required int readInboxMaxId,
    required int readOutboxMaxId,
    required bool markedUnread,
    this.pinnedRank = const i0.Value.absent(),
    required int folder,
    this.draft = const i0.Value.absent(),
    required bool muted,
    this.peerUserId = const i0.Value.absent(),
    this.contact = const i0.Value.absent(),
    this.bot = const i0.Value.absent(),
    this.saved = const i0.Value.absent(),
    this.rights = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : chatId = i0.Value(chatId),
       title = i0.Value(title),
       kind = i0.Value(kind),
       unreadCount = i0.Value(unreadCount),
       unreadMentions = i0.Value(unreadMentions),
       unreadReactions = i0.Value(unreadReactions),
       readInboxMaxId = i0.Value(readInboxMaxId),
       readOutboxMaxId = i0.Value(readOutboxMaxId),
       markedUnread = i0.Value(markedUnread),
       folder = i0.Value(folder),
       muted = i0.Value(muted);
  static i0.Insertable<i1.ChatSummaryRow> custom({
    i0.Expression<String>? chatId,
    i0.Expression<String>? title,
    i0.Expression<String>? kind,
    i0.Expression<int>? avatarVersion,
    i0.Expression<String>? topMessage,
    i0.Expression<int>? unreadCount,
    i0.Expression<int>? unreadMentions,
    i0.Expression<int>? unreadReactions,
    i0.Expression<int>? readInboxMaxId,
    i0.Expression<int>? readOutboxMaxId,
    i0.Expression<bool>? markedUnread,
    i0.Expression<int>? pinnedRank,
    i0.Expression<int>? folder,
    i0.Expression<String>? draft,
    i0.Expression<bool>? muted,
    i0.Expression<int>? peerUserId,
    i0.Expression<bool>? contact,
    i0.Expression<bool>? bot,
    i0.Expression<bool>? saved,
    i0.Expression<String>? rights,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (title != null) 'title': title,
      if (kind != null) 'kind': kind,
      if (avatarVersion != null) 'avatar_version': avatarVersion,
      if (topMessage != null) 'top_message': topMessage,
      if (unreadCount != null) 'unread_count': unreadCount,
      if (unreadMentions != null) 'unread_mentions': unreadMentions,
      if (unreadReactions != null) 'unread_reactions': unreadReactions,
      if (readInboxMaxId != null) 'read_inbox_max_id': readInboxMaxId,
      if (readOutboxMaxId != null) 'read_outbox_max_id': readOutboxMaxId,
      if (markedUnread != null) 'marked_unread': markedUnread,
      if (pinnedRank != null) 'pinned_rank': pinnedRank,
      if (folder != null) 'folder': folder,
      if (draft != null) 'draft': draft,
      if (muted != null) 'muted': muted,
      if (peerUserId != null) 'peer_user_id': peerUserId,
      if (contact != null) 'contact': contact,
      if (bot != null) 'bot': bot,
      if (saved != null) 'saved': saved,
      if (rights != null) 'rights': rights,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.ChatSummariesCompanion copyWith({
    i0.Value<String>? chatId,
    i0.Value<String>? title,
    i0.Value<String>? kind,
    i0.Value<int?>? avatarVersion,
    i0.Value<String?>? topMessage,
    i0.Value<int>? unreadCount,
    i0.Value<int>? unreadMentions,
    i0.Value<int>? unreadReactions,
    i0.Value<int>? readInboxMaxId,
    i0.Value<int>? readOutboxMaxId,
    i0.Value<bool>? markedUnread,
    i0.Value<int?>? pinnedRank,
    i0.Value<int>? folder,
    i0.Value<String?>? draft,
    i0.Value<bool>? muted,
    i0.Value<int?>? peerUserId,
    i0.Value<bool>? contact,
    i0.Value<bool>? bot,
    i0.Value<bool>? saved,
    i0.Value<String?>? rights,
    i0.Value<int>? rowid,
  }) {
    return i1.ChatSummariesCompanion(
      chatId: chatId ?? this.chatId,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      avatarVersion: avatarVersion ?? this.avatarVersion,
      topMessage: topMessage ?? this.topMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      unreadMentions: unreadMentions ?? this.unreadMentions,
      unreadReactions: unreadReactions ?? this.unreadReactions,
      readInboxMaxId: readInboxMaxId ?? this.readInboxMaxId,
      readOutboxMaxId: readOutboxMaxId ?? this.readOutboxMaxId,
      markedUnread: markedUnread ?? this.markedUnread,
      pinnedRank: pinnedRank ?? this.pinnedRank,
      folder: folder ?? this.folder,
      draft: draft ?? this.draft,
      muted: muted ?? this.muted,
      peerUserId: peerUserId ?? this.peerUserId,
      contact: contact ?? this.contact,
      bot: bot ?? this.bot,
      saved: saved ?? this.saved,
      rights: rights ?? this.rights,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (chatId.present) {
      map['chat_id'] = i0.Variable<String>(chatId.value);
    }
    if (title.present) {
      map['title'] = i0.Variable<String>(title.value);
    }
    if (kind.present) {
      map['kind'] = i0.Variable<String>(kind.value);
    }
    if (avatarVersion.present) {
      map['avatar_version'] = i0.Variable<int>(avatarVersion.value);
    }
    if (topMessage.present) {
      map['top_message'] = i0.Variable<String>(topMessage.value);
    }
    if (unreadCount.present) {
      map['unread_count'] = i0.Variable<int>(unreadCount.value);
    }
    if (unreadMentions.present) {
      map['unread_mentions'] = i0.Variable<int>(unreadMentions.value);
    }
    if (unreadReactions.present) {
      map['unread_reactions'] = i0.Variable<int>(unreadReactions.value);
    }
    if (readInboxMaxId.present) {
      map['read_inbox_max_id'] = i0.Variable<int>(readInboxMaxId.value);
    }
    if (readOutboxMaxId.present) {
      map['read_outbox_max_id'] = i0.Variable<int>(readOutboxMaxId.value);
    }
    if (markedUnread.present) {
      map['marked_unread'] = i0.Variable<bool>(markedUnread.value);
    }
    if (pinnedRank.present) {
      map['pinned_rank'] = i0.Variable<int>(pinnedRank.value);
    }
    if (folder.present) {
      map['folder'] = i0.Variable<int>(folder.value);
    }
    if (draft.present) {
      map['draft'] = i0.Variable<String>(draft.value);
    }
    if (muted.present) {
      map['muted'] = i0.Variable<bool>(muted.value);
    }
    if (peerUserId.present) {
      map['peer_user_id'] = i0.Variable<int>(peerUserId.value);
    }
    if (contact.present) {
      map['contact'] = i0.Variable<bool>(contact.value);
    }
    if (bot.present) {
      map['bot'] = i0.Variable<bool>(bot.value);
    }
    if (saved.present) {
      map['saved'] = i0.Variable<bool>(saved.value);
    }
    if (rights.present) {
      map['rights'] = i0.Variable<String>(rights.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatSummariesCompanion(')
          ..write('chatId: $chatId, ')
          ..write('title: $title, ')
          ..write('kind: $kind, ')
          ..write('avatarVersion: $avatarVersion, ')
          ..write('topMessage: $topMessage, ')
          ..write('unreadCount: $unreadCount, ')
          ..write('unreadMentions: $unreadMentions, ')
          ..write('unreadReactions: $unreadReactions, ')
          ..write('readInboxMaxId: $readInboxMaxId, ')
          ..write('readOutboxMaxId: $readOutboxMaxId, ')
          ..write('markedUnread: $markedUnread, ')
          ..write('pinnedRank: $pinnedRank, ')
          ..write('folder: $folder, ')
          ..write('draft: $draft, ')
          ..write('muted: $muted, ')
          ..write('peerUserId: $peerUserId, ')
          ..write('contact: $contact, ')
          ..write('bot: $bot, ')
          ..write('saved: $saved, ')
          ..write('rights: $rights, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ChatFilterTable extends i0.Table
    with i0.TableInfo<ChatFilterTable, i1.ChatFilterRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  ChatFilterTable(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _idMeta = const i0.VerificationMeta('id');
  late final i0.GeneratedColumn<int> id = i0.GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const i0.VerificationMeta _positionMeta = const i0.VerificationMeta(
    'position',
  );
  late final i0.GeneratedColumn<int> position = i0.GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (position >= 0)',
  );
  static const i0.VerificationMeta _titleMeta = const i0.VerificationMeta(
    'title',
  );
  late final i0.GeneratedColumn<String> title = i0.GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const i0.VerificationMeta _kindsMeta = const i0.VerificationMeta(
    'kinds',
  );
  late final i0.GeneratedColumn<int> kinds = i0.GeneratedColumn<int>(
    'kinds',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (kinds BETWEEN 0 AND 31)',
  );
  static const i0.VerificationMeta _excludeMutedMeta =
      const i0.VerificationMeta('excludeMuted');
  late final i0.GeneratedColumn<bool> excludeMuted = i0.GeneratedColumn<bool>(
    'exclude_muted',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (exclude_muted IN (0, 1))',
  );
  static const i0.VerificationMeta _excludeReadMeta = const i0.VerificationMeta(
    'excludeRead',
  );
  late final i0.GeneratedColumn<bool> excludeRead = i0.GeneratedColumn<bool>(
    'exclude_read',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (exclude_read IN (0, 1))',
  );
  static const i0.VerificationMeta _excludeArchivedMeta =
      const i0.VerificationMeta('excludeArchived');
  late final i0.GeneratedColumn<bool> excludeArchived =
      i0.GeneratedColumn<bool>(
        'exclude_archived',
        aliasedName,
        false,
        type: i0.DriftSqlType.bool,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL CHECK (exclude_archived IN (0, 1))',
      );
  static const i0.VerificationMeta _alwaysChatsMeta = const i0.VerificationMeta(
    'alwaysChats',
  );
  late final i0.GeneratedColumn<String> alwaysChats =
      i0.GeneratedColumn<String>(
        'always_chats',
        aliasedName,
        false,
        type: i0.DriftSqlType.string,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL CHECK (json_valid(always_chats))',
      );
  static const i0.VerificationMeta _neverChatsMeta = const i0.VerificationMeta(
    'neverChats',
  );
  late final i0.GeneratedColumn<String> neverChats = i0.GeneratedColumn<String>(
    'never_chats',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (json_valid(never_chats))',
  );
  static const i0.VerificationMeta _pinnedChatsMeta = const i0.VerificationMeta(
    'pinnedChats',
  );
  late final i0.GeneratedColumn<String> pinnedChats =
      i0.GeneratedColumn<String>(
        'pinned_chats',
        aliasedName,
        false,
        type: i0.DriftSqlType.string,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL CHECK (json_valid(pinned_chats))',
      );
  @override
  List<i0.GeneratedColumn> get $columns => [
    id,
    position,
    title,
    kinds,
    excludeMuted,
    excludeRead,
    excludeArchived,
    alwaysChats,
    neverChats,
    pinnedChats,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chat_filters';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.ChatFilterRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('kinds')) {
      context.handle(
        _kindsMeta,
        kinds.isAcceptableOrUnknown(data['kinds']!, _kindsMeta),
      );
    } else if (isInserting) {
      context.missing(_kindsMeta);
    }
    if (data.containsKey('exclude_muted')) {
      context.handle(
        _excludeMutedMeta,
        excludeMuted.isAcceptableOrUnknown(
          data['exclude_muted']!,
          _excludeMutedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_excludeMutedMeta);
    }
    if (data.containsKey('exclude_read')) {
      context.handle(
        _excludeReadMeta,
        excludeRead.isAcceptableOrUnknown(
          data['exclude_read']!,
          _excludeReadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_excludeReadMeta);
    }
    if (data.containsKey('exclude_archived')) {
      context.handle(
        _excludeArchivedMeta,
        excludeArchived.isAcceptableOrUnknown(
          data['exclude_archived']!,
          _excludeArchivedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_excludeArchivedMeta);
    }
    if (data.containsKey('always_chats')) {
      context.handle(
        _alwaysChatsMeta,
        alwaysChats.isAcceptableOrUnknown(
          data['always_chats']!,
          _alwaysChatsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_alwaysChatsMeta);
    }
    if (data.containsKey('never_chats')) {
      context.handle(
        _neverChatsMeta,
        neverChats.isAcceptableOrUnknown(data['never_chats']!, _neverChatsMeta),
      );
    } else if (isInserting) {
      context.missing(_neverChatsMeta);
    }
    if (data.containsKey('pinned_chats')) {
      context.handle(
        _pinnedChatsMeta,
        pinnedChats.isAcceptableOrUnknown(
          data['pinned_chats']!,
          _pinnedChatsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pinnedChatsMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {id};
  @override
  i1.ChatFilterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.ChatFilterRow(
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      title: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      kinds: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}kinds'],
      )!,
      excludeMuted: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}exclude_muted'],
      )!,
      excludeRead: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}exclude_read'],
      )!,
      excludeArchived: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}exclude_archived'],
      )!,
      alwaysChats: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}always_chats'],
      )!,
      neverChats: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}never_chats'],
      )!,
      pinnedChats: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}pinned_chats'],
      )!,
    );
  }

  @override
  ChatFilterTable createAlias(String alias) {
    return ChatFilterTable(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  bool get dontWriteConstraints => true;
}

class ChatFilterRow extends i0.DataClass
    implements i0.Insertable<i1.ChatFilterRow> {
  /// The server's id of the filter.
  final int id;

  /// Its place among the filters (0 first).
  final int position;

  /// Its title.
  final String title;

  /// The kinds of chat it includes, `ChatFilterKinds`' bits.
  final int kinds;

  /// What it leaves out.
  final bool excludeMuted;
  final bool excludeRead;
  final bool excludeArchived;

  /// The chats it always and never includes, and its own pinned chats in
  /// order: each a JSON array of chat keys.
  final String alwaysChats;
  final String neverChats;
  final String pinnedChats;
  const ChatFilterRow({
    required this.id,
    required this.position,
    required this.title,
    required this.kinds,
    required this.excludeMuted,
    required this.excludeRead,
    required this.excludeArchived,
    required this.alwaysChats,
    required this.neverChats,
    required this.pinnedChats,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['id'] = i0.Variable<int>(id);
    map['position'] = i0.Variable<int>(position);
    map['title'] = i0.Variable<String>(title);
    map['kinds'] = i0.Variable<int>(kinds);
    map['exclude_muted'] = i0.Variable<bool>(excludeMuted);
    map['exclude_read'] = i0.Variable<bool>(excludeRead);
    map['exclude_archived'] = i0.Variable<bool>(excludeArchived);
    map['always_chats'] = i0.Variable<String>(alwaysChats);
    map['never_chats'] = i0.Variable<String>(neverChats);
    map['pinned_chats'] = i0.Variable<String>(pinnedChats);
    return map;
  }

  i1.ChatFilterTableCompanion toCompanion(bool nullToAbsent) {
    return i1.ChatFilterTableCompanion(
      id: i0.Value(id),
      position: i0.Value(position),
      title: i0.Value(title),
      kinds: i0.Value(kinds),
      excludeMuted: i0.Value(excludeMuted),
      excludeRead: i0.Value(excludeRead),
      excludeArchived: i0.Value(excludeArchived),
      alwaysChats: i0.Value(alwaysChats),
      neverChats: i0.Value(neverChats),
      pinnedChats: i0.Value(pinnedChats),
    );
  }

  factory ChatFilterRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return ChatFilterRow(
      id: serializer.fromJson<int>(json['id']),
      position: serializer.fromJson<int>(json['position']),
      title: serializer.fromJson<String>(json['title']),
      kinds: serializer.fromJson<int>(json['kinds']),
      excludeMuted: serializer.fromJson<bool>(json['exclude_muted']),
      excludeRead: serializer.fromJson<bool>(json['exclude_read']),
      excludeArchived: serializer.fromJson<bool>(json['exclude_archived']),
      alwaysChats: serializer.fromJson<String>(json['always_chats']),
      neverChats: serializer.fromJson<String>(json['never_chats']),
      pinnedChats: serializer.fromJson<String>(json['pinned_chats']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'position': serializer.toJson<int>(position),
      'title': serializer.toJson<String>(title),
      'kinds': serializer.toJson<int>(kinds),
      'exclude_muted': serializer.toJson<bool>(excludeMuted),
      'exclude_read': serializer.toJson<bool>(excludeRead),
      'exclude_archived': serializer.toJson<bool>(excludeArchived),
      'always_chats': serializer.toJson<String>(alwaysChats),
      'never_chats': serializer.toJson<String>(neverChats),
      'pinned_chats': serializer.toJson<String>(pinnedChats),
    };
  }

  i1.ChatFilterRow copyWith({
    int? id,
    int? position,
    String? title,
    int? kinds,
    bool? excludeMuted,
    bool? excludeRead,
    bool? excludeArchived,
    String? alwaysChats,
    String? neverChats,
    String? pinnedChats,
  }) => i1.ChatFilterRow(
    id: id ?? this.id,
    position: position ?? this.position,
    title: title ?? this.title,
    kinds: kinds ?? this.kinds,
    excludeMuted: excludeMuted ?? this.excludeMuted,
    excludeRead: excludeRead ?? this.excludeRead,
    excludeArchived: excludeArchived ?? this.excludeArchived,
    alwaysChats: alwaysChats ?? this.alwaysChats,
    neverChats: neverChats ?? this.neverChats,
    pinnedChats: pinnedChats ?? this.pinnedChats,
  );
  ChatFilterRow copyWithCompanion(i1.ChatFilterTableCompanion data) {
    return ChatFilterRow(
      id: data.id.present ? data.id.value : this.id,
      position: data.position.present ? data.position.value : this.position,
      title: data.title.present ? data.title.value : this.title,
      kinds: data.kinds.present ? data.kinds.value : this.kinds,
      excludeMuted: data.excludeMuted.present
          ? data.excludeMuted.value
          : this.excludeMuted,
      excludeRead: data.excludeRead.present
          ? data.excludeRead.value
          : this.excludeRead,
      excludeArchived: data.excludeArchived.present
          ? data.excludeArchived.value
          : this.excludeArchived,
      alwaysChats: data.alwaysChats.present
          ? data.alwaysChats.value
          : this.alwaysChats,
      neverChats: data.neverChats.present
          ? data.neverChats.value
          : this.neverChats,
      pinnedChats: data.pinnedChats.present
          ? data.pinnedChats.value
          : this.pinnedChats,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChatFilterRow(')
          ..write('id: $id, ')
          ..write('position: $position, ')
          ..write('title: $title, ')
          ..write('kinds: $kinds, ')
          ..write('excludeMuted: $excludeMuted, ')
          ..write('excludeRead: $excludeRead, ')
          ..write('excludeArchived: $excludeArchived, ')
          ..write('alwaysChats: $alwaysChats, ')
          ..write('neverChats: $neverChats, ')
          ..write('pinnedChats: $pinnedChats')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    position,
    title,
    kinds,
    excludeMuted,
    excludeRead,
    excludeArchived,
    alwaysChats,
    neverChats,
    pinnedChats,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.ChatFilterRow &&
          other.id == this.id &&
          other.position == this.position &&
          other.title == this.title &&
          other.kinds == this.kinds &&
          other.excludeMuted == this.excludeMuted &&
          other.excludeRead == this.excludeRead &&
          other.excludeArchived == this.excludeArchived &&
          other.alwaysChats == this.alwaysChats &&
          other.neverChats == this.neverChats &&
          other.pinnedChats == this.pinnedChats);
}

class ChatFilterTableCompanion extends i0.UpdateCompanion<i1.ChatFilterRow> {
  final i0.Value<int> id;
  final i0.Value<int> position;
  final i0.Value<String> title;
  final i0.Value<int> kinds;
  final i0.Value<bool> excludeMuted;
  final i0.Value<bool> excludeRead;
  final i0.Value<bool> excludeArchived;
  final i0.Value<String> alwaysChats;
  final i0.Value<String> neverChats;
  final i0.Value<String> pinnedChats;
  const ChatFilterTableCompanion({
    this.id = const i0.Value.absent(),
    this.position = const i0.Value.absent(),
    this.title = const i0.Value.absent(),
    this.kinds = const i0.Value.absent(),
    this.excludeMuted = const i0.Value.absent(),
    this.excludeRead = const i0.Value.absent(),
    this.excludeArchived = const i0.Value.absent(),
    this.alwaysChats = const i0.Value.absent(),
    this.neverChats = const i0.Value.absent(),
    this.pinnedChats = const i0.Value.absent(),
  });
  ChatFilterTableCompanion.insert({
    this.id = const i0.Value.absent(),
    required int position,
    required String title,
    required int kinds,
    required bool excludeMuted,
    required bool excludeRead,
    required bool excludeArchived,
    required String alwaysChats,
    required String neverChats,
    required String pinnedChats,
  }) : position = i0.Value(position),
       title = i0.Value(title),
       kinds = i0.Value(kinds),
       excludeMuted = i0.Value(excludeMuted),
       excludeRead = i0.Value(excludeRead),
       excludeArchived = i0.Value(excludeArchived),
       alwaysChats = i0.Value(alwaysChats),
       neverChats = i0.Value(neverChats),
       pinnedChats = i0.Value(pinnedChats);
  static i0.Insertable<i1.ChatFilterRow> custom({
    i0.Expression<int>? id,
    i0.Expression<int>? position,
    i0.Expression<String>? title,
    i0.Expression<int>? kinds,
    i0.Expression<bool>? excludeMuted,
    i0.Expression<bool>? excludeRead,
    i0.Expression<bool>? excludeArchived,
    i0.Expression<String>? alwaysChats,
    i0.Expression<String>? neverChats,
    i0.Expression<String>? pinnedChats,
  }) {
    return i0.RawValuesInsertable({
      if (id != null) 'id': id,
      if (position != null) 'position': position,
      if (title != null) 'title': title,
      if (kinds != null) 'kinds': kinds,
      if (excludeMuted != null) 'exclude_muted': excludeMuted,
      if (excludeRead != null) 'exclude_read': excludeRead,
      if (excludeArchived != null) 'exclude_archived': excludeArchived,
      if (alwaysChats != null) 'always_chats': alwaysChats,
      if (neverChats != null) 'never_chats': neverChats,
      if (pinnedChats != null) 'pinned_chats': pinnedChats,
    });
  }

  i1.ChatFilterTableCompanion copyWith({
    i0.Value<int>? id,
    i0.Value<int>? position,
    i0.Value<String>? title,
    i0.Value<int>? kinds,
    i0.Value<bool>? excludeMuted,
    i0.Value<bool>? excludeRead,
    i0.Value<bool>? excludeArchived,
    i0.Value<String>? alwaysChats,
    i0.Value<String>? neverChats,
    i0.Value<String>? pinnedChats,
  }) {
    return i1.ChatFilterTableCompanion(
      id: id ?? this.id,
      position: position ?? this.position,
      title: title ?? this.title,
      kinds: kinds ?? this.kinds,
      excludeMuted: excludeMuted ?? this.excludeMuted,
      excludeRead: excludeRead ?? this.excludeRead,
      excludeArchived: excludeArchived ?? this.excludeArchived,
      alwaysChats: alwaysChats ?? this.alwaysChats,
      neverChats: neverChats ?? this.neverChats,
      pinnedChats: pinnedChats ?? this.pinnedChats,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (id.present) {
      map['id'] = i0.Variable<int>(id.value);
    }
    if (position.present) {
      map['position'] = i0.Variable<int>(position.value);
    }
    if (title.present) {
      map['title'] = i0.Variable<String>(title.value);
    }
    if (kinds.present) {
      map['kinds'] = i0.Variable<int>(kinds.value);
    }
    if (excludeMuted.present) {
      map['exclude_muted'] = i0.Variable<bool>(excludeMuted.value);
    }
    if (excludeRead.present) {
      map['exclude_read'] = i0.Variable<bool>(excludeRead.value);
    }
    if (excludeArchived.present) {
      map['exclude_archived'] = i0.Variable<bool>(excludeArchived.value);
    }
    if (alwaysChats.present) {
      map['always_chats'] = i0.Variable<String>(alwaysChats.value);
    }
    if (neverChats.present) {
      map['never_chats'] = i0.Variable<String>(neverChats.value);
    }
    if (pinnedChats.present) {
      map['pinned_chats'] = i0.Variable<String>(pinnedChats.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatFilterTableCompanion(')
          ..write('id: $id, ')
          ..write('position: $position, ')
          ..write('title: $title, ')
          ..write('kinds: $kinds, ')
          ..write('excludeMuted: $excludeMuted, ')
          ..write('excludeRead: $excludeRead, ')
          ..write('excludeArchived: $excludeArchived, ')
          ..write('alwaysChats: $alwaysChats, ')
          ..write('neverChats: $neverChats, ')
          ..write('pinnedChats: $pinnedChats')
          ..write(')'))
        .toString();
  }
}
