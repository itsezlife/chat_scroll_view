import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset;

/// Two fingers that move apart, followed by themselves: whoever else follows
/// one of them, such as the hold on the record button, keeps it.
///
/// The first two that come down are the pinch; more are left out. Once one of
/// the two is gone it is over, and the next that comes down begins another.
final class RecordPinch {
  /// Tells [onScale] how many times as far apart the two are as they came
  /// down, and [onEnd] once they are no pair any more.
  RecordPinch({required this.onScale, required this.onEnd});

  /// The distance now over that at the beginning.
  final ValueChanged<double> onScale;

  /// The pair is over.
  final VoidCallback onEnd;

  final Map<int, Offset> _$fingers = {};
  (int, int)? _pair;
  double _apart = 0;

  /// Whether two fingers are followed.
  bool get isActive => _pair != null;

  /// The finger [pointer] came down at [place].
  void down(int pointer, Offset place) {
    _$fingers[pointer] = place;
    if (_pair != null || _$fingers.length < 2) return;
    final [first, last, ...] = _$fingers.keys.toList(growable: false);
    final apart = (_$fingers[first]! - _$fingers[last]!).distance;
    if (apart <= 0) return;
    _pair = (first, last);
    _apart = apart;
  }

  /// It is at [place] now.
  void move(int pointer, Offset place) {
    if (!_$fingers.containsKey(pointer)) return;
    _$fingers[pointer] = place;
    if (_pair case (
      final first,
      final last,
    ) when pointer == first || pointer == last) {
      onScale((_$fingers[first]! - _$fingers[last]!).distance / _apart);
    }
  }

  /// It was lifted, or taken away.
  void up(int pointer) {
    _$fingers.remove(pointer);
    if (_pair case (
      final first,
      final last,
    ) when pointer == first || pointer == last) {
      _end();
    }
  }

  /// Follows none of them any more.
  void clear() {
    _$fingers.clear();
    if (_pair != null) _end();
  }

  void _end() {
    _pair = null;
    onEnd();
  }
}
