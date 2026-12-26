import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show NotificationSettings;
import 'package:flutter/foundation.dart';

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

  /// The moments that `NotificationSettings.inChatSound` is about.
  static const Set<ChromeMoment> ticks = {
    ChromeMoment.messageSent,
    ChromeMoment.messageReceived,
  };

  /// The host's switches in front of its [sink]: the sounds of the open chat
  /// ([ticks]) are heard with `inChatSound` of [settings] on, every sound
  /// with [sounds], every haptic with [haptics]. The switch of the ticks
  /// leaves their haptics alone. Each is asked as a cue plays.
  static ChromeCueSink gate(
    ChromeCueSink sink, {
    required ValueGetter<NotificationSettings> settings,
    ValueGetter<bool>? sounds,
    ValueGetter<bool>? haptics,
    Set<ChromeMoment> ticks = ticks,
  }) => ChromeCueGate(
    sink,
    sounds: (moment) =>
        (sounds?.call() ?? true) &&
        (!ticks.contains(moment) || settings().inChatSound),
    haptics: haptics == null ? null : (_) => haptics(),
  );

  static void _play(ChatViewportCue cue) => ChromeCues.play(switch (cue) {
    ChatViewportCue.messageHeld => ChromeMoment.messageHeld,
    ChatViewportCue.reactionStripTurned => ChromeMoment.reactionStripTurned,
  });
}
