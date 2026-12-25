import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AutoDownloadContext;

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
    this.onOpenViewer,
    this.onItemMenu,
    this.onLinkPreview,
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

  /// Opens the viewer on a tap on an item: the request and the message's
  /// items, which hold what the request names by id (the chat screen opens
  /// `ChatMediaViewer` from `chat_ui` with it).
  final void Function(
    BuildContext context,
    MediaViewerRequest request,
    List<MediaItem> items,
  )?
  onOpenViewer;

  /// The options affordance's semantics action on an item of a message.
  final void Function(
    BuildContext context,
    int messageId,
    MediaHitPart part,
    Rect rect,
  )?
  onItemMenu;

  /// A tap on a link preview card of a message.
  final void Function(int messageId, LinkPreviewHitPart part, LinkPreview page)?
  onLinkPreview;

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
