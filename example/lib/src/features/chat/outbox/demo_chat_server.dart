import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/features/chat/data/history_changes.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_reactions.dart';
import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';

/// The operation of the `outbox` diagnostics event the demo's fake server
/// emits.
enum DemoServerOp implements DiagnosticOp {
  /// The server played a scripted event (debug): `event` is the script's
  /// name (`peer`, `conflict`, `reject`, `holdAnswer`, ...), with the chat and
  /// the client message id of the send it acted on (none for a peer posted
  /// on its own).
  fakeServer,
}

/// What the demo's fake server does to a chat's next send, armed by
/// [DemoChatServer.script] and played once.
enum DemoServerScript {
  /// A peer posts a message while the next send uploads: the outgoing row
  /// moves up by one under it.
  peer,

  /// A peer's message takes the next id unseen, so the next send's proposal
  /// conflicts; it arrives after the answer.
  conflict,

  /// The next send is rejected, retryable.
  reject,

  /// The next send is refused as a server denial.
  deny,

  /// The next send's items are asked for again, once.
  reupload,

  /// The next send is stored past a peer's message, at an id other than its
  /// proposal, as a replay of an earlier attempt would be answered.
  replay,

  /// The next edit is refused: the message goes back to its text before
  /// the edit, and the chat says the edit failed.
  rejectEdit,

  /// The next delete is refused: the server keeps the message, and the
  /// chat drops the delete silently (the row stays gone until the chat
  /// reads the message again).
  rejectDelete,

  /// The next choice of reactions is refused: the message goes back to the
  /// server's reactions, and the chat says why.
  rejectReaction,

  /// The next send waits [DemoChatServer.answerHold] before the server
  /// handles it and answers: a publish after a long upload stays out that
  /// long, so the app can be sent to the background (or the network cut)
  /// while it does.
  holdAnswer,
}

/// One message as the fake server stores it.
@immutable
final class DemoServerMessage {
  /// A message stored at [id].
  const DemoServerMessage({
    required this.id,
    required this.sender,
    required this.body,
    required this.sentAt,
    this.extras = const {},
    this.clientMessageId,
    this.media = const {},
    this.editedAt,
  });

  /// Its id in the chat: the server's sequential counter.
  final int id;

  /// Who sent it.
  final String sender;

  /// The markdown body.
  final String body;

  /// The message's other fields (link preview, `invertMedia`).
  final Map<String, Object?> extras;

  /// The author's client message id, for a message a client sent; null for
  /// one the server made (a peer's, in the demo).
  final String? clientMessageId;

  /// When the server stored it.
  final DateTime sentAt;

  /// The media the client attached, by item id, each in the client's own
  /// form: the server keeps it with the message and hands it back, and
  /// never reads it. Empty for a message without media.
  final Map<String, Map<String, Object?>> media;

  /// When it was last edited; null for a message never edited.
  final DateTime? editedAt;

  /// This message edited at [at]: its body [body] when given, its media
  /// without [removedItems].
  DemoServerMessage edited({
    required DateTime at,
    String? body,
    Set<String> removedItems = const {},
  }) => DemoServerMessage(
    id: id,
    sender: sender,
    body: body ?? this.body,
    sentAt: sentAt,
    extras: extras,
    clientMessageId: clientMessageId,
    media: {
      for (final MapEntry(:key, :value) in media.entries)
        if (!removedItems.contains(key)) key: value,
    },
    editedAt: at,
  );

  @override
  bool operator ==(Object other) =>
      other is DemoServerMessage &&
      other.id == id &&
      other.sender == sender &&
      other.body == body &&
      other.clientMessageId == clientMessageId &&
      other.sentAt == sentAt &&
      other.editedAt == editedAt &&
      _$extrasEquality.equals(other.extras, extras) &&
      _$extrasEquality.equals(other.media, media);

  @override
  int get hashCode => Object.hash(
    id,
    sender,
    body,
    clientMessageId,
    sentAt,
    editedAt,
    _$extrasEquality.hash(extras),
    _$extrasEquality.hash(media),
  );

  // The extras and the media are JSON values: nested maps and lists compare by value,
  // whatever order their keys were written in.
  static const DeepCollectionEquality _$extrasEquality =
      DeepCollectionEquality();

  // The body is user content: it stays out of logs.
  @override
  String toString() => 'DemoServerMessage($id, $clientMessageId)';
}

/// [DemoServerMessage] to the row the fake server stores, and back.
///
/// ## Format
///
/// One JSON-compatible map, the server's stored form:
///
/// | Key | Value |
/// |---|---|
/// | `id` | [DemoServerMessage.id], an int |
/// | `sender` | [DemoServerMessage.sender], a string |
/// | `body` | [DemoServerMessage.body], a string |
/// | `sentAt` | [DemoServerMessage.sentAt], microseconds since the epoch, UTC |
/// | `extras` | [DemoServerMessage.extras], a map; left out when empty |
/// | `clientMessageId` | [DemoServerMessage.clientMessageId]; left out when null |
/// | `media` | [DemoServerMessage.media], an object of objects by item id; left out when empty |
/// | `editedAt` | [DemoServerMessage.editedAt], microseconds since the epoch, UTC; left out when null |
///
/// A row missing a field, or holding a value of the wrong type, throws a
/// [FormatException] naming the field.
final class DemoServerMessageCodec
    extends Codec<DemoServerMessage, Map<String, Object?>> {
  /// The codec.
  const DemoServerMessageCodec();

  @override
  Converter<DemoServerMessage, Map<String, Object?>> get encoder =>
      const _RowEncoder();

  @override
  Converter<Map<String, Object?>, DemoServerMessage> get decoder =>
      const _RowDecoder();
}

abstract final class _Key {
  static const String id = 'id';
  static const String sender = 'sender';
  static const String body = 'body';
  static const String sentAt = 'sentAt';
  static const String extras = 'extras';
  static const String clientMessageId = 'clientMessageId';
  static const String media = 'media';
  static const String editedAt = 'editedAt';
}

final class _RowEncoder
    extends Converter<DemoServerMessage, Map<String, Object?>> {
  const _RowEncoder();

  @override
  Map<String, Object?> convert(DemoServerMessage input) => {
    _Key.id: input.id,
    _Key.sender: input.sender,
    _Key.body: input.body,
    _Key.sentAt: input.sentAt.toUtc().microsecondsSinceEpoch,
    if (input.extras.isNotEmpty) _Key.extras: input.extras,
    _Key.clientMessageId: ?input.clientMessageId,
    if (input.media.isNotEmpty) _Key.media: input.media,
    _Key.editedAt: ?input.editedAt?.toUtc().microsecondsSinceEpoch,
  };
}

final class _RowDecoder
    extends Converter<Map<String, Object?>, DemoServerMessage> {
  const _RowDecoder();

  @override
  DemoServerMessage convert(Map<String, Object?> input) => DemoServerMessage(
    id: _read<int>(input, _Key.id),
    sender: _read<String>(input, _Key.sender),
    body: _read<String>(input, _Key.body),
    sentAt: DateTime.fromMicrosecondsSinceEpoch(
      _read<int>(input, _Key.sentAt),
      isUtc: true,
    ),
    extras: switch (input[_Key.extras]) {
      null => const {},
      final Map<String, Object?> extras => extras,
      _ => throw const FormatException(
        'Stored message field "${_Key.extras}" is not a map',
      ),
    },
    clientMessageId: switch (input[_Key.clientMessageId]) {
      null => null,
      final String id => id,
      _ => throw const FormatException(
        'Stored message field "${_Key.clientMessageId}" is not a string',
      ),
    },
    media: switch (input[_Key.media]) {
      null => const {},
      final Map<String, Object?> media => {
        for (final MapEntry(:key, :value) in media.entries)
          key: switch (value) {
            final Map<String, Object?> item => item,
            _ => throw FormatException(
              'Stored message field "${_Key.media}" item $key is not a map',
            ),
          },
      },
      _ => throw const FormatException(
        'Stored message field "${_Key.media}" is not a map',
      ),
    },
    editedAt: switch (input[_Key.editedAt]) {
      null => null,
      final int micros => DateTime.fromMicrosecondsSinceEpoch(
        micros,
        isUtc: true,
      ),
      _ => throw const FormatException(
        'Stored message field "${_Key.editedAt}" is not an int',
      ),
    },
  );

  static T _read<T>(Map<String, Object?> map, String key) => switch (map[key]) {
    final T value => value,
    null => throw FormatException('Stored message field "$key" is missing'),
    _ => throw FormatException('Stored message field "$key" is not a $T'),
  };
}

/// One chat of the fake server as a store keeps it: its counter, how far a
/// peer has read it, its messages, the changes it keeps to the history the
/// client shipped with, and the reactions.
@immutable
final class DemoServerLog {
  /// A chat whose next message takes [nextId].
  const DemoServerLog({
    required this.nextId,
    this.readUpTo,
    this.messages = const [],
    this.changes = const {},
    this.reactions = const {},
  });

  /// The id the chat's next message takes.
  final int nextId;

  /// The id up to which a peer has read the chat; null before any read.
  final int? readUpTo;

  /// The stored messages, oldest first.
  final List<DemoServerMessage> messages;

  /// The deletes and edits of messages the server does not store (the
  /// client's shipped history), by message id.
  final Map<int, HistoryChange> changes;

  /// The reactions, the shipped messages' too ([DemoReactions.toJson]).
  final Map<String, Object?> reactions;

  @override
  bool operator ==(Object other) =>
      other is DemoServerLog &&
      other.nextId == nextId &&
      other.readUpTo == readUpTo &&
      listEquals(other.messages, messages) &&
      mapEquals(other.changes, changes) &&
      jsonEncode(other.reactions) == jsonEncode(reactions);

  @override
  int get hashCode => Object.hash(
    nextId,
    readUpTo,
    Object.hashAll(messages),
    Object.hashAllUnordered(
      changes.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    jsonEncode(reactions),
  );
}

/// The fake server's chats, by chat id, to the text a store keeps, and
/// back.
///
/// ## Format
///
/// One JSON object, a key per chat id, each chat an object:
///
/// | Key | Value |
/// |---|---|
/// | `nextId` | [DemoServerLog.nextId], an int |
/// | `readUpTo` | [DemoServerLog.readUpTo], an int; left out when null |
/// | `messages` | [DemoServerLog.messages], a list of [DemoServerMessageCodec] objects |
/// | `changes` | [DemoServerLog.changes], an object of [HistoryChangeCodec] objects by message id; left out when empty |
/// | `reactions` | [DemoServerLog.reactions], [DemoReactions]' form; left out when empty |
///
/// Text that is not that shape throws a [FormatException] naming the
/// field.
final class DemoServerStateCodec
    extends Codec<Map<String, DemoServerLog>, String> {
  /// The codec.
  const DemoServerStateCodec();

  /// The version a written value carries.
  static const int version = 1;

  @override
  Converter<Map<String, DemoServerLog>, String> get encoder =>
      const _StateEncoder();

  @override
  Converter<String, Map<String, DemoServerLog>> get decoder =>
      const _StateDecoder();
}

abstract final class _LogKey {
  static const String nextId = 'nextId';
  static const String readUpTo = 'readUpTo';
  static const String messages = 'messages';
  static const String changes = 'changes';
  static const String reactions = 'reactions';
}

final class _StateEncoder
    extends Converter<Map<String, DemoServerLog>, String> {
  const _StateEncoder();

  @override
  String convert(Map<String, DemoServerLog> input) => jsonEncode({
    for (final MapEntry(:key, :value) in input.entries)
      key: {
        _LogKey.nextId: value.nextId,
        _LogKey.readUpTo: ?value.readUpTo,
        _LogKey.messages: [
          for (final message in value.messages)
            const DemoServerMessageCodec().encode(message),
        ],
        if (value.changes.isNotEmpty)
          _LogKey.changes: {
            for (final MapEntry(:key, :value) in value.changes.entries)
              '$key': const HistoryChangeCodec().encode(value),
          },
        if (value.reactions.isNotEmpty) _LogKey.reactions: value.reactions,
      },
  });
}

final class _StateDecoder
    extends Converter<String, Map<String, DemoServerLog>> {
  const _StateDecoder();

  @override
  Map<String, DemoServerLog> convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException catch (error) {
      throw FormatException('Server state is not JSON (${error.message})');
    }
    final chats = switch (json) {
      final Map<String, Object?> chats => chats,
      _ => throw const FormatException('Server state is not an object'),
    };
    return {
      for (final MapEntry(:key, :value) in chats.entries) key: _log(key, value),
    };
  }

  static DemoServerLog _log(String chatId, Object? value) => switch (value) {
    {
      _LogKey.nextId: final int nextId,
      _LogKey.messages: final List<Object?> messages,
    } =>
      DemoServerLog(
        nextId: nextId,
        readUpTo: switch (value[_LogKey.readUpTo]) {
          null => null,
          final int id => id,
          _ => throw FormatException(
            'Server chat $chatId "${_LogKey.readUpTo}" is not an int',
          ),
        },
        messages: [
          for (final message in messages)
            switch (message) {
              final Map<String, Object?> row =>
                const DemoServerMessageCodec().decode(row),
              _ => throw FormatException(
                'Server chat $chatId "${_LogKey.messages}" holds a '
                'non-object',
              ),
            },
        ],
        changes: _changes(chatId, value[_LogKey.changes]),
        // Checked here, so a value that does not decode is the log's.
        reactions: DemoReactions.fromJson(value[_LogKey.reactions]).toJson(),
      ),
    _ => throw FormatException(
      'Server chat $chatId needs an int "${_LogKey.nextId}" and a list '
      '"${_LogKey.messages}"',
    ),
  };

  static Map<int, HistoryChange> _changes(String chatId, Object? value) =>
      switch (value) {
        null => const {},
        final Map<String, Object?> changes => {
          for (final MapEntry(:key, :value) in changes.entries)
            _changeId(chatId, key): switch (value) {
              final Map<String, Object?> change =>
                const HistoryChangeCodec().decode(change),
              _ => throw FormatException(
                'Server chat $chatId "${_LogKey.changes}" $key is not an '
                'object',
              ),
            },
        },
        _ => throw FormatException(
          'Server chat $chatId "${_LogKey.changes}" is not an object',
        ),
      };

  static int _changeId(String chatId, String key) =>
      switch (int.tryParse(key)) {
        final id? => id,
        null => throw FormatException(
          'Server chat $chatId "${_LogKey.changes}" key $key is not an id',
        ),
      };
}

/// One change the fake server made to a chat, as its account's update log
/// hears it ([DemoChatServer.changes]).
@immutable
sealed class DemoServerChange {
  /// [message] was stored in [chatId]: a send's or a peer's.
  const factory DemoServerChange.stored(
    String chatId,
    DemoServerMessage message,
  ) = DemoServerChange$Stored;

  /// The stored [message] of [chatId] was edited; it is as it is now.
  const factory DemoServerChange.edited(
    String chatId,
    DemoServerMessage message,
  ) = DemoServerChange$Edited;

  /// The messages [ids] of [chatId] were deleted.
  const factory DemoServerChange.deleted(String chatId, List<int> ids) =
      DemoServerChange$Deleted;

  /// A peer read [chatId] up to [upTo].
  const factory DemoServerChange.peerRead(String chatId, int upTo) =
      DemoServerChange$PeerRead;

  /// The user read [chatId] up to [upTo].
  const factory DemoServerChange.userRead(String chatId, int upTo) =
      DemoServerChange$UserRead;

  /// The reactions of the message [id] of [chatId] are now [reactions], as
  /// the user is told them; null for none.
  const factory DemoServerChange.reacted(
    String chatId,
    int id,
    MessageReactions? reactions,
  ) = DemoServerChange$Reacted;

  const DemoServerChange._(this.chatId);

  /// The chat.
  final String chatId;
}

/// [DemoServerChange.stored].
final class DemoServerChange$Stored extends DemoServerChange {
  /// See [DemoServerChange.stored].
  const DemoServerChange$Stored(super.chatId, this.message) : super._();

  /// The message stored.
  final DemoServerMessage message;
}

/// [DemoServerChange.edited].
final class DemoServerChange$Edited extends DemoServerChange {
  /// See [DemoServerChange.edited].
  const DemoServerChange$Edited(super.chatId, this.message) : super._();

  /// The message as it is now.
  final DemoServerMessage message;
}

/// [DemoServerChange.deleted].
final class DemoServerChange$Deleted extends DemoServerChange {
  /// See [DemoServerChange.deleted].
  const DemoServerChange$Deleted(super.chatId, this.ids) : super._();

  /// The messages deleted.
  final List<int> ids;
}

/// [DemoServerChange.peerRead].
final class DemoServerChange$PeerRead extends DemoServerChange {
  /// See [DemoServerChange.peerRead].
  const DemoServerChange$PeerRead(super.chatId, this.upTo) : super._();

  /// The newest message read.
  final int upTo;
}

/// [DemoServerChange.userRead].
final class DemoServerChange$UserRead extends DemoServerChange {
  /// See [DemoServerChange.userRead].
  const DemoServerChange$UserRead(super.chatId, this.upTo) : super._();

  /// The newest message read.
  final int upTo;
}

/// See [DemoServerChange.reacted].
final class DemoServerChange$Reacted extends DemoServerChange {
  /// See [DemoServerChange.reacted].
  const DemoServerChange$Reacted(super.chatId, this.id, this.reactions)
    : super._();

  /// The message, by its server id.
  final int id;

  /// Its reactions now; null for none.
  final MessageReactions? reactions;
}

/// One send as a client hands it to the fake server.
@immutable
final class DemoServerSend {
  /// A send of [body] from [sender] to [chatId].
  const DemoServerSend({
    required this.chatId,
    required this.clientMessageId,
    required this.sender,
    required this.body,
    this.proposedId,
    this.extras = const {},
    this.itemIds = const [],
    this.media = const {},
  });

  /// The chat.
  final String chatId;

  /// The client's id of the message: the server's idempotency key.
  final String clientMessageId;

  /// The id the client proposes; null to take whatever is next.
  final int? proposedId;

  /// Who sends it.
  final String sender;

  /// The markdown body.
  final String body;

  /// The message's other fields.
  final Map<String, Object?> extras;

  /// The ids of the items the send carries, as uploaded.
  final List<String> itemIds;

  /// What the client says each item is, by item id, in its own form: kept
  /// with the stored message ([DemoServerMessage.media]).
  final Map<String, Map<String, Object?>> media;
}

/// What the fake server answers a send.
@immutable
sealed class DemoServerAnswer {
  const DemoServerAnswer();
}

/// The send is stored as [message]; [missing] are the messages before it
/// that the client's proposal shows it lacks.
final class DemoServerAccepted extends DemoServerAnswer {
  /// See [DemoServerAccepted].
  const DemoServerAccepted(this.message, {this.missing = const []});

  /// The message as stored.
  final DemoServerMessage message;

  /// The messages between the client's proposal and [message].
  final List<DemoServerMessage> missing;
}

/// The proposal is not the next id: [nextId] is, after [missing].
final class DemoServerConflict extends DemoServerAnswer {
  /// See [DemoServerConflict].
  const DemoServerConflict({required this.nextId, this.missing = const []});

  /// The server's next id.
  final int nextId;

  /// The messages from the proposal up to [nextId].
  final List<DemoServerMessage> missing;
}

/// The send is rejected with [code]; a try again may pass.
final class DemoServerRejected extends DemoServerAnswer {
  /// See [DemoServerRejected].
  const DemoServerRejected(this.code);

  /// The server's code.
  final String code;
}

/// The server refuses the send as not allowed in the chat.
final class DemoServerDenied extends DemoServerAnswer {
  /// See [DemoServerDenied].
  const DemoServerDenied();
}

/// The server asks for [itemIds] again: their references expired.
final class DemoServerReupload extends DemoServerAnswer {
  /// See [DemoServerReupload].
  const DemoServerReupload(this.itemIds);

  /// The items to upload again.
  final Set<String> itemIds;
}

/// The demo's chat server, in the process: one sequential id counter per
/// chat that accepts a send only at its proposed id when that id is the
/// next one (accept-if-next), and peers whose messages it posts.
///
/// Every message it stores goes to the chat's [deliveries], the author's
/// own as its echo (with its client message id), after [deliveryDelay].
/// The same client message id sent again answers the stored message: the
/// server is idempotent by it.
///
/// [script] arms one event for the chat's next send ([DemoServerScript]);
/// each played event reports `outbox` / `fakeServer`. A peer reads what the
/// user sent [readDelay] after it is stored ([readUpTo], the second check);
/// null leaves it unread until [markRead].
///
/// Example only: it keeps its rows in memory, in their stored form
/// ([DemoServerMessageCodec]). Made by [load] over a [KeyValueStore], it
/// keeps every chat there too (as [DemoServerStateCodec] writes it), so its
/// history outlives the app's run as a real server's does: what the user
/// sent is still there after a restart, under the same ids.
final class DemoChatServer {
  /// A server with no chats, kept in memory only.
  DemoChatServer({
    this.deliveryDelay = Duration.zero,
    this.peerDelay = const Duration(milliseconds: 400),
    this.readDelay,
    this.answerHold = defaultAnswerHold,
    DateTime Function() now = DateTime.now,
  }) : _now = now,
       _storage = null,
       clockOffset = ValueNotifier(Duration.zero);

  DemoChatServer._stored(
    KeyValueStore store,
    Map<String, DemoServerLog> logs, {
    required this.deliveryDelay,
    required this.peerDelay,
    required this.readDelay,
    required this.answerHold,
    required Duration offset,
    required DateTime Function() now,
  }) : _now = now,
       _storage = store,
       clockOffset = ValueNotifier(offset) {
    for (final MapEntry(:key, :value) in logs.entries) {
      _$chats[key] = _ChatLog.of(key, value);
    }
    clockOffset.addListener(_persistOffset);
  }

  /// A server whose chats are the ones [store] keeps, written back there
  /// on each change. A value of another version, or one that does not
  /// decode, starts it with no chats (reported as `outbox` /
  /// `fakeServer`, event `stateUnreadable`).
  static Future<DemoChatServer> load(
    KeyValueStore store, {
    Duration deliveryDelay = Duration.zero,
    Duration peerDelay = const Duration(milliseconds: 400),
    Duration? readDelay,
    Duration answerHold = defaultAnswerHold,
    DateTime Function() now = DateTime.now,
  }) async {
    var offset = Duration.zero;
    if (await store.read(namespace, _offsetKey) case StoredValue(
      version: _offsetVersion,
      :final value,
    )) {
      offset = Duration(microseconds: int.tryParse(value) ?? 0);
    }
    var logs = const <String, DemoServerLog>{};
    final stored = await store.read(namespace, _stateKey);
    if (stored != null) {
      try {
        if (stored.version != DemoServerStateCodec.version) {
          throw FormatException('Unknown version ${stored.version}');
        }
        logs = const DemoServerStateCodec().decode(stored.value);
      } on FormatException {
        ChatDiagnostics.current.emit(
          ChatEventLevel.warning,
          ChatEventCategory.outbox,
          DemoServerOp.fakeServer,
          fields: () => {'event': 'stateUnreadable'},
        );
      }
    }
    return DemoChatServer._stored(
      store,
      logs,
      deliveryDelay: deliveryDelay,
      peerDelay: peerDelay,
      readDelay: readDelay,
      answerHold: answerHold,
      offset: offset,
      now: now,
    );
  }

  /// The store namespace a [load]ed server keeps its chats under.
  static const String namespace = 'demo_server';
  static const String _stateKey = 'chats';
  static const String _offsetKey = 'clockOffset';
  static const int _offsetVersion = 1;

  /// How far the server's clock is from the device's (debug): every date
  /// the server stores or answers with is the device's time moved by it, so
  /// a device check can see the outgoing rows take the server's time. Zero
  /// unless set; a [load]ed server keeps it across runs, so a clock the app
  /// has not synced yet (a fresh start) can meet a server behind it.
  final ValueNotifier<Duration> clockOffset;

  /// How long a send waits under [DemoServerScript.holdAnswer].
  final Duration answerHold;

  /// The [answerHold] unless given: long enough to send the app to the
  /// background, or cut the network, while the answer is out.
  static const Duration defaultAnswerHold = Duration(seconds: 20);

  /// The server's time now: the device's, moved by [clockOffset], in UTC.
  DateTime _serverNow() => _now().toUtc().add(clockOffset.value);

  void _persistOffset() {
    final store = _storage;
    if (store == null || _$disposed) return;
    final value = StoredValue(
      '${clockOffset.value.inMicroseconds}',
      version: _offsetVersion,
    );
    _$written = _$written
        .then((_) => store.write(namespace, _offsetKey, value))
        .onError<Object>(
          (error, stack) =>
              l.w('The demo server clock was not kept: $error', stack),
        );
  }

  final KeyValueStore? _storage;

  // Each write waits for the one before it, so the store ends with the
  // latest state whatever order the platform would finish them in.
  Future<void> _$written = Future.value();

  /// How long a stored message takes to reach the chat's clients.
  final Duration deliveryDelay;

  /// How long after a send starts uploading an armed peer posts.
  final Duration peerDelay;

  /// How long after the user's message is stored a peer reads it.
  final Duration? readDelay;

  /// The [readDelay] the app runs with: a peer reads a moment after the
  /// message is stored, so the second check follows the first as in a live
  /// chat. The marks of a chat with oneself or of a channel do not read it.
  static const Duration peerReadDelay = Duration(seconds: 2);

  /// The name a peer's messages carry.
  static const String peerName = 'Peer';

  /// Hears that a peer will post into a chat [peerDelay] from now (the
  /// armed peer of [DemoServerScript.peer]): the demo's presence has the
  /// peer type meanwhile.
  void Function(String chatId)? onPeerWillPost;

  static const String _rejectedCode = 'demo.rejected';

  static const DemoServerMessageCodec _$codec = DemoServerMessageCodec();

  final DateTime Function() _now;
  final Map<String, _ChatLog> _$chats = {};
  bool _$disposed = false;

  /// Opens [chatId] with its counter at [nextId], the id after the history
  /// the client already holds; a chat already open keeps its counter.
  void open(String chatId, {required int nextId}) {
    if (_$chats.containsKey(chatId)) return;
    _$chats[chatId] = _ChatLog(chatId, nextId);
    _persist();
  }

  /// Whether [chatId] is open on the server.
  bool isOpen(String chatId) => _$chats.containsKey(chatId);

  /// The ids of the chats open on the server.
  Iterable<String> get chatIds => _$chats.keys;

  /// The message [chatId] stores at [id], or null when it stores none
  /// there (or the chat is not open).
  DemoServerMessage? messageAt(String chatId, int id) =>
      switch (_$chats[chatId]) {
        final chat? when chat.rows.containsKey(id) => chat.message(id),
        _ => null,
      };

  /// Every change the server makes to a chat from now on, as it makes it
  /// (synchronously, so a listener sees them in the server's order): what
  /// the account's update log is written from.
  Stream<DemoServerChange> get changes => _$changes.stream;

  final StreamController<DemoServerChange> _$changes =
      StreamController.broadcast(sync: true);

  void _changed(DemoServerChange change) {
    if (!_$changes.isClosed) _$changes.add(change);
  }

  /// Every message [chatId] stores, oldest first: the chat's history as a
  /// client fetches it. Empty for a chat not open.
  List<DemoServerMessage> history(String chatId) => switch (_$chats[chatId]) {
    final chat? => chat.messages,
    null => const [],
  };

  // The whole state, after a change; nothing without a store.
  void _persist() {
    final store = _storage;
    if (store == null || _$disposed) return;
    final value = StoredValue(
      const DemoServerStateCodec().encode({
        for (final MapEntry(:key, :value) in _$chats.entries)
          key: value.toLog(),
      }),
      version: DemoServerStateCodec.version,
    );
    // A failed write loses this change for the next run only; the next one
    // writes the whole state again.
    _$written = _$written
        .then((_) => store.write(namespace, _stateKey, value))
        .onError<Object>(
          (error, stack) => l.w('The demo server was not kept: $error', stack),
        );
  }

  _ChatLog _chat(String chatId) =>
      _$chats[chatId] ??
      (throw StateError('Chat $chatId is not open on the fake server.'));

  /// The id the chat's next message takes.
  int nextIdOf(String chatId) => _chat(chatId).nextId;

  /// Every message stored in [chatId] from now on, as its clients receive
  /// them.
  Stream<DemoServerMessage> deliveries(String chatId) =>
      _chat(chatId).deliveries.stream;

  /// The id up to which a peer has read the chat, or null before any read.
  ValueListenable<int?> readUpTo(String chatId) => _chat(chatId).readUpTo;

  /// Marks the chat read up to [id].
  void markRead(String chatId, int id) {
    final read = _chat(chatId).readUpTo;
    if ((read.value ?? -1) >= id) return;
    read.value = id;
    _persist();
    _changed(DemoServerChange.peerRead(chatId, id));
  }

  /// The user read [chatId] up to [id] (a read mark the user's device
  /// sent): kept by the account's update log, which counts what is still
  /// unread.
  void markReadByUser(String chatId, int id) {
    _chat(chatId);
    _changed(DemoServerChange.userRead(chatId, id));
  }

  /// The deletes and edits [chatId] keeps of the messages it does not store
  /// (the client's shipped history), live: each change recorded later
  /// shows in it.
  HistoryChanges historyChanges(String chatId) => _chat(chatId).changes;

  /// Deletes the messages [ids] of [chatId]: a stored one leaves the chat
  /// (and its client message id is forgotten), one the server does not
  /// store is kept as deleted ([historyChanges]).
  void deleteMessages(String chatId, Iterable<int> ids) {
    final chat = _chat(chatId);
    final deleted = ids.toList();
    for (final id in deleted) {
      chat.reactions.forget(id);
      if (chat.remove(id)) continue;
      chat.changes.record(id, const HistoryChange.deleted());
    }
    _persist();
    if (deleted.isNotEmpty) _changed(DemoServerChange.deleted(chatId, deleted));
  }

  /// Edits the message [id] of [chatId]: its text becomes [body] when
  /// given, and the media items [removedItems] (by their `MediaItemId`
  /// string form) leave it. A stored message changes in place; one the
  /// server does not store keeps the edit in [historyChanges].
  void editMessage(
    String chatId,
    int id, {
    String? body,
    Set<String> removedItems = const {},
  }) {
    final chat = _chat(chatId);
    final at = _serverNow();
    if (chat.rows.containsKey(id)) {
      final edited = chat
          .message(id)
          .edited(at: at, body: body, removedItems: removedItems);
      chat.add(edited);
      _changed(DemoServerChange.edited(chatId, edited));
    } else {
      // The client's shipped history: the server keeps the edit beside it
      // and has no row of it to put in the update log; the chat applies
      // it from the kept changes.
      chat.changes.record(
        id,
        HistoryChange.revised(
          editedAt: at,
          body: body,
          removedItems: removedItems,
        ),
      );
    }
    _persist();
  }

  /// Answers a client's edit of message [id] of [chatId] to [body]: true
  /// once applied ([editMessage]); false when it is refused, which a
  /// [DemoServerScript.rejectEdit] armed for the chat makes the next edit.
  /// Applying the same body again changes nothing a client sees, so a
  /// resent edit is applied once in effect.
  ///
  /// Reports `fakeServer` (`rejectEdit`) for a refusal.
  bool applyEdit(String chatId, int id, {required String body}) {
    final chat = _chat(chatId);
    if (chat.armed == DemoServerScript.rejectEdit) {
      chat.armed = null;
      _report(chatId, DemoServerScript.rejectEdit, null);
      return false;
    }
    editMessage(chatId, id, body: body);
    return true;
  }

  /// Answers a client's delete of message [id] of [chatId]: true once
  /// applied ([deleteMessages]; a message gone already is applied too, so
  /// a resent delete is applied once in effect); false when it is refused,
  /// which a [DemoServerScript.rejectDelete] armed for the chat makes the
  /// next delete.
  ///
  /// Reports `fakeServer` (`rejectDelete`) for a refusal.
  bool applyDelete(String chatId, int id) {
    final chat = _chat(chatId);
    if (chat.armed == DemoServerScript.rejectDelete) {
      chat.armed = null;
      _report(chatId, DemoServerScript.rejectDelete, null);
      return false;
    }
    deleteMessages(chatId, [id]);
    return true;
  }

  /// The reactions of the message [id] of [chatId], stored or shipped with
  /// the client, as the user is told them; null for none.
  MessageReactions? reactionsOf(String chatId, int id) => _$chats[chatId]
      ?.reactions
      .pictureOf(id, named: !anonymousReactions.contains(chatId));

  /// Who reacted to the message [id] of [chatId], the newest first; nobody
  /// in a chat that does not tell.
  List<Reactor> reactorsOf(String chatId, int id) =>
      anonymousReactions.contains(chatId)
      ? const []
      : _$chats[chatId]?.reactions.reactorsOf(id) ?? const [];

  /// The messages of [chatId] with a reaction.
  Iterable<int> reactedIn(String chatId) =>
      _$chats[chatId]?.reactions.messages ?? const [];

  /// How many messages of [chatId] have a reaction the user has not seen.
  int unreadReactionsIn(String chatId) =>
      _$chats[chatId]?.reactions.unreadMessages ?? 0;

  /// The chats that do not tell who reacted (channels).
  final Set<String> anonymousReactions = {};

  /// The code an armed [DemoServerScript.rejectReaction] refuses with, as the
  /// demo backend names it.
  String reactionRefusal = 'reaction_not_allowed';

  /// Answers the user's choice of [reactions] on the message [id] of
  /// [chatId], the whole set: null once applied (the same set again changes
  /// nothing, so a resent choice is applied once in effect), else the code
  /// it is refused with (the backend's own slug), which a
  /// [DemoServerScript.rejectReaction] armed for the chat makes the next
  /// choice.
  ///
  /// Reports `fakeServer` (`rejectReaction`) for a refusal.
  String? applyReactions(String chatId, int id, List<Reaction> reactions) {
    final chat = _chat(chatId);
    if (chat.armed == DemoServerScript.rejectReaction) {
      chat.armed = null;
      _report(chatId, DemoServerScript.rejectReaction, null);
      return reactionRefusal;
    }
    if (chat.reactions.choose(
      id,
      me,
      reactions,
      at: _serverNow(),
      mine: true,
    )) {
      _reacted(chatId, id);
    }
    return null;
  }

  /// [user]'s reactions on the message [id] of [chatId] are now [reactions];
  /// a new one is [unread] when the message is the user's own.
  void react(
    String chatId,
    int id, {
    required UserId user,
    required List<Reaction> reactions,
    bool unread = false,
  }) {
    final changed = _chat(
      chatId,
    ).reactions.choose(id, user, reactions, at: _serverNow(), unread: unread);
    if (changed) _reacted(chatId, id);
  }

  /// The oldest message of [chatId] with a reaction the user has not seen;
  /// null for none.
  int? oldestUnreadReactionIn(String chatId) =>
      _$chats[chatId]?.reactions.oldestUnread;

  /// The user saw the reactions of [messages] in [chatId], or every one;
  /// whether one was unread.
  bool seeReactions(String chatId, [Set<int>? messages]) {
    final seen = _$chats[chatId]?.reactions.see(messages) ?? const [];
    for (final id in seen) {
      _reacted(chatId, id);
    }
    return seen.isNotEmpty;
  }

  void _reacted(String chatId, int id) {
    _persist();
    _changed(DemoServerChange.reacted(chatId, id, reactionsOf(chatId, id)));
  }

  /// The user the server answers: no peer shares its id.
  static const UserId me = UserId(1);

  /// The id [chatId] stores the message sent under [clientMessageId] at,
  /// or null when it stores none (not sent yet, or deleted).
  int? idOfClientMessage(String chatId, String clientMessageId) =>
      _chat(chatId).byClientId[clientMessageId];

  /// Arms [script] for the chat's next send; a later arm replaces it.
  void script(String chatId, DemoServerScript script) =>
      _chat(chatId).armed = script;

  /// The script armed for [chatId], if any.
  DemoServerScript? armedOf(String chatId) => _chat(chatId).armed;

  /// A peer posts a message to [chatId] now; it is delivered as any other.
  ///
  /// Reports `fakeServer` (`peer`) with the chat alone.
  DemoServerMessage postPeer(String chatId, {String body = 'A peer replies'}) {
    _report(chatId, DemoServerScript.peer, null);
    return _postPeer(chatId, body);
  }

  DemoServerMessage _postPeer(String chatId, String body) {
    final message = _store(_chat(chatId), sender: peerName, body: body);
    _deliver(chatId, message);
    return message;
  }

  /// A client tells the server a send of [clientMessageId] started
  /// uploading, as a client shows its peers that it is sending media; an
  /// armed peer posts [peerDelay] later.
  void sendStarted(String chatId, String clientMessageId) {
    final chat = _chat(chatId);
    if (chat.armed != DemoServerScript.peer) return;
    chat.armed = null;
    _report(chatId, DemoServerScript.peer, clientMessageId);
    onPeerWillPost?.call(chatId);
    Timer(peerDelay, () {
      if (_$disposed) return;
      _postPeer(chatId, 'A peer replies');
    });
  }

  /// Answers [send].
  Future<DemoServerAnswer> send(DemoServerSend send) async {
    final chat = _chat(send.chatId);
    final cmid = send.clientMessageId;
    // Idempotent by the client message id: an earlier attempt's message is
    // the answer again.
    if (chat.byClientId[cmid] case final id?) {
      return DemoServerAccepted(
        chat.message(id),
        missing: chat.between(send.proposedId, id),
      );
    }
    final delivered = <DemoServerMessage>[];
    switch (chat.armed) {
      case DemoServerScript.reject:
        chat.armed = null;
        _report(send.chatId, DemoServerScript.reject, cmid);
        return const DemoServerRejected(_rejectedCode);
      case DemoServerScript.deny:
        chat.armed = null;
        _report(send.chatId, DemoServerScript.deny, cmid);
        return const DemoServerDenied();
      case DemoServerScript.reupload when send.itemIds.isNotEmpty:
        chat.armed = null;
        _report(send.chatId, DemoServerScript.reupload, cmid);
        return DemoServerReupload(send.itemIds.toSet());
      case DemoServerScript.conflict:
        chat.armed = null;
        _report(send.chatId, DemoServerScript.conflict, cmid);
        // Delivered after the answer: the client learns of it from the
        // conflict first.
        delivered.add(_store(chat, sender: peerName, body: 'A peer was first'));
      case DemoServerScript.replay:
        chat.armed = null;
        _report(send.chatId, DemoServerScript.replay, cmid);
        delivered.add(_store(chat, sender: peerName, body: 'A peer was first'));
        final message = _storeSend(chat, send);
        delivered.add(message);
        _later(send.chatId, delivered);
        return DemoServerAccepted(
          message,
          missing: chat.between(send.proposedId, message.id),
        );
      case DemoServerScript.holdAnswer:
        chat.armed = null;
        _report(send.chatId, DemoServerScript.holdAnswer, cmid);
        await Future<void>.delayed(answerHold);
        // Sent again while held: the earlier attempt's answer.
        if (chat.byClientId[cmid] case final id?) {
          return DemoServerAccepted(
            chat.message(id),
            missing: chat.between(send.proposedId, id),
          );
        }
      case DemoServerScript.peer ||
          DemoServerScript.reupload ||
          DemoServerScript.rejectEdit ||
          DemoServerScript.rejectDelete ||
          DemoServerScript.rejectReaction ||
          null:
        break;
    }
    if (send.proposedId case final proposed? when proposed != chat.nextId) {
      _later(send.chatId, delivered);
      return DemoServerConflict(
        nextId: chat.nextId,
        missing: chat.between(proposed, chat.nextId),
      );
    }
    final message = _storeSend(chat, send);
    delivered.add(message);
    _later(send.chatId, delivered);
    return DemoServerAccepted(message);
  }

  DemoServerMessage _storeSend(_ChatLog chat, DemoServerSend send) {
    final message = _store(
      chat,
      sender: send.sender,
      body: send.body,
      extras: send.extras,
      clientMessageId: send.clientMessageId,
      media: send.media,
    );
    if (readDelay case final delay?) {
      final chatId = send.chatId;
      Timer(delay, () {
        if (_$disposed) return;
        markRead(chatId, message.id);
      });
    }
    return message;
  }

  DemoServerMessage _store(
    _ChatLog chat, {
    required String sender,
    required String body,
    Map<String, Object?> extras = const {},
    String? clientMessageId,
    Map<String, Map<String, Object?>> media = const {},
  }) {
    final message = DemoServerMessage(
      id: chat.nextId,
      sender: sender,
      body: body,
      extras: extras,
      clientMessageId: clientMessageId,
      media: media,
      sentAt: _serverNow(),
    );
    chat.add(message);
    _persist();
    _changed(DemoServerChange.stored(chat.id, message));
    return message;
  }

  void _later(String chatId, List<DemoServerMessage> messages) {
    if (messages.isEmpty) return;
    Timer(deliveryDelay, () {
      if (_$disposed) return;
      for (final message in messages) {
        _deliver(chatId, message);
      }
    });
  }

  void _deliver(String chatId, DemoServerMessage message) {
    final chat = _chat(chatId);
    if (!chat.deliveries.isClosed) chat.deliveries.add(message);
  }

  static void _report(
    String chatId,
    DemoServerScript script,
    String? clientMessageId,
  ) => ChatDiagnostics.current.emit(
    ChatEventLevel.debug,
    ChatEventCategory.outbox,
    DemoServerOp.fakeServer,
    correlation: ChatCorrelation(
      chatId: chatId,
      clientMessageId: clientMessageId,
    ),
    fields: () => {'event': script.name},
  );

  /// Closes every chat's deliveries; pending timers do nothing.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    unawaited(_$changes.close());
    clockOffset.dispose();
    for (final chat in _$chats.values) {
      chat.close();
    }
  }
}

/// One chat on the fake server: its rows by id, in their stored form.
final class _ChatLog {
  _ChatLog(
    this.id,
    this.nextId, {
    int? readUpTo,
    HistoryChanges? changes,
    DemoReactions? reactions,
  }) : readUpTo = ValueNotifier(readUpTo),
       changes = changes ?? HistoryChanges(),
       reactions = reactions ?? DemoReactions();

  /// The chat as [log] kept it.
  factory _ChatLog.of(String id, DemoServerLog log) {
    final chat = _ChatLog(
      id,
      log.nextId,
      readUpTo: log.readUpTo,
      changes: HistoryChanges(log.changes),
      reactions: DemoReactions.fromJson(log.reactions),
    );
    log.messages.forEach(chat.add);
    return chat;
  }

  /// The chat's id.
  final String id;

  int nextId;
  final Map<int, Map<String, Object?>> rows = {};
  final Map<String, int> byClientId = {};
  final StreamController<DemoServerMessage> deliveries =
      StreamController.broadcast();
  final ValueNotifier<int?> readUpTo;

  /// The deletes and edits of messages the chat does not store.
  final HistoryChanges changes;

  /// The reactions of every message, stored or not.
  final DemoReactions reactions;
  DemoServerScript? armed;

  /// Stores [message] at its id, the counter after it.
  void add(DemoServerMessage message) {
    rows[message.id] = DemoChatServer._$codec.encode(message);
    if (message.clientMessageId case final id?) byClientId[id] = message.id;
    if (message.id >= nextId) nextId = message.id + 1;
  }

  /// Takes the stored message [id] out, its client message id with it;
  /// false when none is stored there. The counter stays.
  bool remove(int id) {
    if (rows.remove(id) == null) return false;
    byClientId.removeWhere((_, stored) => stored == id);
    return true;
  }

  /// Every stored message, oldest first.
  List<DemoServerMessage> get messages => [
    for (final id in rows.keys.toList()..sort()) message(id),
  ];

  /// The chat as a store keeps it.
  DemoServerLog toLog() => DemoServerLog(
    nextId: nextId,
    readUpTo: readUpTo.value,
    messages: messages,
    changes: changes.all,
    reactions: reactions.toJson(),
  );

  void close() {
    unawaited(deliveries.close());
    readUpTo.dispose();
  }

  DemoServerMessage message(int id) => DemoChatServer._$codec.decode(rows[id]!);

  /// The stored messages from [from] up to, not including, [to]; none
  /// without a [from].
  List<DemoServerMessage> between(int? from, int to) => [
    if (from != null)
      for (var id = from; id < to; id++)
        if (rows.containsKey(id)) message(id),
  ];
}
