import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/created_stickers.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_ui/chat_ui.dart' show MessageMenuDelivery;
import 'package:content_model/content_model.dart';
import 'package:content_model/markdown.dart' show RichTextMarkdown;

/// Which messages the user may edit: the chat's editing capabilities and the
/// platform's `MessageEditPolicy`, asked about this app's messages.
///
/// A sticker or a GIF sent as a message has no text to change, so no edit
/// action is offered on one: not in the message menu,
/// not from the selection bar, not by any shortcut. A message is one of them
/// when its body is a lone document that the app describes as a sticker or a
/// GIF (`describe`, the pack content it holds). A custom emoji alone is text with an emoji in it and is
/// editable; so is a lone document nobody describes, since nothing says it is
/// not text.
///
/// Every door to edit mode asks here, so the rule lives in one place and a new
/// door cannot forget it.
abstract final class MessageEditability {
  /// Whether the text of [message] may be edited in a chat with the
  /// capabilities [chat], as [policy] answers for its [factsOf].
  static bool canEdit(
    IChatMessage message, {
    required ChatCapabilities chat,
    required MessageEditPolicy policy,
    required DateTime now,
    required bool isOwn,
    required DescribeContent describe,
    MessageMenuDelivery delivery = MessageMenuDelivery.sent,
  }) => policy
      .textEdit(
        chat,
        factsOf(message, isOwn: isOwn, describe: describe, delivery: delivery),
        now: now,
      )
      .isAllowed;

  /// What the edit policy needs to know of [message]: what it holds, when it
  /// was sent, and whether it was ([delivery]). With several items the content
  /// is the first one's, or [item]'s when one is named.
  static EditableMessage factsOf(
    IChatMessage message, {
    required bool isOwn,
    required DescribeContent describe,
    MessageMenuDelivery delivery = MessageMenuDelivery.sent,
    MediaItem? item,
  }) => EditableMessage(
    content: _contentOf(message, item, describe),
    sentAt: message.createdAt,
    isOwn: isOwn,
    isSent: delivery == MessageMenuDelivery.sent,
    isInAlbum: message.media.length > 1,
    isProtected: message.staysInChat,
    selfDestructs: message.selfDestructs,
  );

  static EditableContent _contentOf(
    IChatMessage message,
    MediaItem? item,
    DescribeContent describe,
  ) {
    if (message case ChatMessage$User(
      :final emojiOnly,
    ) when _isStickerOrGif(emojiOnly, describe)) {
      return EditableContent.sticker;
    }
    return switch ((item ?? message.media.firstOrNull)?.kind) {
      null => EditableContent.text,
      MediaItemKind.photo => EditableContent.photo,
      MediaItemKind.video => EditableContent.video,
      MediaItemKind.animation => EditableContent.animation,
      _ => EditableContent.file,
    };
  }

  /// Whether editing [message] edits a caption: the message carries media
  /// items, so an emptied text is a valid edit (the media stays, uncaptioned).
  /// Text alone, a link preview included, keeps some text.
  static bool editsCaption(IChatMessage message) => message.media.isNotEmpty;

  /// Whether a message with the markdown [body] may be edited.
  static bool canEditBody(String body, {required DescribeContent describe}) =>
      !_isStickerOrGif(
        EmojiOnlyText.of(RichTextMarkdown.decode(body)),
        describe,
      );

  static bool _isStickerOrGif(EmojiOnly? emojiOnly, DescribeContent describe) {
    if (emojiOnly == null || emojiOnly.items.length != 1) return false;
    final key = emojiOnly.items.single.key;
    if (key is! ContentKey$Document) return false;
    // Content the host lists but does not bundle is a sticker or a GIF by its
    // key alone: a restart has not described it yet.
    if (GiphyContent.isKey(key) ||
        CorpusStickerPack.isKey(key) ||
        CreatedStickers.isKey(key)) {
      return true;
    }
    return switch (describe(key)?.semanticKind) {
      SemanticKind.sticker || SemanticKind.gif => true,
      _ => false,
    };
  }
}
