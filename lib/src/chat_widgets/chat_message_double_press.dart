import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A **double press** on a message, as the viewport reports it to the host.
@immutable
final class ChatMessageDoublePress {
  /// A double press on [messageId] at [global].
  const ChatMessageDoublePress({required this.messageId, required this.global});

  /// The message's id.
  final int messageId;

  /// Where the second press was, on the screen.
  final Offset global;

  @override
  bool operator ==(Object other) =>
      other is ChatMessageDoublePress &&
      other.messageId == messageId &&
      other.global == global;

  @override
  int get hashCode => Object.hash(messageId, global);

  @override
  String toString() => 'ChatMessageDoublePress($messageId, at $global)';
}
