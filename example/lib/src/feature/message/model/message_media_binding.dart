import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_sounds.dart';
import 'package:chat_ui/chat_ui.dart' show ViewOncePictureRow;
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AutoDownloadContext;

/// What a tap on a message's media opens: the chat the message is in answers.
abstract interface class MessageMediaTaps {
  /// Opens the viewer on [request]'s item, over [items], which are the
  /// message's and hold what the request names by id. [cell] is the tapped
  /// media. [cellOf] tells what the cell of an item seen once draws over its
  /// picture now.
  void openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    ValueGetter<ViewOncePictureRow?>? cellOf,
  });

  /// Opens the options of the item [part] names in the message [messageId],
  /// over the item's global [rect]: the options' semantics action.
  void openItemMenu(
    BuildContext cell,
    int messageId,
    MediaHitPart part,
    Rect rect,
  );

  /// Opens the [part] tapped of the message [messageId]'s link preview card,
  /// which shows [page].
  void openLinkPreview(
    int messageId,
    LinkPreviewHitPart part,
    LinkPreview page,
  );
}

/// What a chat's media bubbles take from the chat screen: the platform's
/// message media policy, the receiver's link preview lookups, and where a
/// tap on an item, a card or an item's options goes.
///
/// One per chat screen, created and disposed with it (ADR 029: per-chat
/// controllers).
final class MessageMediaBinding {
  /// The media of the chat [chatId], laid out by [policy] (the running
  /// platform's by default); [resolver] looks up the link previews a
  /// received message names without a page.
  MessageMediaBinding({
    required this.chatId,
    required this.resolver,
    MessageMediaPolicy? policy,
    this.downloadContext,
    this.resolveHistoryLinkPreviews = false,
    this.taps,
    this.sounds,
  }) : policy = policy ?? MessageMediaPolicy.platform();

  /// The chat the media's events name.
  final ChatId chatId;

  /// How every media bubble of the chat is laid out and painted.
  final MessageMediaPolicy policy;

  /// Looks up a received message's link preview when it came without a
  /// page.
  final LinkPreviewResolver resolver;

  /// The class of the conversation the media shows in.
  final AutoDownloadContext? downloadContext;

  /// Whether a received message that came without a link preview field has
  /// the links of its body looked up.
  final bool resolveHistoryLinkPreviews;

  /// Takes the taps on the media; null for media that answers none.
  final MessageMediaTaps? taps;

  /// What plays the chat's voices, round videos and music; null where nothing
  /// does (a preview of a draft).
  final MessageSounds? sounds;

  final Map<int, LinkPreviewRequest> _lookups = {};
  bool _disposed = false;

  /// The lookup of [candidates] for the message [messageId]: one per
  /// message while the screen is open, so a bubble that scrolls away and
  /// back does not ask again.
  LinkPreviewRequest lookUp(int messageId, List<Uri> candidates) {
    assert(!_disposed, 'The media host is disposed.');
    return _lookups[messageId] ??= resolver.resolve(candidates);
  }

  /// Cancels the lookups still pending.
  void dispose() {
    _disposed = true;
    for (final request in _lookups.values) {
      request.cancel();
    }
    _lookups.clear();
  }
}
