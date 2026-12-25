import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;

/// The messages on their way or failed, by chat, as the outbox last reported
/// them: what the chat list marks a chat's top message with, and what the
/// chat's members are told while media goes up. A message sent or cancelled
/// leaves.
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

  /// Takes [message]'s new status, as the outbox tells it.
  void note(OutgoingMessage message) {
    final chatId = ChatId.ofOutbox(message.chatId);
    final chat = _$messages.putIfAbsent(chatId, () => {});
    switch (message.status) {
      case OutgoingStatus$Sent() || OutgoingStatus$Cancelled():
        if (chat.remove(message.clientMessageId) == null) return;
        _$lastLeftSent[chatId] = switch (message.status) {
          OutgoingStatus$Sent() => true,
          _ => false,
        };
      case _:
        chat[message.clientMessageId] = message;
    }
    if (!_$disposed) _$revision.value++;
  }

  /// The newest unsent message of each chat, as the chat list shows it in
  /// the chat's top message's place.
  Map<ChatId, ChatTopMessage> get tops => {
    for (final MapEntry(key: chat, value: messages) in _$messages.entries)
      if (messages.values.toList() case final list when list.isNotEmpty)
        chat: ?_topOf(list.reduce((a, b) => a.position >= b.position ? a : b)),
  };

  /// Whether the last message of [chatId] that stopped being unsent was
  /// sent; false when it was cancelled (or none was).
  bool lastWasSent(ChatId chatId) => _$lastLeftSent[chatId] ?? false;

  /// What the chat list marks [chatId]'s own top message with while a
  /// message of it is unsent: failed when one failed, else on its way; null
  /// when none is. Known from each message's first status change this run.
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
