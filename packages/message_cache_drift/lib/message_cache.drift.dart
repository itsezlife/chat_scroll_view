// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:message_cache_drift/message_cache.drift.dart' as i1;

typedef $CachedMessagesCreateCompanionBuilder =
    i1.CachedMessagesCompanion Function({
      required String chatId,
      required int id,
      required String sender,
      required int createdAt,
      required int updatedAt,
      i0.Value<bool> deleted,
      required String body,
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
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CachedMessagesCompanion(
                chatId: chatId,
                id: id,
                sender: sender,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deleted: deleted,
                body: body,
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
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.CachedMessagesCompanion.insert(
                chatId: chatId,
                id: id,
                sender: sender,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deleted: deleted,
                body: body,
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
  @override
  List<i0.GeneratedColumn> get $columns => [
    chatId,
    id,
    sender,
    createdAt,
    updatedAt,
    deleted,
    body,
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
  const MessageRow({
    required this.chatId,
    required this.id,
    required this.sender,
    required this.createdAt,
    required this.updatedAt,
    required this.deleted,
    required this.body,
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
  }) => i1.MessageRow(
    chatId: chatId ?? this.chatId,
    id: id ?? this.id,
    sender: sender ?? this.sender,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    body: body ?? this.body,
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
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(chatId, id, sender, createdAt, updatedAt, deleted, body);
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
          other.body == this.body);
}

class CachedMessagesCompanion extends i0.UpdateCompanion<i1.MessageRow> {
  final i0.Value<String> chatId;
  final i0.Value<int> id;
  final i0.Value<String> sender;
  final i0.Value<int> createdAt;
  final i0.Value<int> updatedAt;
  final i0.Value<bool> deleted;
  final i0.Value<String> body;
  final i0.Value<int> rowid;
  const CachedMessagesCompanion({
    this.chatId = const i0.Value.absent(),
    this.id = const i0.Value.absent(),
    this.sender = const i0.Value.absent(),
    this.createdAt = const i0.Value.absent(),
    this.updatedAt = const i0.Value.absent(),
    this.deleted = const i0.Value.absent(),
    this.body = const i0.Value.absent(),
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
