// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'message_cache_database.dart';

// ignore_for_file: type=lint
class $CachedMessagesTable extends CachedMessages
    with TableInfo<$CachedMessagesTable, MessageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderMeta = const VerificationMeta('sender');
  @override
  late final GeneratedColumn<String> sender = GeneratedColumn<String>(
    'sender',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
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
  VerificationContext validateIntegrity(
    Insertable<MessageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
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
  Set<GeneratedColumn> get $primaryKey => {chatId, id};
  @override
  MessageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MessageRow(
      chatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sender: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
    );
  }

  @override
  $CachedMessagesTable createAlias(String alias) {
    return $CachedMessagesTable(attachedDatabase, alias);
  }
}

class MessageRow extends DataClass implements Insertable<MessageRow> {
  /// The host's chat key.
  final String chatId;

  /// The message id in its chat.
  final int id;

  /// The message's sender.
  final String sender;

  /// When the message was made, microseconds since the epoch.
  final int createdAt;

  /// When the message last changed, microseconds since the epoch.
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
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['chat_id'] = Variable<String>(chatId);
    map['id'] = Variable<int>(id);
    map['sender'] = Variable<String>(sender);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['body'] = Variable<String>(body);
    return map;
  }

  CachedMessagesCompanion toCompanion(bool nullToAbsent) {
    return CachedMessagesCompanion(
      chatId: Value(chatId),
      id: Value(id),
      sender: Value(sender),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      body: Value(body),
    );
  }

  factory MessageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MessageRow(
      chatId: serializer.fromJson<String>(json['chatId']),
      id: serializer.fromJson<int>(json['id']),
      sender: serializer.fromJson<String>(json['sender']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chatId': serializer.toJson<String>(chatId),
      'id': serializer.toJson<int>(id),
      'sender': serializer.toJson<String>(sender),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'body': serializer.toJson<String>(body),
    };
  }

  MessageRow copyWith({
    String? chatId,
    int? id,
    String? sender,
    int? createdAt,
    int? updatedAt,
    bool? deleted,
    String? body,
  }) => MessageRow(
    chatId: chatId ?? this.chatId,
    id: id ?? this.id,
    sender: sender ?? this.sender,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    body: body ?? this.body,
  );
  MessageRow copyWithCompanion(CachedMessagesCompanion data) {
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
      (other is MessageRow &&
          other.chatId == this.chatId &&
          other.id == this.id &&
          other.sender == this.sender &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.body == this.body);
}

class CachedMessagesCompanion extends UpdateCompanion<MessageRow> {
  final Value<String> chatId;
  final Value<int> id;
  final Value<String> sender;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<bool> deleted;
  final Value<String> body;
  final Value<int> rowid;
  const CachedMessagesCompanion({
    this.chatId = const Value.absent(),
    this.id = const Value.absent(),
    this.sender = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedMessagesCompanion.insert({
    required String chatId,
    required int id,
    required String sender,
    required int createdAt,
    required int updatedAt,
    this.deleted = const Value.absent(),
    required String body,
    this.rowid = const Value.absent(),
  }) : chatId = Value(chatId),
       id = Value(id),
       sender = Value(sender),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       body = Value(body);
  static Insertable<MessageRow> custom({
    Expression<String>? chatId,
    Expression<int>? id,
    Expression<String>? sender,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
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

  CachedMessagesCompanion copyWith({
    Value<String>? chatId,
    Value<int>? id,
    Value<String>? sender,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<bool>? deleted,
    Value<String>? body,
    Value<int>? rowid,
  }) {
    return CachedMessagesCompanion(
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
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sender.present) {
      map['sender'] = Variable<String>(sender.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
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

class $CompleteSpansTable extends CompleteSpans
    with TableInfo<$CompleteSpansTable, SpanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CompleteSpansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromIdMeta = const VerificationMeta('fromId');
  @override
  late final GeneratedColumn<int> fromId = GeneratedColumn<int>(
    'from_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toIdMeta = const VerificationMeta('toId');
  @override
  late final GeneratedColumn<int> toId = GeneratedColumn<int>(
    'to_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [chatId, fromId, toId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'complete_spans';
  @override
  VerificationContext validateIntegrity(
    Insertable<SpanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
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
  Set<GeneratedColumn> get $primaryKey => {chatId, fromId};
  @override
  SpanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SpanRow(
      chatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      fromId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_id'],
      )!,
      toId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_id'],
      )!,
    );
  }

  @override
  $CompleteSpansTable createAlias(String alias) {
    return $CompleteSpansTable(attachedDatabase, alias);
  }
}

class SpanRow extends DataClass implements Insertable<SpanRow> {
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
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['chat_id'] = Variable<String>(chatId);
    map['from_id'] = Variable<int>(fromId);
    map['to_id'] = Variable<int>(toId);
    return map;
  }

  CompleteSpansCompanion toCompanion(bool nullToAbsent) {
    return CompleteSpansCompanion(
      chatId: Value(chatId),
      fromId: Value(fromId),
      toId: Value(toId),
    );
  }

  factory SpanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SpanRow(
      chatId: serializer.fromJson<String>(json['chatId']),
      fromId: serializer.fromJson<int>(json['fromId']),
      toId: serializer.fromJson<int>(json['toId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chatId': serializer.toJson<String>(chatId),
      'fromId': serializer.toJson<int>(fromId),
      'toId': serializer.toJson<int>(toId),
    };
  }

  SpanRow copyWith({String? chatId, int? fromId, int? toId}) => SpanRow(
    chatId: chatId ?? this.chatId,
    fromId: fromId ?? this.fromId,
    toId: toId ?? this.toId,
  );
  SpanRow copyWithCompanion(CompleteSpansCompanion data) {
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
      (other is SpanRow &&
          other.chatId == this.chatId &&
          other.fromId == this.fromId &&
          other.toId == this.toId);
}

class CompleteSpansCompanion extends UpdateCompanion<SpanRow> {
  final Value<String> chatId;
  final Value<int> fromId;
  final Value<int> toId;
  final Value<int> rowid;
  const CompleteSpansCompanion({
    this.chatId = const Value.absent(),
    this.fromId = const Value.absent(),
    this.toId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CompleteSpansCompanion.insert({
    required String chatId,
    required int fromId,
    required int toId,
    this.rowid = const Value.absent(),
  }) : chatId = Value(chatId),
       fromId = Value(fromId),
       toId = Value(toId);
  static Insertable<SpanRow> custom({
    Expression<String>? chatId,
    Expression<int>? fromId,
    Expression<int>? toId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (fromId != null) 'from_id': fromId,
      if (toId != null) 'to_id': toId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CompleteSpansCompanion copyWith({
    Value<String>? chatId,
    Value<int>? fromId,
    Value<int>? toId,
    Value<int>? rowid,
  }) {
    return CompleteSpansCompanion(
      chatId: chatId ?? this.chatId,
      fromId: fromId ?? this.fromId,
      toId: toId ?? this.toId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (fromId.present) {
      map['from_id'] = Variable<int>(fromId.value);
    }
    if (toId.present) {
      map['to_id'] = Variable<int>(toId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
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

class $ChatBoundsTable extends ChatBounds
    with TableInfo<$ChatBoundsTable, BoundsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChatBoundsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _oldestIdMeta = const VerificationMeta(
    'oldestId',
  );
  @override
  late final GeneratedColumn<int> oldestId = GeneratedColumn<int>(
    'oldest_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _newestIdMeta = const VerificationMeta(
    'newestId',
  );
  @override
  late final GeneratedColumn<int> newestId = GeneratedColumn<int>(
    'newest_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reachedOldestMeta = const VerificationMeta(
    'reachedOldest',
  );
  @override
  late final GeneratedColumn<bool> reachedOldest = GeneratedColumn<bool>(
    'reached_oldest',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reached_oldest" IN (0, 1))',
    ),
  );
  static const VerificationMeta _reachedNewestMeta = const VerificationMeta(
    'reachedNewest',
  );
  @override
  late final GeneratedColumn<bool> reachedNewest = GeneratedColumn<bool>(
    'reached_newest',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reached_newest" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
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
  VerificationContext validateIntegrity(
    Insertable<BoundsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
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
  Set<GeneratedColumn> get $primaryKey => {chatId};
  @override
  BoundsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BoundsRow(
      chatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      oldestId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}oldest_id'],
      ),
      newestId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}newest_id'],
      ),
      reachedOldest: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reached_oldest'],
      )!,
      reachedNewest: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reached_newest'],
      )!,
    );
  }

  @override
  $ChatBoundsTable createAlias(String alias) {
    return $ChatBoundsTable(attachedDatabase, alias);
  }
}

class BoundsRow extends DataClass implements Insertable<BoundsRow> {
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
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['chat_id'] = Variable<String>(chatId);
    if (!nullToAbsent || oldestId != null) {
      map['oldest_id'] = Variable<int>(oldestId);
    }
    if (!nullToAbsent || newestId != null) {
      map['newest_id'] = Variable<int>(newestId);
    }
    map['reached_oldest'] = Variable<bool>(reachedOldest);
    map['reached_newest'] = Variable<bool>(reachedNewest);
    return map;
  }

  ChatBoundsCompanion toCompanion(bool nullToAbsent) {
    return ChatBoundsCompanion(
      chatId: Value(chatId),
      oldestId: oldestId == null && nullToAbsent
          ? const Value.absent()
          : Value(oldestId),
      newestId: newestId == null && nullToAbsent
          ? const Value.absent()
          : Value(newestId),
      reachedOldest: Value(reachedOldest),
      reachedNewest: Value(reachedNewest),
    );
  }

  factory BoundsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BoundsRow(
      chatId: serializer.fromJson<String>(json['chatId']),
      oldestId: serializer.fromJson<int?>(json['oldestId']),
      newestId: serializer.fromJson<int?>(json['newestId']),
      reachedOldest: serializer.fromJson<bool>(json['reachedOldest']),
      reachedNewest: serializer.fromJson<bool>(json['reachedNewest']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chatId': serializer.toJson<String>(chatId),
      'oldestId': serializer.toJson<int?>(oldestId),
      'newestId': serializer.toJson<int?>(newestId),
      'reachedOldest': serializer.toJson<bool>(reachedOldest),
      'reachedNewest': serializer.toJson<bool>(reachedNewest),
    };
  }

  BoundsRow copyWith({
    String? chatId,
    Value<int?> oldestId = const Value.absent(),
    Value<int?> newestId = const Value.absent(),
    bool? reachedOldest,
    bool? reachedNewest,
  }) => BoundsRow(
    chatId: chatId ?? this.chatId,
    oldestId: oldestId.present ? oldestId.value : this.oldestId,
    newestId: newestId.present ? newestId.value : this.newestId,
    reachedOldest: reachedOldest ?? this.reachedOldest,
    reachedNewest: reachedNewest ?? this.reachedNewest,
  );
  BoundsRow copyWithCompanion(ChatBoundsCompanion data) {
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
      (other is BoundsRow &&
          other.chatId == this.chatId &&
          other.oldestId == this.oldestId &&
          other.newestId == this.newestId &&
          other.reachedOldest == this.reachedOldest &&
          other.reachedNewest == this.reachedNewest);
}

class ChatBoundsCompanion extends UpdateCompanion<BoundsRow> {
  final Value<String> chatId;
  final Value<int?> oldestId;
  final Value<int?> newestId;
  final Value<bool> reachedOldest;
  final Value<bool> reachedNewest;
  final Value<int> rowid;
  const ChatBoundsCompanion({
    this.chatId = const Value.absent(),
    this.oldestId = const Value.absent(),
    this.newestId = const Value.absent(),
    this.reachedOldest = const Value.absent(),
    this.reachedNewest = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChatBoundsCompanion.insert({
    required String chatId,
    this.oldestId = const Value.absent(),
    this.newestId = const Value.absent(),
    required bool reachedOldest,
    required bool reachedNewest,
    this.rowid = const Value.absent(),
  }) : chatId = Value(chatId),
       reachedOldest = Value(reachedOldest),
       reachedNewest = Value(reachedNewest);
  static Insertable<BoundsRow> custom({
    Expression<String>? chatId,
    Expression<int>? oldestId,
    Expression<int>? newestId,
    Expression<bool>? reachedOldest,
    Expression<bool>? reachedNewest,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (oldestId != null) 'oldest_id': oldestId,
      if (newestId != null) 'newest_id': newestId,
      if (reachedOldest != null) 'reached_oldest': reachedOldest,
      if (reachedNewest != null) 'reached_newest': reachedNewest,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChatBoundsCompanion copyWith({
    Value<String>? chatId,
    Value<int?>? oldestId,
    Value<int?>? newestId,
    Value<bool>? reachedOldest,
    Value<bool>? reachedNewest,
    Value<int>? rowid,
  }) {
    return ChatBoundsCompanion(
      chatId: chatId ?? this.chatId,
      oldestId: oldestId ?? this.oldestId,
      newestId: newestId ?? this.newestId,
      reachedOldest: reachedOldest ?? this.reachedOldest,
      reachedNewest: reachedNewest ?? this.reachedNewest,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (oldestId.present) {
      map['oldest_id'] = Variable<int>(oldestId.value);
    }
    if (newestId.present) {
      map['newest_id'] = Variable<int>(newestId.value);
    }
    if (reachedOldest.present) {
      map['reached_oldest'] = Variable<bool>(reachedOldest.value);
    }
    if (reachedNewest.present) {
      map['reached_newest'] = Variable<bool>(reachedNewest.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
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

class $CatchUpCursorsTable extends CatchUpCursors
    with TableInfo<$CatchUpCursorsTable, CursorRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CatchUpCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cursorMeta = const VerificationMeta('cursor');
  @override
  late final GeneratedColumn<String> cursor = GeneratedColumn<String>(
    'cursor',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [chatId, cursor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catch_up_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<CursorRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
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
  Set<GeneratedColumn> get $primaryKey => {chatId};
  @override
  CursorRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CursorRow(
      chatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cursor'],
      )!,
    );
  }

  @override
  $CatchUpCursorsTable createAlias(String alias) {
    return $CatchUpCursorsTable(attachedDatabase, alias);
  }
}

class CursorRow extends DataClass implements Insertable<CursorRow> {
  /// The host's chat key.
  final String chatId;

  /// The server's cursor, never read by the cache.
  final String cursor;
  const CursorRow({required this.chatId, required this.cursor});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['chat_id'] = Variable<String>(chatId);
    map['cursor'] = Variable<String>(cursor);
    return map;
  }

  CatchUpCursorsCompanion toCompanion(bool nullToAbsent) {
    return CatchUpCursorsCompanion(
      chatId: Value(chatId),
      cursor: Value(cursor),
    );
  }

  factory CursorRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CursorRow(
      chatId: serializer.fromJson<String>(json['chatId']),
      cursor: serializer.fromJson<String>(json['cursor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chatId': serializer.toJson<String>(chatId),
      'cursor': serializer.toJson<String>(cursor),
    };
  }

  CursorRow copyWith({String? chatId, String? cursor}) =>
      CursorRow(chatId: chatId ?? this.chatId, cursor: cursor ?? this.cursor);
  CursorRow copyWithCompanion(CatchUpCursorsCompanion data) {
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
      (other is CursorRow &&
          other.chatId == this.chatId &&
          other.cursor == this.cursor);
}

class CatchUpCursorsCompanion extends UpdateCompanion<CursorRow> {
  final Value<String> chatId;
  final Value<String> cursor;
  final Value<int> rowid;
  const CatchUpCursorsCompanion({
    this.chatId = const Value.absent(),
    this.cursor = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CatchUpCursorsCompanion.insert({
    required String chatId,
    required String cursor,
    this.rowid = const Value.absent(),
  }) : chatId = Value(chatId),
       cursor = Value(cursor);
  static Insertable<CursorRow> custom({
    Expression<String>? chatId,
    Expression<String>? cursor,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (chatId != null) 'chat_id': chatId,
      if (cursor != null) 'cursor': cursor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CatchUpCursorsCompanion copyWith({
    Value<String>? chatId,
    Value<String>? cursor,
    Value<int>? rowid,
  }) {
    return CatchUpCursorsCompanion(
      chatId: chatId ?? this.chatId,
      cursor: cursor ?? this.cursor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (cursor.present) {
      map['cursor'] = Variable<String>(cursor.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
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

abstract class _$MessageCacheDatabase extends GeneratedDatabase {
  _$MessageCacheDatabase(QueryExecutor e) : super(e);
  $MessageCacheDatabaseManager get managers =>
      $MessageCacheDatabaseManager(this);
  late final $CachedMessagesTable cachedMessages = $CachedMessagesTable(this);
  late final $CompleteSpansTable completeSpans = $CompleteSpansTable(this);
  late final $ChatBoundsTable chatBounds = $ChatBoundsTable(this);
  late final $CatchUpCursorsTable catchUpCursors = $CatchUpCursorsTable(this);
  late final Index cachedMessagesUpdated = Index(
    'cached_messages_updated',
    'CREATE INDEX cached_messages_updated ON cached_messages (chat_id, updated_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    cachedMessages,
    completeSpans,
    chatBounds,
    catchUpCursors,
    cachedMessagesUpdated,
  ];
}

typedef $$CachedMessagesTableCreateCompanionBuilder =
    CachedMessagesCompanion Function({
      required String chatId,
      required int id,
      required String sender,
      required int createdAt,
      required int updatedAt,
      Value<bool> deleted,
      required String body,
      Value<int> rowid,
    });
typedef $$CachedMessagesTableUpdateCompanionBuilder =
    CachedMessagesCompanion Function({
      Value<String> chatId,
      Value<int> id,
      Value<String> sender,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<bool> deleted,
      Value<String> body,
      Value<int> rowid,
    });

class $$CachedMessagesTableFilterComposer
    extends Composer<_$MessageCacheDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedMessagesTableOrderingComposer
    extends Composer<_$MessageCacheDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedMessagesTableAnnotationComposer
    extends Composer<_$MessageCacheDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sender =>
      $composableBuilder(column: $table.sender, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$CachedMessagesTableTableManager
    extends
        RootTableManager<
          _$MessageCacheDatabase,
          $CachedMessagesTable,
          MessageRow,
          $$CachedMessagesTableFilterComposer,
          $$CachedMessagesTableOrderingComposer,
          $$CachedMessagesTableAnnotationComposer,
          $$CachedMessagesTableCreateCompanionBuilder,
          $$CachedMessagesTableUpdateCompanionBuilder,
          (
            MessageRow,
            BaseReferences<
              _$MessageCacheDatabase,
              $CachedMessagesTable,
              MessageRow
            >,
          ),
          MessageRow,
          PrefetchHooks Function()
        > {
  $$CachedMessagesTableTableManager(
    _$MessageCacheDatabase db,
    $CachedMessagesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> chatId = const Value.absent(),
                Value<int> id = const Value.absent(),
                Value<String> sender = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedMessagesCompanion(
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
                Value<bool> deleted = const Value.absent(),
                required String body,
                Value<int> rowid = const Value.absent(),
              }) => CachedMessagesCompanion.insert(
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
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$MessageCacheDatabase,
      $CachedMessagesTable,
      MessageRow,
      $$CachedMessagesTableFilterComposer,
      $$CachedMessagesTableOrderingComposer,
      $$CachedMessagesTableAnnotationComposer,
      $$CachedMessagesTableCreateCompanionBuilder,
      $$CachedMessagesTableUpdateCompanionBuilder,
      (
        MessageRow,
        BaseReferences<
          _$MessageCacheDatabase,
          $CachedMessagesTable,
          MessageRow
        >,
      ),
      MessageRow,
      PrefetchHooks Function()
    >;
typedef $$CompleteSpansTableCreateCompanionBuilder =
    CompleteSpansCompanion Function({
      required String chatId,
      required int fromId,
      required int toId,
      Value<int> rowid,
    });
typedef $$CompleteSpansTableUpdateCompanionBuilder =
    CompleteSpansCompanion Function({
      Value<String> chatId,
      Value<int> fromId,
      Value<int> toId,
      Value<int> rowid,
    });

class $$CompleteSpansTableFilterComposer
    extends Composer<_$MessageCacheDatabase, $CompleteSpansTable> {
  $$CompleteSpansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromId => $composableBuilder(
    column: $table.fromId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toId => $composableBuilder(
    column: $table.toId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CompleteSpansTableOrderingComposer
    extends Composer<_$MessageCacheDatabase, $CompleteSpansTable> {
  $$CompleteSpansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromId => $composableBuilder(
    column: $table.fromId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toId => $composableBuilder(
    column: $table.toId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CompleteSpansTableAnnotationComposer
    extends Composer<_$MessageCacheDatabase, $CompleteSpansTable> {
  $$CompleteSpansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  GeneratedColumn<int> get fromId =>
      $composableBuilder(column: $table.fromId, builder: (column) => column);

  GeneratedColumn<int> get toId =>
      $composableBuilder(column: $table.toId, builder: (column) => column);
}

class $$CompleteSpansTableTableManager
    extends
        RootTableManager<
          _$MessageCacheDatabase,
          $CompleteSpansTable,
          SpanRow,
          $$CompleteSpansTableFilterComposer,
          $$CompleteSpansTableOrderingComposer,
          $$CompleteSpansTableAnnotationComposer,
          $$CompleteSpansTableCreateCompanionBuilder,
          $$CompleteSpansTableUpdateCompanionBuilder,
          (
            SpanRow,
            BaseReferences<
              _$MessageCacheDatabase,
              $CompleteSpansTable,
              SpanRow
            >,
          ),
          SpanRow,
          PrefetchHooks Function()
        > {
  $$CompleteSpansTableTableManager(
    _$MessageCacheDatabase db,
    $CompleteSpansTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CompleteSpansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CompleteSpansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CompleteSpansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> chatId = const Value.absent(),
                Value<int> fromId = const Value.absent(),
                Value<int> toId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CompleteSpansCompanion(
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
                Value<int> rowid = const Value.absent(),
              }) => CompleteSpansCompanion.insert(
                chatId: chatId,
                fromId: fromId,
                toId: toId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CompleteSpansTableProcessedTableManager =
    ProcessedTableManager<
      _$MessageCacheDatabase,
      $CompleteSpansTable,
      SpanRow,
      $$CompleteSpansTableFilterComposer,
      $$CompleteSpansTableOrderingComposer,
      $$CompleteSpansTableAnnotationComposer,
      $$CompleteSpansTableCreateCompanionBuilder,
      $$CompleteSpansTableUpdateCompanionBuilder,
      (
        SpanRow,
        BaseReferences<_$MessageCacheDatabase, $CompleteSpansTable, SpanRow>,
      ),
      SpanRow,
      PrefetchHooks Function()
    >;
typedef $$ChatBoundsTableCreateCompanionBuilder =
    ChatBoundsCompanion Function({
      required String chatId,
      Value<int?> oldestId,
      Value<int?> newestId,
      required bool reachedOldest,
      required bool reachedNewest,
      Value<int> rowid,
    });
typedef $$ChatBoundsTableUpdateCompanionBuilder =
    ChatBoundsCompanion Function({
      Value<String> chatId,
      Value<int?> oldestId,
      Value<int?> newestId,
      Value<bool> reachedOldest,
      Value<bool> reachedNewest,
      Value<int> rowid,
    });

class $$ChatBoundsTableFilterComposer
    extends Composer<_$MessageCacheDatabase, $ChatBoundsTable> {
  $$ChatBoundsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get oldestId => $composableBuilder(
    column: $table.oldestId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get newestId => $composableBuilder(
    column: $table.newestId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reachedOldest => $composableBuilder(
    column: $table.reachedOldest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reachedNewest => $composableBuilder(
    column: $table.reachedNewest,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChatBoundsTableOrderingComposer
    extends Composer<_$MessageCacheDatabase, $ChatBoundsTable> {
  $$ChatBoundsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get oldestId => $composableBuilder(
    column: $table.oldestId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get newestId => $composableBuilder(
    column: $table.newestId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reachedOldest => $composableBuilder(
    column: $table.reachedOldest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reachedNewest => $composableBuilder(
    column: $table.reachedNewest,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChatBoundsTableAnnotationComposer
    extends Composer<_$MessageCacheDatabase, $ChatBoundsTable> {
  $$ChatBoundsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  GeneratedColumn<int> get oldestId =>
      $composableBuilder(column: $table.oldestId, builder: (column) => column);

  GeneratedColumn<int> get newestId =>
      $composableBuilder(column: $table.newestId, builder: (column) => column);

  GeneratedColumn<bool> get reachedOldest => $composableBuilder(
    column: $table.reachedOldest,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get reachedNewest => $composableBuilder(
    column: $table.reachedNewest,
    builder: (column) => column,
  );
}

class $$ChatBoundsTableTableManager
    extends
        RootTableManager<
          _$MessageCacheDatabase,
          $ChatBoundsTable,
          BoundsRow,
          $$ChatBoundsTableFilterComposer,
          $$ChatBoundsTableOrderingComposer,
          $$ChatBoundsTableAnnotationComposer,
          $$ChatBoundsTableCreateCompanionBuilder,
          $$ChatBoundsTableUpdateCompanionBuilder,
          (
            BoundsRow,
            BaseReferences<_$MessageCacheDatabase, $ChatBoundsTable, BoundsRow>,
          ),
          BoundsRow,
          PrefetchHooks Function()
        > {
  $$ChatBoundsTableTableManager(
    _$MessageCacheDatabase db,
    $ChatBoundsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChatBoundsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChatBoundsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChatBoundsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> chatId = const Value.absent(),
                Value<int?> oldestId = const Value.absent(),
                Value<int?> newestId = const Value.absent(),
                Value<bool> reachedOldest = const Value.absent(),
                Value<bool> reachedNewest = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChatBoundsCompanion(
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
                Value<int?> oldestId = const Value.absent(),
                Value<int?> newestId = const Value.absent(),
                required bool reachedOldest,
                required bool reachedNewest,
                Value<int> rowid = const Value.absent(),
              }) => ChatBoundsCompanion.insert(
                chatId: chatId,
                oldestId: oldestId,
                newestId: newestId,
                reachedOldest: reachedOldest,
                reachedNewest: reachedNewest,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChatBoundsTableProcessedTableManager =
    ProcessedTableManager<
      _$MessageCacheDatabase,
      $ChatBoundsTable,
      BoundsRow,
      $$ChatBoundsTableFilterComposer,
      $$ChatBoundsTableOrderingComposer,
      $$ChatBoundsTableAnnotationComposer,
      $$ChatBoundsTableCreateCompanionBuilder,
      $$ChatBoundsTableUpdateCompanionBuilder,
      (
        BoundsRow,
        BaseReferences<_$MessageCacheDatabase, $ChatBoundsTable, BoundsRow>,
      ),
      BoundsRow,
      PrefetchHooks Function()
    >;
typedef $$CatchUpCursorsTableCreateCompanionBuilder =
    CatchUpCursorsCompanion Function({
      required String chatId,
      required String cursor,
      Value<int> rowid,
    });
typedef $$CatchUpCursorsTableUpdateCompanionBuilder =
    CatchUpCursorsCompanion Function({
      Value<String> chatId,
      Value<String> cursor,
      Value<int> rowid,
    });

class $$CatchUpCursorsTableFilterComposer
    extends Composer<_$MessageCacheDatabase, $CatchUpCursorsTable> {
  $$CatchUpCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CatchUpCursorsTableOrderingComposer
    extends Composer<_$MessageCacheDatabase, $CatchUpCursorsTable> {
  $$CatchUpCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chatId => $composableBuilder(
    column: $table.chatId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CatchUpCursorsTableAnnotationComposer
    extends Composer<_$MessageCacheDatabase, $CatchUpCursorsTable> {
  $$CatchUpCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  GeneratedColumn<String> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);
}

class $$CatchUpCursorsTableTableManager
    extends
        RootTableManager<
          _$MessageCacheDatabase,
          $CatchUpCursorsTable,
          CursorRow,
          $$CatchUpCursorsTableFilterComposer,
          $$CatchUpCursorsTableOrderingComposer,
          $$CatchUpCursorsTableAnnotationComposer,
          $$CatchUpCursorsTableCreateCompanionBuilder,
          $$CatchUpCursorsTableUpdateCompanionBuilder,
          (
            CursorRow,
            BaseReferences<
              _$MessageCacheDatabase,
              $CatchUpCursorsTable,
              CursorRow
            >,
          ),
          CursorRow,
          PrefetchHooks Function()
        > {
  $$CatchUpCursorsTableTableManager(
    _$MessageCacheDatabase db,
    $CatchUpCursorsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CatchUpCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CatchUpCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CatchUpCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> chatId = const Value.absent(),
                Value<String> cursor = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CatchUpCursorsCompanion(
                chatId: chatId,
                cursor: cursor,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String chatId,
                required String cursor,
                Value<int> rowid = const Value.absent(),
              }) => CatchUpCursorsCompanion.insert(
                chatId: chatId,
                cursor: cursor,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CatchUpCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$MessageCacheDatabase,
      $CatchUpCursorsTable,
      CursorRow,
      $$CatchUpCursorsTableFilterComposer,
      $$CatchUpCursorsTableOrderingComposer,
      $$CatchUpCursorsTableAnnotationComposer,
      $$CatchUpCursorsTableCreateCompanionBuilder,
      $$CatchUpCursorsTableUpdateCompanionBuilder,
      (
        CursorRow,
        BaseReferences<_$MessageCacheDatabase, $CatchUpCursorsTable, CursorRow>,
      ),
      CursorRow,
      PrefetchHooks Function()
    >;

class $MessageCacheDatabaseManager {
  final _$MessageCacheDatabase _db;
  $MessageCacheDatabaseManager(this._db);
  $$CachedMessagesTableTableManager get cachedMessages =>
      $$CachedMessagesTableTableManager(_db, _db.cachedMessages);
  $$CompleteSpansTableTableManager get completeSpans =>
      $$CompleteSpansTableTableManager(_db, _db.completeSpans);
  $$ChatBoundsTableTableManager get chatBounds =>
      $$ChatBoundsTableTableManager(_db, _db.chatBounds);
  $$CatchUpCursorsTableTableManager get catchUpCursors =>
      $$CatchUpCursorsTableTableManager(_db, _db.catchUpCursors);
}
