import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_ui/chat_ui.dart' show ViewOncePictureRow;
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// Notes the taps on a message's media, and opens nothing.
base class MessageMediaTaps$Fake implements MessageMediaTaps {
  /// What the viewer was asked to open.
  final List<MediaViewerRequest> opened = [];

  /// The items whose options were asked for.
  final List<(int, MediaHitPart)> menus = [];

  /// The link preview cards tapped.
  final List<(int, LinkPreviewHitPart)> cards = [];

  @override
  void openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    ValueGetter<ViewOncePictureRow?>? cellOf,
  }) => opened.add(request);

  @override
  void openItemMenu(
    BuildContext cell,
    int messageId,
    MediaHitPart part,
    Rect rect,
  ) => menus.add((messageId, part));

  @override
  void openLinkPreview(
    int messageId,
    LinkPreviewHitPart part,
    LinkPreview page,
  ) => cards.add((messageId, part));
}
