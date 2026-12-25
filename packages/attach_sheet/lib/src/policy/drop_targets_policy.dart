import 'package:flutter/foundation.dart';

/// Whether places outside the chat (the rows of a chat list) take files
/// dragged over them, and how long a drag rests on one before it opens.
@immutable
final class DropTargetsPolicy {
  /// A policy.
  const DropTargetsPolicy({required this.takesDrops, required this.opensAfter});

  /// The places take nothing: a family that is not dragged to, and the web,
  /// where the chat's own cards take the whole page's drags.
  static const DropTargetsPolicy none = DropTargetsPolicy(
    takesDrops: false,
    opensAfter: null,
  );

  /// The desktop's: a drag that rests on a place for a second opens it.
  static const DropTargetsPolicy $Desktop = DropTargetsPolicy(
    takesDrops: true,
    opensAfter: Duration(seconds: 1),
  );

  /// Whether a drag lights the places up and may be let go on them.
  final bool takesDrops;

  /// How long the pointer rests on a place before it opens, each move counted
  /// anew; null for never.
  final Duration? opensAfter;

  /// This policy with some values changed; `opensAfter: () => null` for places
  /// that never open.
  DropTargetsPolicy copyWith({
    bool? takesDrops,
    ValueGetter<Duration?>? opensAfter,
  }) => DropTargetsPolicy(
    takesDrops: takesDrops ?? this.takesDrops,
    opensAfter: opensAfter == null ? this.opensAfter : opensAfter(),
  );

  @override
  bool operator ==(Object other) =>
      other is DropTargetsPolicy &&
      other.takesDrops == takesDrops &&
      other.opensAfter == opensAfter;

  @override
  int get hashCode => Object.hash(takesDrops, opensAfter);
}
