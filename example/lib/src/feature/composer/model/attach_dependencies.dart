import 'package:chat_scroll_view_example/src/feature/composer/data/local_file_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/sent_document_history.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable, immutable;
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_library/mpx_library.dart' show MediaSaver;
import 'package:panel_presentation/panel_presentation.dart';

/// What attaching takes from the app: the device's media and files, and the
/// emoji of its caption.
@immutable
final class AttachDependencies {
  /// The attach sheet's and the confirm box's dependencies.
  const AttachDependencies({
    required this.library,
    required this.captures,
    required this.saver,
    required this.options,
    required this.samplesGlass,
    required this.emoji,
    required this.recents,
    required this.keyboardHeights,
    required this.editor,
    required this.filePictures,
    required this.openSentHistory,
  });

  /// The device's photo library and its players.
  final DeviceLibrary library;

  /// Where the camera keeps each shot.
  final CaptureCache captures;

  /// Saves a sent shot to the gallery.
  final MediaSaver saver;

  /// Keeps the user's send options.
  final KeyValueStore options;

  /// Whether the sheet's glass samples what is under it.
  final ValueListenable<bool> samplesGlass;

  /// The emoji page of a caption.
  final EmojiPanelContent emoji;

  /// Where an emoji picked into a caption is recorded.
  final RecentsStore recents;

  /// The keyboard height remembered per orientation.
  final KeyboardHeightStore keyboardHeights;

  /// What the media editor over the sheet or the box takes: the drafts of the
  /// picks among it.
  final EditorDependencies editor;

  /// The pictures of the device's image files, for the Files page's rows.
  final LocalFilePictures filePictures;

  /// Makes the list of the files the user sent over all chats, for one open of
  /// the sheet, a month named by [monthOf]. Its messages are read when it is
  /// asked, none as it is made.
  final SentDocumentHistory Function({
    required String Function(DateTime local) monthOf,
  })
  openSentHistory;
}
