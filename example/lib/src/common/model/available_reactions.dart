import 'package:collection/collection.dart' show ListEquality;
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The emoji a server lets its users react with, in its order: which there
/// are, and nothing of how one is drawn.
///
/// Each is there once and none is custom, whatever it was made of: who may
/// choose a custom emoji is the chat's rules to say.
@immutable
final class AvailableReactions {
  /// The emoji among [reactions], in their order.
  AvailableReactions(Iterable<Reaction> reactions)
    : this._({...reactions.whereType<Reaction$Emoji>()});

  AvailableReactions._(this._set) : order = List.unmodifiable(_set);

  const AvailableReactions._none() : _set = const {}, order = const [];

  /// None: a server that names none, or that has not answered yet.
  ///
  /// The two are not told apart, for no reader asks which it is: either way
  /// there is nothing to list, and nothing to check a reaction chosen earlier
  /// by, which then stands. Whether a chat takes reactions at all is its rules'
  /// to say, and where the question stands with the server is the state of
  /// whoever asks it.
  static const AvailableReactions none = AvailableReactions._none();

  final Set<Reaction> _set;

  /// The reactions, in the server's order.
  final List<Reaction> order;

  /// Whether there are none.
  bool get isEmpty => order.isEmpty;

  /// Whether [reaction] is among them.
  bool contains(Reaction reaction) => _set.contains(reaction);

  @override
  bool operator ==(Object other) =>
      other is AvailableReactions &&
      const ListEquality<Reaction>().equals(other.order, order);

  @override
  int get hashCode => const ListEquality<Reaction>().hash(order);

  @override
  String toString() => 'AvailableReactions($order)';
}
