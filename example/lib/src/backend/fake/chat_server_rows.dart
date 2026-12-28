import 'package:chat_outbox/chat_outbox.dart'
    show ClientMessageId, OutboxStoredMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_marks.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

/// The in-process server's messages as the app's rows, numbered as the
/// server numbers them, and a send's items as the server keeps them.
///
/// The media of the user's own messages is never uploaded anywhere the app
/// could fetch it from, so each row read tells the app's media registry
/// again where its pictures come from: a restart forgot them.
final class ChatServerRows {
  /// The rows, their media told to [_media].
  const ChatServerRows(this._media);

  final OutgoingMediaRegistry _media;

  /// [message]'s row, with the [marks] the server tells of it. An item the
  /// codec cannot read is left out.
  ChatMessage$User rowOf(ChatServerMessage message, ChatServerMarks marks) {
    final at = message.sentAt.toLocal();
    return ChatMessage$User(
      id: message.id,
      sender: message.sender,
      senderId: message.senderId,
      createdAt: at,
      updatedAt: message.editedAt?.toLocal() ?? at,
      content: message.body,
      payload: message.extras,
      media: mediaOf(message),
      reactions: marks.reactions,
      contentOpened: marks.contentOpened,
      contentOpenedAt: marks.contentOpenedAt,
    );
  }

  /// [message], its [marks] with it, as the outbox's rows are matched with
  /// it.
  OutboxStoredMessage storedOf(
    ChatServerMessage message,
    ChatServerMarks marks,
  ) => OutboxStoredMessage(
    rowOf(message, marks),
    clientMessageId: switch (message.clientMessageId) {
      final id? => ClientMessageId(id),
      null => null,
    },
  );

  /// The media [message] carries, each item's source known to the app from
  /// here on.
  List<MediaItem> mediaOf(ChatServerMessage message) => [
    for (final MapEntry(:key, :value) in message.media.entries)
      if ((MediaItemId.tryParse(key), _itemOf(value)) case (
        final id?,
        final item?,
      ))
        item.toMediaItem(
          id: id,
          localKey: OutgoingMediaItem.localKeyOf(item.mediaKey),
        ),
  ];

  /// What the server keeps of [payload]'s items, by item id, for the
  /// [items] a send carries (by item id, their local keys). An item dropped
  /// from the message is not among [items], so it is not kept.
  static Map<String, Map<String, Object?>> keptOf(
    OutgoingPayload payload,
    Map<MediaItemId, MediaKey> items,
  ) {
    final facts = {for (final item in payload.items) item.mediaKey: item};
    return {
      for (final MapEntry(:key, :value) in items.entries)
        if (facts[value] case final fact?)
          '$key': const OutgoingMediaItemCodec().encode(fact),
    };
  }

  /// Tells the app where the pictures of [stored] come from: a message's
  /// media, by item id, as the server keeps it.
  void know(Map<String, Map<String, Object?>> stored) =>
      stored.values.forEach(_itemOf);

  /// The item kept as [stored]; null for one the codec cannot read.
  ///
  /// No job reads the edit of a video the server has any more, so it is known
  /// by its cover alone and the edit's other files may go.
  static OutgoingMediaItem? storedItem(Map<String, Object?> stored) {
    try {
      final item = const OutgoingMediaItemCodec().decode(stored);
      return switch (item.source) {
        OutgoingSource$Edited(:final cover) => item.withSource(
          OutgoingSource.edited(cover: cover, files: const []),
        ),
        _ => item,
      };
    } on FormatException {
      return null;
    }
  }

  OutgoingMediaItem? _itemOf(Map<String, Object?> stored) {
    final item = storedItem(stored);
    if (item case OutgoingMediaItem(:final source?)) {
      _media.know(
        item.mediaKey,
        source,
        descriptor: item.mediaDescriptor,
        isMade: item.isMade,
      );
    }
    return item;
  }
}
