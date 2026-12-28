import 'package:chat_scroll_view_example/src/feature/media_editor/controller/sent_media_finish.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_text_emoji.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_editor/mpx_editor.dart'
    show EditContentKind, EditDiscardReason, EditorSkin;
import 'package:panel_shell/panel_shell.dart' show ContentPicked;

/// What the media editor's owners ask to be shown over it: the chat's own
/// content to pick from, and the parts of the editor's skin that are widgets.
///
/// The owner decides that something is shown and what follows; how it looks
/// is the screen's.
abstract interface class EditorSurfaces {
  /// Shows the chat's stickers and emoji over [context], opening on those of
  /// [kind], over the button at [anchor] where there is one; completes with
  /// the pick, null when there was none.
  Future<ContentPicked?> pickContent(
    BuildContext context, {
    required EditContentKind kind,
    Rect? anchor,
  });

  /// The chat's emoji for the texts of one open of the editor, which disposes
  /// them.
  EditorTextEmoji textEmoji();

  /// The editor's skin over [context].
  EditorSkin skin(BuildContext context);

  /// The [skin] with a second way out beside Done, which says [label] and
  /// leaves by [finish].
  EditorSkin sentSkin(
    BuildContext context, {
    required SentMediaFinish finish,
    required String label,
  });

  /// Asks over the editor before its changes are dropped; whether they are.
  Future<bool> confirmDiscard(BuildContext context, EditDiscardReason reason);

  /// Says over the editor that the photo picked cannot be read; whether the
  /// user picks another.
  Future<bool> askAnotherPhoto(BuildContext context);

  /// Tells [title], and [message] under it, over [context] until the user
  /// closes it.
  Future<void> tell(BuildContext context, String title, [String? message]);
}
