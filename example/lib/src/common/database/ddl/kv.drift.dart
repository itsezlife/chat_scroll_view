// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:chat_scroll_view_example/src/common/database/ddl/kv.drift.dart'
    as i1;

typedef $KvCreateCompanionBuilder =
    i1.KvCompanion Function({
      required String k,
      i0.Value<String?> vstring,
      i0.Value<int?> vint,
      i0.Value<double?> vdouble,
      i0.Value<bool?> vbool,
      i0.Value<int> metaCreatedAt,
      i0.Value<int> metaUpdatedAt,
      i0.Value<int> rowid,
    });
typedef $KvUpdateCompanionBuilder =
    i1.KvCompanion Function({
      i0.Value<String> k,
      i0.Value<String?> vstring,
      i0.Value<int?> vint,
      i0.Value<double?> vdouble,
      i0.Value<bool?> vbool,
      i0.Value<int> metaCreatedAt,
      i0.Value<int> metaUpdatedAt,
      i0.Value<int> rowid,
    });

class $KvFilterComposer extends i0.Composer<i0.GeneratedDatabase, i1.Kv> {
  $KvFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get k => $composableBuilder(
    column: $table.k,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get vstring => $composableBuilder(
    column: $table.vstring,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get vint => $composableBuilder(
    column: $table.vint,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get vdouble => $composableBuilder(
    column: $table.vdouble,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get vbool => $composableBuilder(
    column: $table.vbool,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get metaCreatedAt => $composableBuilder(
    column: $table.metaCreatedAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get metaUpdatedAt => $composableBuilder(
    column: $table.metaUpdatedAt,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $KvOrderingComposer extends i0.Composer<i0.GeneratedDatabase, i1.Kv> {
  $KvOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get k => $composableBuilder(
    column: $table.k,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get vstring => $composableBuilder(
    column: $table.vstring,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get vint => $composableBuilder(
    column: $table.vint,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get vdouble => $composableBuilder(
    column: $table.vdouble,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get vbool => $composableBuilder(
    column: $table.vbool,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get metaCreatedAt => $composableBuilder(
    column: $table.metaCreatedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get metaUpdatedAt => $composableBuilder(
    column: $table.metaUpdatedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $KvAnnotationComposer extends i0.Composer<i0.GeneratedDatabase, i1.Kv> {
  $KvAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get k =>
      $composableBuilder(column: $table.k, builder: (column) => column);

  i0.GeneratedColumn<String> get vstring =>
      $composableBuilder(column: $table.vstring, builder: (column) => column);

  i0.GeneratedColumn<int> get vint =>
      $composableBuilder(column: $table.vint, builder: (column) => column);

  i0.GeneratedColumn<double> get vdouble =>
      $composableBuilder(column: $table.vdouble, builder: (column) => column);

  i0.GeneratedColumn<bool> get vbool =>
      $composableBuilder(column: $table.vbool, builder: (column) => column);

  i0.GeneratedColumn<int> get metaCreatedAt => $composableBuilder(
    column: $table.metaCreatedAt,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get metaUpdatedAt => $composableBuilder(
    column: $table.metaUpdatedAt,
    builder: (column) => column,
  );
}

class $KvTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.Kv,
          i1.KvRow,
          i1.$KvFilterComposer,
          i1.$KvOrderingComposer,
          i1.$KvAnnotationComposer,
          $KvCreateCompanionBuilder,
          $KvUpdateCompanionBuilder,
          (i1.KvRow, i0.BaseReferences<i0.GeneratedDatabase, i1.Kv, i1.KvRow>),
          i1.KvRow,
          i0.PrefetchHooks Function()
        > {
  $KvTableManager(i0.GeneratedDatabase db, i1.Kv table)
    : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$KvFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$KvOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$KvAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> k = const i0.Value.absent(),
                i0.Value<String?> vstring = const i0.Value.absent(),
                i0.Value<int?> vint = const i0.Value.absent(),
                i0.Value<double?> vdouble = const i0.Value.absent(),
                i0.Value<bool?> vbool = const i0.Value.absent(),
                i0.Value<int> metaCreatedAt = const i0.Value.absent(),
                i0.Value<int> metaUpdatedAt = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.KvCompanion(
                k: k,
                vstring: vstring,
                vint: vint,
                vdouble: vdouble,
                vbool: vbool,
                metaCreatedAt: metaCreatedAt,
                metaUpdatedAt: metaUpdatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String k,
                i0.Value<String?> vstring = const i0.Value.absent(),
                i0.Value<int?> vint = const i0.Value.absent(),
                i0.Value<double?> vdouble = const i0.Value.absent(),
                i0.Value<bool?> vbool = const i0.Value.absent(),
                i0.Value<int> metaCreatedAt = const i0.Value.absent(),
                i0.Value<int> metaUpdatedAt = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.KvCompanion.insert(
                k: k,
                vstring: vstring,
                vint: vint,
                vdouble: vdouble,
                vbool: vbool,
                metaCreatedAt: metaCreatedAt,
                metaUpdatedAt: metaUpdatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), i0.BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $KvProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.Kv,
      i1.KvRow,
      i1.$KvFilterComposer,
      i1.$KvOrderingComposer,
      i1.$KvAnnotationComposer,
      $KvCreateCompanionBuilder,
      $KvUpdateCompanionBuilder,
      (i1.KvRow, i0.BaseReferences<i0.GeneratedDatabase, i1.Kv, i1.KvRow>),
      i1.KvRow,
      i0.PrefetchHooks Function()
    >;

class Kv extends i0.Table with i0.TableInfo<Kv, i1.KvRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  Kv(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _kMeta = const i0.VerificationMeta('k');
  late final i0.GeneratedColumn<String> k = i0.GeneratedColumn<String>(
    'k',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (k <> \'\')',
  );
  static const i0.VerificationMeta _vstringMeta = const i0.VerificationMeta(
    'vstring',
  );
  late final i0.GeneratedColumn<String> vstring = i0.GeneratedColumn<String>(
    'vstring',
    aliasedName,
    true,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _vintMeta = const i0.VerificationMeta(
    'vint',
  );
  late final i0.GeneratedColumn<int> vint = i0.GeneratedColumn<int>(
    'vint',
    aliasedName,
    true,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _vdoubleMeta = const i0.VerificationMeta(
    'vdouble',
  );
  late final i0.GeneratedColumn<double> vdouble = i0.GeneratedColumn<double>(
    'vdouble',
    aliasedName,
    true,
    type: i0.DriftSqlType.double,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const i0.VerificationMeta _vboolMeta = const i0.VerificationMeta(
    'vbool',
  );
  late final i0.GeneratedColumn<bool> vbool = i0.GeneratedColumn<bool>(
    'vbool',
    aliasedName,
    true,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (vbool IN (0, 1))',
  );
  static const i0.VerificationMeta _metaCreatedAtMeta =
      const i0.VerificationMeta('metaCreatedAt');
  late final i0.GeneratedColumn<int> metaCreatedAt = i0.GeneratedColumn<int>(
    'meta_created_at',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT (strftime(\'%s\', \'now\'))',
    defaultValue: const i0.CustomExpression('strftime(\'%s\', \'now\')'),
  );
  static const i0.VerificationMeta _metaUpdatedAtMeta =
      const i0.VerificationMeta('metaUpdatedAt');
  late final i0.GeneratedColumn<int> metaUpdatedAt = i0.GeneratedColumn<int>(
    'meta_updated_at',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints:
        'NOT NULL DEFAULT (strftime(\'%s\', \'now\')) CHECK (meta_updated_at >= meta_created_at)',
    defaultValue: const i0.CustomExpression('strftime(\'%s\', \'now\')'),
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    k,
    vstring,
    vint,
    vdouble,
    vbool,
    metaCreatedAt,
    metaUpdatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'kv';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.KvRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('k')) {
      context.handle(_kMeta, k.isAcceptableOrUnknown(data['k']!, _kMeta));
    } else if (isInserting) {
      context.missing(_kMeta);
    }
    if (data.containsKey('vstring')) {
      context.handle(
        _vstringMeta,
        vstring.isAcceptableOrUnknown(data['vstring']!, _vstringMeta),
      );
    }
    if (data.containsKey('vint')) {
      context.handle(
        _vintMeta,
        vint.isAcceptableOrUnknown(data['vint']!, _vintMeta),
      );
    }
    if (data.containsKey('vdouble')) {
      context.handle(
        _vdoubleMeta,
        vdouble.isAcceptableOrUnknown(data['vdouble']!, _vdoubleMeta),
      );
    }
    if (data.containsKey('vbool')) {
      context.handle(
        _vboolMeta,
        vbool.isAcceptableOrUnknown(data['vbool']!, _vboolMeta),
      );
    }
    if (data.containsKey('meta_created_at')) {
      context.handle(
        _metaCreatedAtMeta,
        metaCreatedAt.isAcceptableOrUnknown(
          data['meta_created_at']!,
          _metaCreatedAtMeta,
        ),
      );
    }
    if (data.containsKey('meta_updated_at')) {
      context.handle(
        _metaUpdatedAtMeta,
        metaUpdatedAt.isAcceptableOrUnknown(
          data['meta_updated_at']!,
          _metaUpdatedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {k};
  @override
  i1.KvRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.KvRow(
      k: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}k'],
      )!,
      vstring: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}vstring'],
      ),
      vint: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}vint'],
      ),
      vdouble: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}vdouble'],
      ),
      vbool: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}vbool'],
      ),
      metaCreatedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}meta_created_at'],
      )!,
      metaUpdatedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}meta_updated_at'],
      )!,
    );
  }

  @override
  Kv createAlias(String alias) {
    return Kv(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  List<String> get customConstraints => const [
    'CHECK((vstring IS NOT NULL)+(vint IS NOT NULL)+(vdouble IS NOT NULL)+(vbool IS NOT NULL)<= 1)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class KvRow extends i0.DataClass implements i0.Insertable<i1.KvRow> {
  /// The key.
  final String k;

  /// A string value.
  final String? vstring;

  /// An integer value.
  final int? vint;

  /// A floating point value.
  final double? vdouble;

  /// A boolean value, 0 or 1.
  final bool? vbool;

  /// When the row was made, seconds since the epoch.
  final int metaCreatedAt;

  /// When the row last changed, seconds since the epoch.
  final int metaUpdatedAt;
  const KvRow({
    required this.k,
    this.vstring,
    this.vint,
    this.vdouble,
    this.vbool,
    required this.metaCreatedAt,
    required this.metaUpdatedAt,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['k'] = i0.Variable<String>(k);
    if (!nullToAbsent || vstring != null) {
      map['vstring'] = i0.Variable<String>(vstring);
    }
    if (!nullToAbsent || vint != null) {
      map['vint'] = i0.Variable<int>(vint);
    }
    if (!nullToAbsent || vdouble != null) {
      map['vdouble'] = i0.Variable<double>(vdouble);
    }
    if (!nullToAbsent || vbool != null) {
      map['vbool'] = i0.Variable<bool>(vbool);
    }
    map['meta_created_at'] = i0.Variable<int>(metaCreatedAt);
    map['meta_updated_at'] = i0.Variable<int>(metaUpdatedAt);
    return map;
  }

  i1.KvCompanion toCompanion(bool nullToAbsent) {
    return i1.KvCompanion(
      k: i0.Value(k),
      vstring: vstring == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(vstring),
      vint: vint == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(vint),
      vdouble: vdouble == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(vdouble),
      vbool: vbool == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(vbool),
      metaCreatedAt: i0.Value(metaCreatedAt),
      metaUpdatedAt: i0.Value(metaUpdatedAt),
    );
  }

  factory KvRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return KvRow(
      k: serializer.fromJson<String>(json['k']),
      vstring: serializer.fromJson<String?>(json['vstring']),
      vint: serializer.fromJson<int?>(json['vint']),
      vdouble: serializer.fromJson<double?>(json['vdouble']),
      vbool: serializer.fromJson<bool?>(json['vbool']),
      metaCreatedAt: serializer.fromJson<int>(json['meta_created_at']),
      metaUpdatedAt: serializer.fromJson<int>(json['meta_updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'k': serializer.toJson<String>(k),
      'vstring': serializer.toJson<String?>(vstring),
      'vint': serializer.toJson<int?>(vint),
      'vdouble': serializer.toJson<double?>(vdouble),
      'vbool': serializer.toJson<bool?>(vbool),
      'meta_created_at': serializer.toJson<int>(metaCreatedAt),
      'meta_updated_at': serializer.toJson<int>(metaUpdatedAt),
    };
  }

  i1.KvRow copyWith({
    String? k,
    i0.Value<String?> vstring = const i0.Value.absent(),
    i0.Value<int?> vint = const i0.Value.absent(),
    i0.Value<double?> vdouble = const i0.Value.absent(),
    i0.Value<bool?> vbool = const i0.Value.absent(),
    int? metaCreatedAt,
    int? metaUpdatedAt,
  }) => i1.KvRow(
    k: k ?? this.k,
    vstring: vstring.present ? vstring.value : this.vstring,
    vint: vint.present ? vint.value : this.vint,
    vdouble: vdouble.present ? vdouble.value : this.vdouble,
    vbool: vbool.present ? vbool.value : this.vbool,
    metaCreatedAt: metaCreatedAt ?? this.metaCreatedAt,
    metaUpdatedAt: metaUpdatedAt ?? this.metaUpdatedAt,
  );
  KvRow copyWithCompanion(i1.KvCompanion data) {
    return KvRow(
      k: data.k.present ? data.k.value : this.k,
      vstring: data.vstring.present ? data.vstring.value : this.vstring,
      vint: data.vint.present ? data.vint.value : this.vint,
      vdouble: data.vdouble.present ? data.vdouble.value : this.vdouble,
      vbool: data.vbool.present ? data.vbool.value : this.vbool,
      metaCreatedAt: data.metaCreatedAt.present
          ? data.metaCreatedAt.value
          : this.metaCreatedAt,
      metaUpdatedAt: data.metaUpdatedAt.present
          ? data.metaUpdatedAt.value
          : this.metaUpdatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KvRow(')
          ..write('k: $k, ')
          ..write('vstring: $vstring, ')
          ..write('vint: $vint, ')
          ..write('vdouble: $vdouble, ')
          ..write('vbool: $vbool, ')
          ..write('metaCreatedAt: $metaCreatedAt, ')
          ..write('metaUpdatedAt: $metaUpdatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    k,
    vstring,
    vint,
    vdouble,
    vbool,
    metaCreatedAt,
    metaUpdatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.KvRow &&
          other.k == this.k &&
          other.vstring == this.vstring &&
          other.vint == this.vint &&
          other.vdouble == this.vdouble &&
          other.vbool == this.vbool &&
          other.metaCreatedAt == this.metaCreatedAt &&
          other.metaUpdatedAt == this.metaUpdatedAt);
}

class KvCompanion extends i0.UpdateCompanion<i1.KvRow> {
  final i0.Value<String> k;
  final i0.Value<String?> vstring;
  final i0.Value<int?> vint;
  final i0.Value<double?> vdouble;
  final i0.Value<bool?> vbool;
  final i0.Value<int> metaCreatedAt;
  final i0.Value<int> metaUpdatedAt;
  final i0.Value<int> rowid;
  const KvCompanion({
    this.k = const i0.Value.absent(),
    this.vstring = const i0.Value.absent(),
    this.vint = const i0.Value.absent(),
    this.vdouble = const i0.Value.absent(),
    this.vbool = const i0.Value.absent(),
    this.metaCreatedAt = const i0.Value.absent(),
    this.metaUpdatedAt = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  KvCompanion.insert({
    required String k,
    this.vstring = const i0.Value.absent(),
    this.vint = const i0.Value.absent(),
    this.vdouble = const i0.Value.absent(),
    this.vbool = const i0.Value.absent(),
    this.metaCreatedAt = const i0.Value.absent(),
    this.metaUpdatedAt = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : k = i0.Value(k);
  static i0.Insertable<i1.KvRow> custom({
    i0.Expression<String>? k,
    i0.Expression<String>? vstring,
    i0.Expression<int>? vint,
    i0.Expression<double>? vdouble,
    i0.Expression<bool>? vbool,
    i0.Expression<int>? metaCreatedAt,
    i0.Expression<int>? metaUpdatedAt,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (k != null) 'k': k,
      if (vstring != null) 'vstring': vstring,
      if (vint != null) 'vint': vint,
      if (vdouble != null) 'vdouble': vdouble,
      if (vbool != null) 'vbool': vbool,
      if (metaCreatedAt != null) 'meta_created_at': metaCreatedAt,
      if (metaUpdatedAt != null) 'meta_updated_at': metaUpdatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.KvCompanion copyWith({
    i0.Value<String>? k,
    i0.Value<String?>? vstring,
    i0.Value<int?>? vint,
    i0.Value<double?>? vdouble,
    i0.Value<bool?>? vbool,
    i0.Value<int>? metaCreatedAt,
    i0.Value<int>? metaUpdatedAt,
    i0.Value<int>? rowid,
  }) {
    return i1.KvCompanion(
      k: k ?? this.k,
      vstring: vstring ?? this.vstring,
      vint: vint ?? this.vint,
      vdouble: vdouble ?? this.vdouble,
      vbool: vbool ?? this.vbool,
      metaCreatedAt: metaCreatedAt ?? this.metaCreatedAt,
      metaUpdatedAt: metaUpdatedAt ?? this.metaUpdatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (k.present) {
      map['k'] = i0.Variable<String>(k.value);
    }
    if (vstring.present) {
      map['vstring'] = i0.Variable<String>(vstring.value);
    }
    if (vint.present) {
      map['vint'] = i0.Variable<int>(vint.value);
    }
    if (vdouble.present) {
      map['vdouble'] = i0.Variable<double>(vdouble.value);
    }
    if (vbool.present) {
      map['vbool'] = i0.Variable<bool>(vbool.value);
    }
    if (metaCreatedAt.present) {
      map['meta_created_at'] = i0.Variable<int>(metaCreatedAt.value);
    }
    if (metaUpdatedAt.present) {
      map['meta_updated_at'] = i0.Variable<int>(metaUpdatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KvCompanion(')
          ..write('k: $k, ')
          ..write('vstring: $vstring, ')
          ..write('vint: $vint, ')
          ..write('vdouble: $vdouble, ')
          ..write('vbool: $vbool, ')
          ..write('metaCreatedAt: $metaCreatedAt, ')
          ..write('metaUpdatedAt: $metaUpdatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

i0.Trigger get kvMetaUpdatedAtTrig => i0.Trigger(
  'CREATE TRIGGER IF NOT EXISTS kv_meta_updated_at_trig AFTER UPDATE ON kv BEGIN UPDATE kv SET meta_updated_at = strftime(\'%s\', \'now\') WHERE k = NEW.k;END',
  'kv_meta_updated_at_trig',
);
