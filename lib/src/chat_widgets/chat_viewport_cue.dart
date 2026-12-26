import 'package:flutter/services.dart' show HapticFeedback;

/// A moment of the chat's own gestures the hand feels.
enum ChatViewportCue {
  /// A long press was taken on a message: it is selected, or let go.
  messageHeld,

  /// A pull on the message menu's reactions passed the point where its
  /// release expands them, or came back under it.
  reactionStripTurned,
}

/// What plays the cues of the viewport and its message menu.
///
/// One for the app: a cue is named from a gesture deep in the viewport. A
/// host with one door for its haptics points it there once, as it starts.
abstract final class ChatViewportCues {
  /// Plays a cue; [system] unless a host replaces it.
  static void Function(ChatViewportCue cue) play = system;

  /// Plays [cue] on the system's haptics: a vibration for a held message, a
  /// selection click for the strip.
  static void system(ChatViewportCue cue) => switch (cue) {
    ChatViewportCue.messageHeld => HapticFeedback.vibrate(),
    ChatViewportCue.reactionStripTurned => HapticFeedback.selectionClick(),
  }.ignore();
}
