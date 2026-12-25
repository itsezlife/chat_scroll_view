import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_model/content_model.dart' show RichClipboard;
import 'package:flutter/foundation.dart';

/// What the media editor takes from the app: where its edits are kept, and
/// the chat's content that is laid over a picture. It owns nothing it holds.
@immutable
final class EditorDependencies {
  /// The editor's dependencies.
  const EditorDependencies({
    required this.edits,
    required this.sent,
    required this.kept,
    required this.moving,
    required this.panel,
    required this.clipboard,
  });

  /// The files and the drafts of the edits, and the editor's memory.
  final AttachEdits edits;

  /// The edits of what was sent, from which a lost file is made again.
  final AttachSentEdits sent;

  /// The pictures the user made for the app itself.
  final KeptEdits kept;

  /// The chat's moving content frame by frame.
  final MovingContentSource moving;

  /// The stickers and emoji of the chat's panel.
  final PanelContent panel;

  /// The clipboard a picture is pasted from.
  final RichClipboard clipboard;
}
