import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// What a chat member is doing toward a message right now.
///
/// Written on the wire as [value]. A kind this build does not know reads as
/// [typing] ([fromValue]): the line still says the member is busy.
enum SendActionKind {
  /// Typing a message.
  typing('typing'),

  /// Recording a voice message.
  recordingVoice('recording_voice'),

  /// Recording a round video message.
  recordingRound('recording_round'),

  /// Uploading a photo.
  uploadingPhoto('uploading_photo'),

  /// Uploading a video.
  uploadingVideo('uploading_video'),

  /// Uploading a file.
  uploadingFile('uploading_file'),

  /// Uploading an audio file or a voice message.
  uploadingAudio('uploading_audio'),

  /// Uploading a round video message.
  uploadingRound('uploading_round'),

  /// Choosing a sticker in the sticker panel.
  choosingSticker('choosing_sticker'),

  /// Playing a game.
  playingGame('playing_game'),

  /// Choosing a location to share.
  choosingLocation('choosing_location'),

  /// Choosing a contact to share.
  choosingContact('choosing_contact');

  const SendActionKind(this.value);

  /// The kind written as [value]; an unknown or missing value is [typing].
  factory SendActionKind.fromValue(String? value) {
    for (final kind in values) {
      if (kind.value == value) return kind;
    }
    return typing;
  }

  /// The kind's wire name.
  final String value;

  /// Whether the user stopping it is told to the chat with a cancel.
  ///
  /// Only a sticker choice and a recording are: they end at a moment the
  /// user picks (the panel closes, the recording stops), and the others in
  /// the chat would otherwise read them for a whole action life after.
  /// Typing and uploads end by the receiver's expiry or by the message that
  /// follows them.
  bool get cancels => switch (this) {
    choosingSticker || recordingVoice || recordingRound => true,
    _ => false,
  };

  /// Whether it is an upload of a file of some kind.
  bool get isUpload => switch (this) {
    uploadingPhoto ||
    uploadingVideo ||
    uploadingFile ||
    uploadingAudio ||
    uploadingRound => true,
    _ => false,
  };
}

/// A member [user] of [chat] doing [kind], as the server reported it.
@immutable
final class SendAction {
  /// [user], called [name], doing [kind] in [chat].
  const SendAction({
    required this.chat,
    required this.user,
    required this.name,
    required this.kind,
  });

  /// The chat it happens in.
  final CachedChatId chat;

  /// Who does it.
  final UserId user;

  /// The member's first name as the server sent it with the action: the
  /// word a group's line names them by.
  final String name;

  /// What they do.
  final SendActionKind kind;

  @override
  bool operator ==(Object other) =>
      other is SendAction &&
      other.chat == chat &&
      other.user == user &&
      other.name == name &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(chat, user, name, kind);

  // The name is user content: it stays out of logs.
  @override
  String toString() => 'SendAction($chat, $user, ${kind.name})';
}

/// The send actions alive in one chat, in the order they were first heard:
/// what its header and its chat list row show. Empty is nobody acting.
@immutable
final class ChatActivity {
  /// The [actions] alive, oldest heard first; the list is copied and then
  /// unmodifiable.
  ChatActivity(List<SendAction> actions) : actions = List.unmodifiable(actions);

  const ChatActivity._empty() : actions = const [];

  /// Nobody acting.
  static const ChatActivity none = ChatActivity._empty();

  /// The actions, oldest heard first; one per user.
  final List<SendAction> actions;

  /// Whether nobody acts.
  bool get isEmpty => actions.isEmpty;

  /// Whether someone acts.
  bool get isNotEmpty => actions.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ChatActivity && ValueEquality.lists(other.actions, actions);

  @override
  int get hashCode => Object.hashAll(actions);

  @override
  String toString() => 'ChatActivity(${actions.length})';
}
