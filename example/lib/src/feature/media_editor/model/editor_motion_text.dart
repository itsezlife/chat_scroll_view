import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:mpx_editor/mpx_editor.dart' show MotionLoss;

/// What to say of content that moved in the editor and is not in the result
/// as it was.
abstract final class EditorMotionText {
  /// The words for [loss] in [l10n]'s language.
  static String of(MotionLoss loss, AppLocalizations l10n) => switch (loss) {
    MotionLoss.still => l10n.editorMotionStill,
    MotionLoss.order => l10n.editorMotionReordered,
  };
}
