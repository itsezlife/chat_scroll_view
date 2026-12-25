import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// Which reactions a chat allows.
@immutable
sealed class ReactionsMode {
  /// Every reaction of the host's set, and custom ones where the user may
  /// choose them.
  const factory ReactionsMode.all() = ReactionsMode$All;

  /// Only [reactions], in the chat's order; a custom one among them is open
  /// to every member.
  factory ReactionsMode.list(List<Reaction> reactions) = ReactionsMode$List;

  /// None: reactions are off.
  const factory ReactionsMode.none() = ReactionsMode$None;

  const ReactionsMode._();
}

/// [ReactionsMode.all].
final class ReactionsMode$All extends ReactionsMode {
  /// See [ReactionsMode.all].
  const ReactionsMode$All() : super._();

  @override
  bool operator ==(Object other) => other is ReactionsMode$All;

  @override
  int get hashCode => (ReactionsMode$All).hashCode;

  @override
  String toString() => 'ReactionsMode.all';
}

/// [ReactionsMode.list].
final class ReactionsMode$List extends ReactionsMode {
  /// See [ReactionsMode.list]. A repeated reaction keeps its first place.
  ReactionsMode$List(List<Reaction> reactions)
    : reactions = List.unmodifiable({...reactions}),
      super._();

  /// The reactions allowed, each once; unmodifiable.
  final List<Reaction> reactions;

  @override
  bool operator ==(Object other) =>
      other is ReactionsMode$List &&
      ValueEquality.lists(other.reactions, reactions);

  @override
  int get hashCode =>
      Object.hash(ReactionsMode$List, Object.hashAll(reactions));

  @override
  String toString() => 'ReactionsMode.list(${reactions.length})';
}

/// [ReactionsMode.none].
final class ReactionsMode$None extends ReactionsMode {
  /// See [ReactionsMode.none].
  const ReactionsMode$None() : super._();

  @override
  bool operator ==(Object other) => other is ReactionsMode$None;

  @override
  int get hashCode => (ReactionsMode$None).hashCode;

  @override
  String toString() => 'ReactionsMode.none';
}
