import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';

/// Joins the chat viewport's cues to the chrome's door.
///
/// The viewport's package sees no chrome, so its cues play the system's
/// haptics until something points them elsewhere. A host does it once, as it
/// starts, beside binding its door:
///
/// ```dart
/// ChromeCues.bind(ChromeCues(sink: hostSink));
/// ChatUiCues.bindViewport();
/// ```
abstract final class ChatUiCues {
  /// Points [ChatViewportCues] at the bound [ChromeCues].
  static void bindViewport() => ChatViewportCues.play = _play;

  /// Gives the viewport the system's haptics back.
  static void unbindViewport() =>
      ChatViewportCues.play = ChatViewportCues.system;

  static void _play(ChatViewportCue cue) => ChromeCues.play(switch (cue) {
    ChatViewportCue.messageHeld => ChromeMoment.messageHeld,
    ChatViewportCue.reactionStripTurned => ChromeMoment.reactionStripTurned,
  });
}
