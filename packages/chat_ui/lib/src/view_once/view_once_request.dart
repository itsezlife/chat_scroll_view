import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/foundation.dart';

/// A view-once item the user wants to play, and what its surface says of it.
@immutable
final class ViewOnceRequest {
  /// The item of [entry], in a chat with [peerName].
  const ViewOnceRequest({
    required this.entry,
    this.peerName = '',
    this.isPersonal = true,
    this.isOwnChat = false,
  });

  /// The item, its message and its chat.
  final ChatPlaybackEntry entry;

  /// Who plays an item the user sent: the other person's first name, or the
  /// name of the group.
  final String peerName;

  /// Whether the chat is one with one other person.
  final bool isPersonal;

  /// Whether it is the user's chat with themselves.
  final bool isOwnChat;

  /// Whether someone else sent the message.
  bool get isIncoming => entry.isIncoming;

  /// Whether the item is a round video, not a voice message.
  bool get isRound => entry.item.kind == MediaItemKind.round;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceRequest &&
      other.entry == entry &&
      other.peerName == peerName &&
      other.isPersonal == isPersonal &&
      other.isOwnChat == isOwnChat;

  @override
  int get hashCode => Object.hash(entry, peerName, isPersonal, isOwnChat);

  @override
  String toString() => 'ViewOnceRequest($entry)';
}
