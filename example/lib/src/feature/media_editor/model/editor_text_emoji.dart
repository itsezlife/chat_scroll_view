import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_emoji_panel.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_emoji_popup.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart' show HostContentKey;
import 'package:mpx_editor/mpx_editor.dart';
import 'package:panel_shell/panel_shell.dart';

/// The chat's emoji for a text in the media editor: in the keyboard's place
/// ([EditorEmojiPanel]), or over the button of a desktop ([EditorEmojiPopup]).
abstract interface class EditorTextEmoji implements EditTextPanel {
  /// Those of the platform it runs on.
  factory EditorTextEmoji(Dependencies dependencies) =>
      switch (EditEnvironment.forPlatform().platform) {
        EditPlatform.macOS ||
        EditPlatform.desktop => EditorEmojiPopup(dependencies),
        EditPlatform.android ||
        EditPlatform.iOS ||
        EditPlatform.web => EditorEmojiPanel(dependencies),
      };

  /// Lets them go, after the editor.
  void dispose();

  /// Types into [text] what [event] says: an emoji of the chat by its content
  /// key, any other as it is. Whether there was something to type.
  static bool type(
    PanelEvent event,
    EntitiesController text, {
    required RecentsStore recents,
  }) {
    switch (event) {
      case ContentPicked(:final key, :final recentsKind, :final source):
        switch (key) {
          case ContentKey$Unicode(:final sequence):
            text.insert(sequence);
          case _:
            final sequence = AnimatedEmojiPack.of(key)?.sequence;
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
