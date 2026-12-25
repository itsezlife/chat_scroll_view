import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:content_model/content_model.dart';

/// The host's one way from a message to what a chat list row shows of it
/// ([MessagePreview]): the body decoded from its markdown (inline styles,
/// spoilers and inline emoji kept), its media, and a lone sticker or GIF
/// told apart by [describe]. Every source of the demo (the shipped history,
/// the demo server's log, the backend) previews through it, so a row reads
/// the same whichever wrote it.
abstract final class ChatMessagePreview {
  /// The preview of [message]; a system message is a service line.
  static MessagePreview of(
    IChatMessage message, {
    DescribeContent describe = BundledPacks.describe,
  }) => switch (message) {
    SystemChatMessage(:final content) => MessagePreview.of(
      ChatBodyMarkdown.decode(content),
      service: true,
    ),
    _ => MessagePreview.of(
      ChatBodyMarkdown.decode(message.text ?? ''),
      media: message.media,
      describe: describe,
    ),
  };

  /// The preview of a message whose markdown body is [body], with [media]
  /// in the outbox's stored form (as the demo server keeps it).
  static MessagePreview ofStored(
    String body, {
    Map<String, Map<String, Object?>> media = const {},
    DescribeContent describe = BundledPacks.describe,
  }) {
    final items = <MediaItem>[];
    for (final MapEntry(:key, :value) in media.entries) {
      try {
        final item = const DemoOutgoingItemCodec().decode(value);
        items.add(
          item.toMediaItem(
            id: MediaItemId(key),
            localKey: DemoOutgoingMedia.localKeyOf(item.mediaKey),
          ),
        );
      } on FormatException {
        // An item this build cannot read is left out of the preview; the
        // chat shows what it can of the message.
      }
    }
    return MessagePreview.of(
      ChatBodyMarkdown.decode(body),
      media: items,
      describe: describe,
    );
  }

  /// The preview of a message on its way, from its outgoing [payload]: its
  /// body and the media its items say it holds.
  static MessagePreview ofOutgoing(
    DemoOutgoingPayload payload, {
    DescribeContent describe = BundledPacks.describe,
  }) => MessagePreview.of(
    ChatBodyMarkdown.decode(payload.body),
    media: [
      for (final (index, item) in payload.items.indexed)
        item.toMediaItem(
          id: MediaItemId('outgoing-$index'),
          localKey: DemoOutgoingMedia.localKeyOf(item.mediaKey),
        ),
    ],
    describe: describe,
  );

  /// The preview of a markdown body alone (a backend message: text only).
  static MessagePreview ofBody(
    String body, {
    DescribeContent describe = BundledPacks.describe,
  }) => MessagePreview.of(ChatBodyMarkdown.decode(body), describe: describe);
}
