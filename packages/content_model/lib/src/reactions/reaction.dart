import 'package:content_model/src/identity/content_key.dart';
import 'package:meta/meta.dart';

/// What a user answers a message with: a unicode emoji of the host's
/// reaction set, or a custom emoji.
///
/// Two reactions are equal when they name the same emoji. An emoji compares
/// exactly, as [ContentKey.unicode] does: the spelling (with or without a
/// variation selector) is the reaction set's, and the server's pictures use
/// the same one.
@immutable
sealed class Reaction {
  /// The unicode emoji [emoji], which must not be empty.
  const factory Reaction.emoji(String emoji) = Reaction$Emoji;

  /// The custom emoji [key]: a document or external key, never a unicode
  /// one.
  const factory Reaction.custom(ContentKey key) = Reaction$Custom;

  /// The reaction [key] names: the way back from [Reaction.key], for a list
  /// that keeps keys (the recents store).
  factory Reaction.ofKey(ContentKey key) => switch (key) {
    ContentKey$Unicode(:final sequence) => Reaction.emoji(sequence),
    ContentKey$Document() || ContentKey$External() => Reaction.custom(key),
  };

  const Reaction._();

  /// The content the reaction names.
  ContentKey get key;
}

/// [Reaction.emoji].
final class Reaction$Emoji extends Reaction {
  /// See [Reaction.emoji].
  const Reaction$Emoji(this.emoji)
    : assert(emoji != '', 'An emoji reaction needs an emoji.'),
      super._();

  /// The emoji's exact sequence.
  final String emoji;

  @override
  ContentKey get key => ContentKey.unicode(emoji);

  @override
  bool operator ==(Object other) =>
      other is Reaction$Emoji && other.emoji == emoji;

  @override
  int get hashCode => Object.hash(Reaction$Emoji, emoji);

  @override
  String toString() => 'Reaction.emoji($emoji)';
}

/// [Reaction.custom].
final class Reaction$Custom extends Reaction {
  /// See [Reaction.custom].
  const Reaction$Custom(this.key)
    : assert(
        key is! ContentKey$Unicode,
        'A unicode emoji is Reaction.emoji: two forms of one emoji would '
        'not be equal.',
      ),
      super._();

  @override
  final ContentKey key;

  @override
  bool operator ==(Object other) =>
      other is Reaction$Custom && other.key == key;

  @override
  int get hashCode => Object.hash(Reaction$Custom, key);

  @override
  String toString() => 'Reaction.custom($key)';
}
