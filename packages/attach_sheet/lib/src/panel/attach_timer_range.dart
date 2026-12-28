import 'package:flutter/foundation.dart';

/// The times after opening a user may choose from, by the second.
@immutable
final class AttachTimerRange {
  /// From [least] to [most] seconds, [initial] proposed.
  const AttachTimerRange({this.least = 1, this.most = 60, this.initial = 10})
    : assert(least > 0, 'A time is above nothing.'),
      assert(
        least <= initial && initial <= most,
        'The one proposed is among them.',
      );

  /// The shortest.
  final int least;

  /// The longest.
  final int most;

  /// Where the choice starts for an item with no such time yet.
  final int initial;

  /// How many there are.
  int get count => most - least + 1;

  @override
  bool operator ==(Object other) =>
      other is AttachTimerRange &&
      other.least == least &&
      other.most == most &&
      other.initial == initial;

  @override
  int get hashCode => Object.hash(least, most, initial);
}
