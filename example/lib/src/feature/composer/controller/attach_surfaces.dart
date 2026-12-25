import 'dart:ui' show FlutterView;

import 'package:attach_sheet/attach_sheet.dart'
    show AttachCaptionPopup, AttachSheetPolicy, ConfirmBoxSlots;
import 'package:chat_composer/chat_composer.dart' show ComposerController;
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_surfaces.dart';
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import 'package:message_media/message_media.dart' show MessageMediaPolicy;
import 'package:mpx_ui/mpx_ui.dart' show FileBrowserNotice, LibraryPickerStatus;

/// What attaching shows of the app's own in the sheet, on the confirm box and
/// over it, and what the media editor over them asks for ([editor]).
abstract interface class AttachSurfaces {
  /// The surfaces of the media editor.
  EditorSurfaces get editor;

  /// The chat's emoji over the box, typed into [caption] and drawn in [view].
  AttachCaptionPopup captionPopup(
    ComposerController caption, {
    required FlutterView view,
  });

  /// The parts of the box of [family] for a chat whose messages lay media out
  /// by [media].
  ConfirmBoxSlots boxSlots(
    BuildContext context,
    MessageMediaPolicy media, {
    required AttachSheetPolicy family,
  });

  /// The picture over the words of [notice] on the Files page; null for the
  /// page's own glyph.
  Widget? filesNoticePicture(BuildContext context, FileBrowserNotice notice);

  /// The picture over the words of the photo library's [status]; null for the
  /// page's own glyph.
  Widget? galleryPicture(BuildContext context, LibraryPickerStatus status);
}
