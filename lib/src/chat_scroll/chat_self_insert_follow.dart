import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How a list that is scrolled up goes to its end when the user's own message
/// is added there (`ChatScrollView.isSelfMessage`).
///
/// A list that is at its end already has nothing to go: it keeps the new row
/// in view.
@immutable
final class ChatSelfInsertFollow {
  /// In [duration] on [curve], however far it is.
  const ChatSelfInsertFollow({
    required Duration this.duration,
    this.curve = Curves.linear,
  });

  /// As a navigation to the newest message goes: the farther, the longer.
  const ChatSelfInsertFollow.scaled()
    : duration = null,
      curve = Curves.easeOutQuint;

  /// At once.
  const ChatSelfInsertFollow.jump() : this(duration: Duration.zero);

  /// How long it takes; null where the way decides.
  final Duration? duration;

  /// The curve of the way.
  final Curve curve;

  @override
  bool operator ==(Object other) =>
      other is ChatSelfInsertFollow &&
      other.duration == duration &&
      other.curve == curve;

  @override
  int get hashCode => Object.hash(ChatSelfInsertFollow, duration, curve);
}
