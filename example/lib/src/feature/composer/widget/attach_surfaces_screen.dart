import 'dart:ui' show FlutterView;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_composer/chat_composer.dart' show ComposerController;
import 'package:chat_scroll_view_example/src/feature/composer/controller/attach_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/box_emoji_popup.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_box_album.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/files_notice_sticker.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_surfaces_screen.dart';
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import 'package:message_media/message_media.dart' show MessageMediaPolicy;
import 'package:mpx_ui/mpx_ui.dart' show FileBrowserNotice, LibraryPickerStatus;

/// The box's emoji popup and album as the chat draws them, and the stickers
/// over the sheet's empty states.
final class AttachSurfaces$Screen implements AttachSurfaces {
  /// The surfaces over the content of [dependencies].
  const AttachSurfaces$Screen(this.dependencies);

  /// What the media editor takes: the chat's content among it.
  final EditorDependencies dependencies;

  @override
  EditorSurfaces get editor => EditorSurfaces$Screen(dependencies);

  @override
  AttachCaptionPopup captionPopup(
    ComposerController caption, {
    required FlutterView view,
  }) =>
      BoxEmojiPopup(content: dependencies.panel, caption: caption, view: view);

  @override
  ConfirmBoxSlots boxSlots(
    BuildContext context,
    MessageMediaPolicy media, {
    required AttachSheetPolicy family,
  }) => ChatBoxAlbum.slotsOf(context, media, family: family);

  @override
  Widget? filesNoticePicture(BuildContext context, FileBrowserNotice notice) =>
      FilesNoticeSticker.of(dependencies.panel.known.noticeStickers, notice);

  @override
  Widget? galleryPicture(BuildContext context, LibraryPickerStatus status) =>
      FilesNoticeSticker.ofGallery(
        dependencies.panel.known.noticeStickers,
        status,
      );
}
