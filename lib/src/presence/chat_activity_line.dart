import 'package:chat_scroll_view/src/presence/presence_wording.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// Which animated indicator stands before an action's words.
enum SendActionIndicatorKind {
  /// Three dots: typing, choosing a location or a contact, and every line
  /// that names two members or more.
  dots,

  /// Arcs: recording a voice message.
  record,

  /// A pulsing circle: recording or uploading a round video message.
  round,

  /// Chevrons: uploading a photo, a video, a file or audio.
  upload,

  /// Eyes: choosing a sticker.
  eyes;

  /// The indicator of [kind]. A game, which no line shows, reads as dots.
  factory SendActionIndicatorKind.of(SendActionKind kind) => switch (kind) {
    SendActionKind.typing ||
    SendActionKind.choosingLocation ||
    SendActionKind.choosingContact ||
    SendActionKind.playingGame => dots,
    SendActionKind.recordingVoice => record,
    SendActionKind.recordingRound || SendActionKind.uploadingRound => round,
    SendActionKind.uploadingPhoto ||
    SendActionKind.uploadingVideo ||
    SendActionKind.uploadingFile ||
    SendActionKind.uploadingAudio => upload,
    SendActionKind.choosingSticker => eyes,
  };
}

/// The form of the line a chat's [ChatActivity] takes in its header and
/// its chat list row, decided without a widget.
///
/// | Chat | Actions | Line |
/// | --- | --- | --- |
/// | any | none | [ChatActivityLine.none]: the header shows the status, the row its preview |
/// | direct | one | [ChatActivityLine.private]: the kind alone ("typing") |
/// | group | one | [ChatActivityLine.one]: the member's name and the kind ("Anna is typing") |
/// | group | two | [ChatActivityLine.two]: both names, any kinds read as typing |
/// | group | three or more | [ChatActivityLine.many]: the first two names and how many more |
/// | channel | any | none: a channel's readers never see who posts |
///
/// Names go in the order the members were first heard. A game is never
/// shown: its actions count as absent.
@immutable
sealed class ChatActivityLine {
  const ChatActivityLine();

  /// Nobody acts.
  const factory ChatActivityLine.none() = ChatActivityLine$None;

  /// A direct chat's peer does [kind].
  const factory ChatActivityLine.private(SendActionKind kind) =
      ChatActivityLine$Private;

  /// One member, [name], does [kind].
  const factory ChatActivityLine.one(String name, SendActionKind kind) =
      ChatActivityLine$One;

  /// Two members act.
  const factory ChatActivityLine.two(String first, String second) =
      ChatActivityLine$Two;

  /// [first], [second] and [more] others act.
  const factory ChatActivityLine.many(String first, String second, int more) =
      ChatActivityLine$Many;

  /// The line of [activity] in a chat of [kind].
  factory ChatActivityLine.of(ChatActivity activity, {required ChatKind kind}) {
    final shown = [
      for (final action in activity.actions)
        if (action.kind != SendActionKind.playingGame) action,
    ];
    return switch ((kind, shown)) {
      (ChatKind.channel, _) || (_, []) => const ChatActivityLine.none(),
      (ChatKind.direct, [final action, ...]) => ChatActivityLine.private(
        action.kind,
      ),
      (ChatKind.group, [final action]) => ChatActivityLine.one(
        action.name,
        action.kind,
      ),
      (ChatKind.group, [final first, final second]) => ChatActivityLine.two(
        first.name,
        second.name,
      ),
      (ChatKind.group, [final first, final second, ...final rest]) =>
        ChatActivityLine.many(first.name, second.name, rest.length),
    };
  }

  /// Whether nobody acts.
  bool get isNone => switch (this) {
    ChatActivityLine$None() => true,
    _ => false,
  };

  /// The indicator before the words, or null for none.
  SendActionIndicatorKind? get indicator => switch (this) {
    ChatActivityLine$None() => null,
    ChatActivityLine$Private(:final kind) ||
    ChatActivityLine$One(:final kind) => SendActionIndicatorKind.of(kind),
    ChatActivityLine$Two() ||
    ChatActivityLine$Many() => SendActionIndicatorKind.dots,
  };

  /// The line in [wording]'s words, or null for none.
  String? words(PresenceWording wording) => switch (this) {
    ChatActivityLine$None() => null,
    ChatActivityLine$Private(:final kind) => wording.kind(kind),
    ChatActivityLine$One(:final name, :final kind) => wording.someone(
      name,
      kind,
    ),
    ChatActivityLine$Two(:final first, :final second) => wording.two(
      first,
      second,
    ),
    ChatActivityLine$Many(:final first, :final second, :final more) =>
      wording.many(first, second, more),
  };
}

/// Nobody acts.
final class ChatActivityLine$None extends ChatActivityLine {
  /// Nobody acts.
  const ChatActivityLine$None();

  @override
  bool operator ==(Object other) => other is ChatActivityLine$None;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'ChatActivityLine.none()';
}

/// A direct chat's peer acts.
final class ChatActivityLine$Private extends ChatActivityLine {
  /// The peer does [kind].
  const ChatActivityLine$Private(this.kind);

  /// What they do.
  final SendActionKind kind;

  @override
  bool operator ==(Object other) =>
      other is ChatActivityLine$Private && other.kind == kind;

  @override
  int get hashCode => Object.hash(1, kind);

  @override
  String toString() => 'ChatActivityLine.private(${kind.name})';
}

/// One member acts.
final class ChatActivityLine$One extends ChatActivityLine {
  /// [name] does [kind].
  const ChatActivityLine$One(this.name, this.kind);

  /// The member's first name.
  final String name;

  /// What they do.
  final SendActionKind kind;

  @override
  bool operator ==(Object other) =>
      other is ChatActivityLine$One && other.name == name && other.kind == kind;

  @override
  int get hashCode => Object.hash(2, name, kind);

  // The name is user content: it stays out of logs.
  @override
  String toString() => 'ChatActivityLine.one(${kind.name})';
}

/// Two members act.
final class ChatActivityLine$Two extends ChatActivityLine {
  /// [first] and [second] act.
  const ChatActivityLine$Two(this.first, this.second);

  /// The member heard first.
  final String first;

  /// The member heard second.
  final String second;

  @override
  bool operator ==(Object other) =>
      other is ChatActivityLine$Two &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(3, first, second);

  @override
  String toString() => 'ChatActivityLine.two()';
}

/// Three or more members act.
final class ChatActivityLine$Many extends ChatActivityLine {
  /// [first], [second] and [more] others act.
  const ChatActivityLine$Many(this.first, this.second, this.more);

  /// The member heard first.
  final String first;

  /// The member heard second.
  final String second;

  /// How many others act.
  final int more;

  @override
  bool operator ==(Object other) =>
      other is ChatActivityLine$Many &&
      other.first == first &&
      other.second == second &&
      other.more == more;

  @override
  int get hashCode => Object.hash(4, first, second, more);

  @override
  String toString() => 'ChatActivityLine.many($more more)';
}
