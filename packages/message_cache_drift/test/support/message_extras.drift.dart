// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'message_extras.drift.dart' as i1;

typedef $MessageExtrasCreateCompanionBuilder =
    i1.MessageExtrasCompanion Function({
      required String chatId,
      required int id,
      required String note,
      i0.Value<int> rowid,
    });
typedef $MessageExtrasUpdateCompanionBuilder =
    i1.MessageExtrasCompanion Function({
      i0.Value<String> chatId,
      i0.Value<int> id,
      i0.Value<String> note,
      i0.Value<int> rowid,
    });

class $MessageExtrasFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.MessageExtras> {
  $MessageExtrasFilterComposer({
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

  i0.ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $MessageExtrasOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.MessageExtras> {
  $MessageExtrasOrderingComposer({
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

  i0.ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $MessageExtrasAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.MessageExtras> {
  $MessageExtrasAnnotationComposer({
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

  i0.GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $MessageExtrasTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.MessageExtras,
          i1.ExtraRow,
          i1.$MessageExtrasFilterComposer,
          i1.$MessageExtrasOrderingComposer,
          i1.$MessageExtrasAnnotationComposer,
          $MessageExtrasCreateCompanionBuilder,
          $MessageExtrasUpdateCompanionBuilder,
          (
            i1.ExtraRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.MessageExtras,
              i1.ExtraRow
            >,
          ),
          i1.ExtraRow,
          i0.PrefetchHooks Function()
        > {
  $MessageExtrasTableManager(i0.GeneratedDatabase db, i1.MessageExtras table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$MessageExtrasFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$MessageExtrasOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$MessageExtrasAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> chatId = const i0.Value.absent(),
                i0.Value<int> id = const i0.Value.absent(),
                i0.Value<String> note = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.MessageExtrasCompanion(
                chatId: chatId,
                id: id,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                required int id,
                required String note,
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.MessageExtrasCompanion.insert(
                chatId: chatId,
                id: id,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $MessageExtrasProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.MessageExtras,
      i1.ExtraRow,
      i1.$MessageExtrasFilterComposer,
      i1.$MessageExtrasOrderingComposer,
      i1.$MessageExtrasAnnotationComposer,
      $MessageExtrasCreateCompanionBuilder,
      $MessageExtrasUpdateCompanionBuilder,
      (
        i1.ExtraRow,
        i0.BaseReferences<i0.GeneratedDatabase, i1.MessageExtras, i1.ExtraRow>,
      ),
      i1.ExtraRow,
      i0.PrefetchHooks Function()
    >;

class MessageExtras extends i0.Table
    with i0.TableInfo<MessageExtras, i1.ExtraRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  MessageExtras(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _chatIdMeta = const i0.VerificationMeta(
    'chatId',
  );
  late final i0.GeneratedColumn<String> chatId = i0.GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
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
  static const i0.VerificationMeta _noteMeta = const i0.VerificationMeta(
    'note',
  );
  late final i0.GeneratedColumn<String> note = i0.GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<i0.GeneratedColumn> get $columns => [chatId, id, note];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'message_extras';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.ExtraRow> instance, {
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
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {chatId, id};
  @override
  i1.ExtraRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.ExtraRow(
      chatId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      note: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
    );
  }

  @override
  MessageExtras createAlias(String alias) {
    return MessageExtras(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  List<String> get customConstraints => const ['PRIMARY KEY(chat_id, id)'];
  @override
  bool get dontWriteConstraints => true;
}

class ExtraRow extends i0.DataClass implements i0.Insertable<i1.ExtraRow> {
  final String chatId;
  final int id;
  final String note;
  const ExtraRow({required this.chatId, required this.id, required this.note});
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['chat_id'] = i0.Variable<String>(chatId);
    map['id'] = i0.Variable<int>(id);
    map['note'] = i0.Variable<String>(note);
    return map;
  }

  i1.MessageExtrasCompanion toCompanion(bool nullToAbsent) {
    return i1.MessageExtrasCompanion(
      chatId: i0.Value(chatId),
      id: i0.Value(id),
      note: i0.Value(note),
    );
  }

  factory ExtraRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return ExtraRow(
      chatId: serializer.fromJson<String>(json['chat_id']),
      id: serializer.fromJson<int>(json['id']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chat_id': serializer.toJson<String>(chatId),
      'id': serializer.toJson<int>(id),
      'note': serializer.toJson<String>(note),
    };
  }

  i1.ExtraRow copyWith({String? chatId, int? id, String? note}) => i1.ExtraRow(
    chatId: chatId ?? this.chatId,
    id: id ?? this.id,
    note: note ?? this.note,
  );
  ExtraRow copyWithCompanion(i1.MessageExtrasCompanion data) {
    return ExtraRow(
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      id: data.id.present ? data.id.value : this.id,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExtraRow(')
          ..write('chatId: $chatId, ')
          ..write('id: $id, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(chatId, id, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.ExtraRow &&
          other.chatId == this.chatId &&
          other.id == this.id &&
          other.note == this.note);
}

class MessageExtrasCompanion extends i0.UpdateCompanion<i1.ExtraRow> {
  final i0.Value<String> chatId;
  final i0.Value<int> id;
  final i0.Value<String> note;
  final i0.Value<int> rowid;
  const MessageExtrasCompanion({
    this.chatId = const i0.Value.absent(),
    this.id = const i0.Value.absent(),
    this.note = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  MessageExtrasCompanion.insert({
    required String chatId,
    required int id,
    required String note,
    this.rowid = const i0.Value.absent(),
  }) : chatId = i0.Value(chatId),
       id = i0.Value(id),
       note = i0.Value(note);
  static i0.Insertable<i1.ExtraRow> custom({
    i0.Expression<String>? chatId,
    i0.Expression<int>? id,
    i0.Expression<String>? note,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (id != null) 'id': id,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.MessageExtrasCompanion copyWith({
    i0.Value<String>? chatId,
    i0.Value<int>? id,
    i0.Value<String>? note,
    i0.Value<int>? rowid,
  }) {
    return i1.MessageExtrasCompanion(
      chatId: chatId ?? this.chatId,
      id: id ?? this.id,
      note: note ?? this.note,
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
    if (note.present) {
      map['note'] = i0.Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessageExtrasCompanion(')
          ..write('chatId: $chatId, ')
          ..write('id: $id, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
