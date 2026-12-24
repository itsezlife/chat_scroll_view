import 'package:content_model/content_model.dart';

/// A [ReactionSet] of given emoji for tests; it has only the content it is
/// given, so every fallback can be played.
final class FakeReactionSet implements ReactionSet {
  /// A set of [order], with [content] by reaction and role.
  FakeReactionSet(
    List<Reaction> order, {
    Map<(Reaction, ReactionRole), ContentKey> content = const {},
  }) : order = List.unmodifiable(order),
       _content = Map.of(content);

  final Map<(Reaction, ReactionRole), ContentKey> _content;

  @override
  final List<Reaction> order;

  @override
  bool contains(Reaction reaction) => order.contains(reaction);

  @override
  ContentKey? contentOf(Reaction reaction, ReactionRole role) =>
      switch ((reaction, role)) {
        (Reaction$Custom(), ReactionRole.around) => null,
        (Reaction$Custom(:final key), _) => key,
        (Reaction$Emoji(), _) => _content[(reaction, role)],
      };
}
