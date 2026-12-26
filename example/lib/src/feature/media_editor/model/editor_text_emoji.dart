import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart' show HostContentKey;
import 'package:mpx_editor/mpx_editor.dart';
import 'package:panel_shell/panel_shell.dart';

/// The chat's emoji for a text in the media editor: in the keyboard's place
/// or over the button of a desktop.
abstract interface class EditorTextEmoji implements EditTextPanel {
  /// Lets them go, after the editor.
  void dispose();

  /// Types into [text] what [event] says: an emoji of the chat by its content
  /// key, any other as it is; a custom one stands in the text as
  /// [textOf] reads it. Whether there was something to type.
  static bool type(
    PanelEvent event,
    EntitiesController text, {
    required RecentsStore recents,
    required String? Function(ContentKey key) textOf,
  }) {
    switch (event) {
      case ContentPicked(:final key, :final recentsKind, :final source):
        switch (key) {
          case ContentKey$Unicode(:final sequence):
            text.insert(sequence);
          case _:
            final sequence = textOf(key);
            if (sequence == null) return false;
            text.insert(sequence, picture: HostContentKey(key.encoded));
        }
        unawaited(recents.record(key, kind: recentsKind, source: source));
        return true;
      case BackspaceRequested():
        text.deleteBack();
        return true;
      default:
        return false;
    }
  }
}
