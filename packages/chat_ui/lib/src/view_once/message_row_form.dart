import 'package:content_model/content_model.dart' show MediaItem, MediaItemKind;
import 'package:meta/meta.dart';

/// What the row of a message is: its content, or, once that went by being
/// opened, a line that says so.
///
/// | Message | Row |
/// | --- | --- |
/// | nothing in it goes once opened | [MessageRowForm.content] |
/// | a photo, video, voice or round video that goes, not opened | [MessageRowForm.content] |
/// | the same, opened: for the user who got it and for the one who sent it | [MessageRowForm.spent] |
///
/// The line has no bubble, sender, picture, time or reactions, and stands
/// alone: the messages beside it are no run with it. The message stays in its
/// chat, and is deleted as any other.
@immutable
sealed class MessageRowForm {
  const MessageRowForm();

  /// The row of a message with [media], whose content [isGone] or not.
  factory MessageRowForm.of(List<MediaItem> media, {required bool isGone}) {
    if (!isGone) return const MessageRowForm.content();
    for (final item in media) {
      if (item.lifetime.isLimited) return MessageRowForm.spent(item.kind);
    }
    return const MessageRowForm.content();
  }

  /// The message as it is.
  const factory MessageRowForm.content() = MessageRowForm$Content;

  /// The line in place of an item of [kind].
  const factory MessageRowForm.spent(MediaItemKind kind) = MessageRowForm$Spent;

  /// Whether the message's content is gone.
  bool get isSpent => this is MessageRowForm$Spent;
}

/// The message as it is.
final class MessageRowForm$Content extends MessageRowForm {
  /// The message as it is.
  const MessageRowForm$Content();

  @override
  bool operator ==(Object other) => other is MessageRowForm$Content;

  @override
  int get hashCode => (MessageRowForm$Content).hashCode;
}

/// The line in place of what is gone.
final class MessageRowForm$Spent extends MessageRowForm {
  /// In place of an item of [kind].
  const MessageRowForm$Spent(this.kind);

  /// What was there.
  final MediaItemKind kind;

  @override
  bool operator ==(Object other) =>
      other is MessageRowForm$Spent && other.kind == kind;

  @override
  int get hashCode => Object.hash(MessageRowForm$Spent, kind);
}
