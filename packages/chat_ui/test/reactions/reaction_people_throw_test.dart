import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const lasts = Duration(milliseconds: 1000);
  ReactionPeopleThrow throwOf(int count) => ReactionPeopleThrow(
    count: count,
    extent: 80,
    lasts: lasts,
    random: math.Random(3),
  );

  test('each starts as nothing in the middle and ends as nothing before the '
      'effect does', () {
    final people = throwOf(3);
    for (var i = 0; i < 3; i++) {
      final first = people.pictureAt(i, Duration.zero);
      expect(first.center, const Offset(40, 40));
      expect(first.size, 0);
      expect(people.pictureAt(i, lasts).size, 0);
    }
  });

  test('out after 350 ms: apart from the others, in the upper part, then '
      'sinking', () {
    final people = throwOf(3);
    final out = [
      for (var i = 0; i < 3; i++) people.pictureAt(i, ReactionPeopleThrow.out),
    ];
    for (final picture in out) {
      expect(picture.size, inInclusiveRange(12.8, 19.2));
      expect(picture.center.dx, inInclusiveRange(16, 64));
      expect(picture.center.dy, inInclusiveRange(0, 48));
    }
    expect((out[0].center - out[1].center).distance, greaterThan(10));
    final later = people.pictureAt(0, const Duration(milliseconds: 400));
    expect(later.center.dx, out[0].center.dx);
    expect(later.center.dy, closeTo(out[0].center.dy + 2, 1e-9));
  });

  test('a throw on the way is above the straight line', () {
    final people = throwOf(1);
    final end = people.pictureAt(0, ReactionPeopleThrow.out).center;
    final half = people.pictureAt(0, ReactionPeopleThrow.out ~/ 2).center;
    expect(half.dy, lessThan((40 + end.dy) / 2 - 20));
  });
}
