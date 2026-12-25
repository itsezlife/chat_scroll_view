import 'package:chat_outbox/chat_outbox.dart'
    show ClientMessageId, OutboxStoredMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';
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

  final DemoOutgoingMedia _media;

  /// [message]'s row. An item the codec cannot read is left out.
  UserChatMessage rowOf(DemoServerMessage message) {
    final at = message.sentAt.toLocal();
    return UserChatMessage(
      id: message.id,
      sender: message.sender,
      senderId: message.senderId,
      createdAt: at,
      updatedAt: message.editedAt?.toLocal() ?? at,
      content: message.body,
      payload: message.extras,
      media: mediaOf(message),
    );
  }

  /// [message] as the outbox's rows are matched with it.
  OutboxStoredMessage storedOf(DemoServerMessage message) =>
      OutboxStoredMessage(
        rowOf(message),
        clientMessageId: switch (message.clientMessageId) {
          final id? => ClientMessageId(id),
          null => null,
        },
      );

  /// The media [message] carries, each item's source known to the app from
  /// here on.
  List<MediaItem> mediaOf(DemoServerMessage message) => [
    for (final MapEntry(:key, :value) in message.media.entries)
      if ((MediaItemId.tryParse(key), _itemOf(value)) case (
        final id?,
        final item?,
      ))
        item.toMediaItem(
          id: id,
          localKey: DemoOutgoingMedia.localKeyOf(item.mediaKey),
        ),
  ];

  /// What the server keeps of [payload]'s items, by item id, for the
  /// [items] a send carries (by item id, their local keys). An item dropped
  /// from the message is not among [items], so it is not kept.
  static Map<String, Map<String, Object?>> keptOf(
    DemoOutgoingPayload payload,
    Map<MediaItemId, MediaKey> items,
  ) {
    final facts = {for (final item in payload.items) item.mediaKey: item};
    return {
      for (final MapEntry(:key, :value) in items.entries)
        if (facts[value] case final fact?)
          '$key': const DemoOutgoingItemCodec().encode(fact),
    };
  }

  DemoOutgoingItem? _itemOf(Map<String, Object?> stored) {
    final DemoOutgoingItem item;
    try {
      item = const DemoOutgoingItemCodec().decode(stored);
    } on FormatException {
      return null;
    }
    if (item.source case final source?) {
      _media.know(item.mediaKey, source, descriptor: item.mediaDescriptor);
    }
    return item;
  }
}
