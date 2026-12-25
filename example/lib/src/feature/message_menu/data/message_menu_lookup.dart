import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_policy.dart'
    show MessageMenuContent;
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart'
    show DescribeContent;
import 'package:chat_scroll_view_example/src/feature/packs/data/chat_pack_targets.dart';
import 'package:content_model/content_model.dart';
import 'package:message_media/message_media.dart' show LinkPreviewMediaSizeRule;

/// What the menu reads of a message of the chat: its media, the sticker or
/// GIF it is, its link preview card and the packs of its emoji. What the user
/// may do with them is the chat's commands' (`ChatActions`).
final class MessageMenuLookup {
  /// Reads the messages of [source]. [describe] says what a content key is
  /// and [library] what of it the user has; without them a message is no
  /// sticker or GIF and names no pack.
  const MessageMenuLookup(
    ChatDataSource source, {
    DescribeContent? describe,
    ContentLibrary? library,
  }) : _source = source,
       _describe = describe,
       _library = library;

  final ChatDataSource _source;
  final DescribeContent? _describe;
  final ContentLibrary? _library;

  /// The media items of the message [messageId].
  List<MediaItem> mediaOf(int messageId) =>
      _source.getMessage(messageId)?.media ?? const [];

  /// The sticker or GIF the message [messageId] is, or null.
  MessageMenuContent? contentOf(int messageId) {
    final body = _source.getMessage(messageId)?.text;
    final (describe, library) = (_describe, _library);
    if (body == null || describe == null || library == null) return null;
    final key = StickerMessageBody.keyOf(body);
    if (key == null) return null;
    return switch (describe(key)) {
      ContentDescriptor(semanticKind: SemanticKind.sticker, :final pack) =>
        MessageMenuContent.sticker(
          key: key,
          pack: pack,
          packInstalled:
              pack != null &&
              library.installStateOf(pack) == PackInstallState.installed,
          favourite: library.favouriteStickers.value.contains(key),
        ),
      ContentDescriptor(semanticKind: SemanticKind.gif) =>
        MessageMenuContent.gif(key: key),
      _ => null,
    };
  }

  /// The packs of the custom emoji in the message [messageId], each once.
  List<PackId> emojiPacksOf(int messageId) =>
      switch ((_source.getMessage(messageId)?.text, _describe)) {
        (final text?, final describe?) => ChatPackTargets.emojiPacksOf(
          text,
          describe,
        ),
        _ => const [],
      };

  /// The address of the link preview card of the message [messageId]: the
  /// page's, else the sender's options'; null for no card.
  Uri? linkPreviewUrlOf(int messageId) => switch (_previewOf(messageId)) {
    final preview? => preview.page?.url ?? preview.options.url,
    null => null,
  };

  /// The media item of the link preview card of the message [messageId], as
  /// the card's layout names it, or null when the card shows none (or the
  /// message carries no page: a page the receiver looked up is not here).
  MediaItem? cardMediaOf(int messageId) => switch (_previewOf(
    messageId,
  )?.page) {
    final page? => switch (LinkPreviewMediaSizeRule.mediaOf(page)) {
      (:final descriptor, :final slot) => MediaItem(
        id: MediaItemId.linkPreviewOf('$messageId', slot: slot),
        descriptor: descriptor,
        kind: slot == LinkPreviewMediaSlot.photo ? MediaItemKind.photo : null,
      ),
      null => null,
    },
    null => null,
  };

  MessageLinkPreview? _previewOf(int messageId) => switch (_source.getMessage(
    messageId,
  )) {
    UserChatMessage(:final payload) => LinkPreviewWire.readLinkPreview(payload),
    _ => null,
  };
}
