import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/foundation.dart';

/// What a view-once item is.
enum ViewOnceKind {
  /// A voice message.
  voice,

  /// A round video.
  round,

  /// A photo, or an animation.
  photo,

  /// A video.
  video;

  /// Whether it is looked at in a viewer, not played on the message's own
  /// surface.
  bool get isPicture => this == photo || this == video;
}

/// A view-once item the user wants to play, and what its surface says of it.
@immutable
final class ViewOnceRequest {
  /// The item of [entry], in a chat with [peerName].
  const ViewOnceRequest({
    required this.entry,
    this.peerName = '',
    this.isPersonal = true,
    this.isOwnChat = false,
    this.timeLabel = '',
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

  /// When the message was sent, as its row tells it: a round video has it
  /// beside it. Empty shows none.
  final String timeLabel;

  /// Whether someone else sent the message.
  bool get isIncoming => entry.isIncoming;

  /// What the item is.
  ViewOnceKind get kind => switch (entry.item.kind) {
    MediaItemKind.round => ViewOnceKind.round,
    MediaItemKind.video => ViewOnceKind.video,
    final kind when kind.isPicture => ViewOnceKind.photo,
    _ => ViewOnceKind.voice,
  };

  /// Whether the item is a round video, not a voice message.
  bool get isRound => kind == ViewOnceKind.round;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceRequest &&
      other.entry == entry &&
      other.peerName == peerName &&
      other.isPersonal == isPersonal &&
      other.isOwnChat == isOwnChat &&
      other.timeLabel == timeLabel;

  @override
  int get hashCode =>
      Object.hash(entry, peerName, isPersonal, isOwnChat, timeLabel);

  @override
  String toString() => 'ViewOnceRequest($entry)';
}
