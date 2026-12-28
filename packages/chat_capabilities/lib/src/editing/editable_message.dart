import 'package:chat_capabilities/src/flags/media_kind.dart';
import 'package:meta/meta.dart';

/// What a message holds, as far as an edit cares.
enum EditableContent {
  /// Text alone, a link preview included.
  text(null),

  /// A photo.
  photo(MediaKind.photo),

  /// A video.
  video(MediaKind.video),

  /// A GIF or another silent looping clip.
  animation(MediaKind.animation),

  /// A file sent as a document.
  file(MediaKind.file),

  /// An audio file.
  audio(MediaKind.audio),

  /// A voice message: its caption can be edited, its recording cannot.
  voice(MediaKind.voice),

  /// A round video message.
  roundVideo(MediaKind.roundVideo),

  /// A sticker, or another picture that is the whole body.
  sticker(null),

  /// Anything else with nothing to edit: a location, a contact, a poll, a
  /// service message.
  other(null);

  const EditableContent(this.kind);

  /// The content of a message whose media is of [kind].
  factory EditableContent.ofKind(MediaKind kind) => switch (kind) {
    MediaKind.photo => photo,
    MediaKind.video => video,
    MediaKind.animation => animation,
    MediaKind.file => file,
    MediaKind.audio => audio,
    MediaKind.voice => voice,
    MediaKind.roundVideo => roundVideo,
  };

  /// The media kind of the content; null when it is no media.
  final MediaKind? kind;
}

/// The facts of one message that decide its editing.
///
/// The chat's capabilities know no messages, so whoever asks
/// `MessageEditPolicy` fills these in from its own model.
@immutable
final class EditableMessage {
  /// A message's facts; an omitted one is what an ordinary message of the
  /// user's has.
  const EditableMessage({
    required this.content,
    required this.sentAt,
    this.isOwn = true,
    this.isSent = true,
    this.isForwarded = false,
    this.isScheduled = false,
    this.isInAlbum = false,
    this.selfDestructs = false,
    this.isProtected = false,
  });

  /// What it holds; in an album, the item that is edited.
  final EditableContent content;

  /// When it was sent: the start of the edit window.
  final DateTime sentAt;

  /// Whether the user sent it.
  final bool isOwn;

  /// Whether the server has it; false while it is sending and after it
  /// failed. An edit of it on its way leaves it sent.
  final bool isSent;

  /// Whether it was forwarded, or sent through a bot.
  final bool isForwarded;

  /// Whether it waits for its date to be sent.
  final bool isScheduled;

  /// Whether [content] is one of several items sent together.
  final bool isInAlbum;

  /// Whether its media goes away once seen.
  final bool selfDestructs;

  /// Whether the message itself is protected, whatever the chat allows.
  final bool isProtected;

  @override
  bool operator ==(Object other) =>
      other is EditableMessage &&
      other.content == content &&
      other.sentAt == sentAt &&
      other.isOwn == isOwn &&
      other.isSent == isSent &&
      other.isForwarded == isForwarded &&
      other.isScheduled == isScheduled &&
      other.isInAlbum == isInAlbum &&
      other.selfDestructs == selfDestructs &&
      other.isProtected == isProtected;

  @override
  int get hashCode => Object.hash(
    content,
    sentAt,
    isOwn,
    isSent,
    isForwarded,
    isScheduled,
    isInAlbum,
    selfDestructs,
    isProtected,
  );

  @override
  String toString() =>
      'EditableMessage(${content.name}, sentAt: $sentAt, isOwn: $isOwn, '
      'isSent: $isSent, isForwarded: $isForwarded, '
      'isScheduled: $isScheduled, isInAlbum: $isInAlbum, '
      'selfDestructs: $selfDestructs, isProtected: $isProtected)';
}
