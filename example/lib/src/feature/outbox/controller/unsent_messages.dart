import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart'
    show Listenable, ValueNotifier, immutable, listEquals, mapEquals;

/// The messages on their way or failed, by chat, as the outbox last reported
/// them: what the chat list shows and marks as a chat's top message, and what
/// the chat's members are told while media goes up. A message is here from
/// its send on, one of an earlier run too; sent or cancelled, it leaves.
final class UnsentMessages {
  /// None yet; [describe] tells a sticker from text in a preview.
  UnsentMessages({required DescribeContent describe}) : _describe = describe;

  final DescribeContent _describe;
  final Map<ChatId, Map<ClientMessageId, OutgoingMessage>> _$messages = {};

  /// Whether the last message of a chat to leave was sent (not cancelled).
  final Map<ChatId, bool> _$lastLeftSent = {};

  final ValueNotifier<int> _$revision = ValueNotifier(0);
  bool _$disposed = false;

  /// Notifies when any answer here may change.
  Listenable get changes => _$revision;

  /// Takes every outgoing message of the outbox as it is now, in creation
  /// order (`ChatOutbox.watchOutgoing`).
  void show(List<OutgoingMessage> outgoing) {
    if (_$disposed) return;
    final unsent = <ChatId, Map<ClientMessageId, OutgoingMessage>>{};
    final sent = <(ChatId, ClientMessageId)>{};
    for (final message in outgoing) {
      final chat = ChatId.ofOutbox(message.chatId);
      switch (message.status) {
        case OutgoingStatus$Sent():
          sent.add((chat, message.clientMessageId));
        case OutgoingStatus$Cancelled():
          break;
        case _:
          (unsent[chat] ??= {})[message.clientMessageId] = message;
      }
    }
    if (mapEquals(_$messages.map(_plain), unsent.map(_plain))) return;
    for (final MapEntry(key: chat, value: before) in _$messages.entries) {
      for (final id in before.keys) {
        if (unsent[chat]?.containsKey(id) ?? false) continue;
        _$lastLeftSent[chat] = sent.contains((chat, id));
      }
    }
    _$messages
      ..clear()
      ..addAll(unsent);
    _$revision.value++;
  }

  // One comparable entry of a chat: its messages in order.
  static MapEntry<ChatId, _Messages> _plain(
    ChatId chat,
    Map<ClientMessageId, OutgoingMessage> messages,
  ) => MapEntry(chat, _Messages([...messages.values]));

  /// The chats with a message still on its way, not failed.
  Iterable<ChatId> get sendingChats => [
    for (final MapEntry(key: chat, value: messages) in _$messages.entries)
      if (messages.values.any(
        (message) => message.status is! OutgoingStatus$Failed,
      ))
        chat,
  ];

  /// The newest unsent message of each chat, as the chat list shows it in
  /// the chat's top message's place.
  Map<ChatId, ChatTopMessage> get tops => {
    for (final MapEntry(key: chat, value: messages) in _$messages.entries)
      if (messages.values.toList() case final list when list.isNotEmpty)
        chat: ?_topOf(list.reduce((a, b) => a.position > b.position ? a : b)),
  };

  /// Whether the last message of [chatId] that stopped being unsent was
  /// sent; false when it was cancelled (or none was).
  bool lastWasSent(ChatId chatId) => _$lastLeftSent[chatId] ?? false;

  /// What the chat list marks [chatId]'s own top message with while a
  /// message of it is unsent: failed when one failed, else on its way; null
  /// when none is.
  OutgoingStatus? statusOf(ChatId chatId) {
    final statuses = [
      for (final message
          in _$messages[chatId]?.values ?? const <OutgoingMessage>[])
        message.status,
    ];
    return statuses.whereType<OutgoingStatus$Failed>().firstOrNull ??
        statuses.firstOrNull;
  }

  /// The send action of each chat whose message's media is being prepared
  /// or uploaded now, by the kind of its first item (a photo, a video, a
  /// file, an audio file): what the chat's members are told while it goes
  /// up.
  Map<CachedChatId, SendActionKind> get uploadingKinds => {
    for (final MapEntry(key: chat, value: messages) in _$messages.entries)
      if (messages.values
              .where(
                (message) => switch (message.status) {
                  OutgoingStatus$Preparing() ||
                  OutgoingStatus$Uploading() => message.items.isNotEmpty,
                  _ => false,
                },
              )
              .firstOrNull
          case final message?)
        chat: _uploadKindOf(message),
  };

  /// Stops telling of changes. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$revision.dispose();
  }

  // [message] as a chat list row's top message: its words and media through
  // the app's one preview, dated when it was sent.
  ChatTopMessage? _topOf(OutgoingMessage message) {
    final payload = _payloadOf(message);
    if (payload == null) return null;
    return ChatTopMessage(
      id: message.position,
      sender: payload.sender,
      date: payload.sentAt ?? DateTime.now(),
      preview: ChatMessagePreview.ofOutgoing(payload, describe: _describe),
      outgoing: true,
    );
  }

  // The send action of [message]'s first item; a file by its name's end.
  static SendActionKind _uploadKindOf(OutgoingMessage message) {
    final item = _payloadOf(message)?.items.firstOrNull;
    return switch (item?.kind) {
      MediaItemKind.photo => SendActionKind.uploadingPhoto,
      MediaItemKind.video ||
      MediaItemKind.animation => SendActionKind.uploadingVideo,
      _ when _audio.hasMatch(item?.fileName ?? '') =>
        SendActionKind.uploadingAudio,
      _ => SendActionKind.uploadingFile,
    };
  }

  // Null for a payload the codec cannot read.
  static OutgoingPayload? _payloadOf(OutgoingMessage message) {
    try {
      return const OutgoingPayloadCodec$Json().decode(message.payload);
    } on FormatException {
      return null;
    }
  }

  static final RegExp _audio = RegExp(
    r'\.(mp3|m4a|aac|ogg|oga|opus|wav|flac)$',
    caseSensitive: false,
  );
}

@immutable
final class _Messages {
  const _Messages(this.list);

  final List<OutgoingMessage> list;

  @override
  bool operator ==(Object other) =>
      other is _Messages && listEquals(other.list, list);

  @override
  int get hashCode => Object.hashAll(list);
}
