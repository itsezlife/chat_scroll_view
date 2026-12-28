import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

/// The counter roll, as a table: each change, its frame (pill, slot, scale,
/// texts) at the start, the middle and the end of its time, under a linear
/// motion (so time is progress), every character 8 wide.
void main() {
  const linear = MotionSpec(Duration(milliseconds: 100), Curves.linear);
  const motion = ChromeCounterMotion(
    appear: linear,
    disappear: linear,
    replace: linear,
    travel: 10,
    bump: 0.1,
  );
  double slotOf(String text) => text.isEmpty ? 8 : 8.0 * text.length;
  const layer = ChromeCounterLayer.new;
  ChromeCounterFrame frame(
    double slot,
    double scale,
    List<ChromeCounterLayer> layers,
  ) => ChromeCounterFrame(
    visible: true,
    slot: slot,
    scale: scale,
    layers: layers,
  );
  final peak = 1 + 0.1 * ChromeCounterMotion.bumpOut.transform(1);

  final rows =
      <
        (
          String,
          ChromeCounterRoll,
          ChromeCounterPhase,
          Map<double, ChromeCounterFrame>,
        )
      >[
        (
          'none -> 3 scales in',
          ChromeCounterRoll(null, '3', motion: motion),
          ChromeCounterPhase.appear,
          {
            0: frame(8, 0, [layer('3')]),
            0.5: frame(8, 0.5, [layer('3')]),
            1: frame(8, 1, [layer('3')]),
          },
        ),
        (
          '3 -> none scales out, keeping its slot',
          ChromeCounterRoll('3', null, motion: motion),
          ChromeCounterPhase.disappear,
          {
            0: frame(8, 1, [layer('3')]),
            0.5: frame(8, 0.5, [layer('3')]),
            1: frame(8, 0, [layer('3')]),
          },
        ),
        (
          '3 -> 5 rolls the digit up from below, in the first half, with a '
              'bump at the middle',
          ChromeCounterRoll('3', '5', motion: motion),
          ChromeCounterPhase.replace,
          {
            0: frame(8, 1, [
              layer('5', shown: [true], dy: 10, alpha: 0),
              layer('3', shown: [true], alpha: 1),
            ]),
            0.25: frame(
              8,
              1 + 0.1 * ChromeCounterMotion.bumpOut.transform(0.5),
              [
                layer('5', shown: [true], dy: 5, alpha: 0.5),
                layer('3', shown: [true], dy: -5, alpha: 0.5),
              ],
            ),
            0.5: frame(8, peak, [
              layer('5', shown: [true], alpha: 1),
              layer('3', shown: [true], dy: -10, alpha: 0),
            ]),
            1: frame(8, 1, [
              layer('5', shown: [true], alpha: 1),
              layer('3', shown: [true], dy: -10, alpha: 0),
            ]),
          },
        ),
        (
          '15 -> 12 rolls the changed digit down; the 1 stays',
          ChromeCounterRoll('15', '12', motion: motion),
          ChromeCounterPhase.replace,
          {
            0: frame(16, 1, [
              layer('12', shown: [true, false]),
              layer('12', shown: [false, true], dy: -10, alpha: 0),
              layer('15', shown: [false, true], alpha: 1),
            ]),
            0.25: frame(
              16,
              1 + 0.1 * ChromeCounterMotion.bumpOut.transform(0.5),
              [
                layer('12', shown: [true, false]),
                layer('12', shown: [false, true], dy: -5, alpha: 0.5),
                layer('15', shown: [false, true], dy: 5, alpha: 0.5),
              ],
            ),
          },
        ),
        (
          '9 -> 10 rolls the whole number; the slot widens in the first half',
          ChromeCounterRoll('9', '10', motion: motion),
          ChromeCounterPhase.replace,
          {
            0: frame(8, 1, [
              layer('10', dy: 10, alpha: 0),
              layer('9', alpha: 1),
            ]),
            0.25: frame(
              12,
              1 + 0.1 * ChromeCounterMotion.bumpOut.transform(0.5),
              [layer('10', dy: 5, alpha: 0.5), layer('9', dy: -5, alpha: 0.5)],
            ),
            1: frame(16, 1, [
              layer('10', alpha: 1),
              layer('9', dy: -10, alpha: 0),
            ]),
          },
        ),
        (
          '10 -> 9 narrows and rolls down',
          ChromeCounterRoll('10', '9', motion: motion),
          ChromeCounterPhase.replace,
          {
            0.25: frame(
              12,
              1 + 0.1 * ChromeCounterMotion.bumpOut.transform(0.5),
              [layer('9', dy: -5, alpha: 0.5), layer('10', dy: 5, alpha: 0.5)],
            ),
          },
        ),
        (
          'a dot -> 3 scales the number in',
          ChromeCounterRoll('', '3', motion: motion),
          ChromeCounterPhase.appear,
          {
            0.5: frame(8, 0.5, [layer('3')]),
          },
        ),
        (
          '3 -> a dot scales the empty pill in',
          ChromeCounterRoll('3', '', motion: motion),
          ChromeCounterPhase.appear,
          {0.5: frame(8, 0.5, [])},
        ),
        (
          'the same text rests',
          ChromeCounterRoll('7', '7', motion: motion),
          ChromeCounterPhase.rest,
          {
            0: frame(8, 1, [layer('7')]),
          },
        ),
        (
          'none at rest draws no pill',
          const ChromeCounterRoll.rest(null),
          ChromeCounterPhase.rest,
          {0: ChromeCounterFrame.none},
        ),
      ];

  for (final (name, roll, phase, frames) in rows) {
    test(name, () {
      expect(roll.phase, phase);
      for (final MapEntry(key: t, value: expected) in frames.entries) {
        final actual = roll.frameAt(t, slotOf: slotOf);
        expect(actual.visible, expected.visible, reason: 'visible at $t');
        expect(actual.slot, closeTo(expected.slot, 1e-9), reason: 'slot at $t');
        expect(
          actual.scale,
          closeTo(expected.scale, 1e-9),
          reason: 'scale at $t',
        );
        expect(actual.layers, expected.layers, reason: 'layers at $t');
      }
    });
  }

  group('rules', () {
    test('every change rolls up when the motion says so', () {
      final roll = ChromeCounterRoll('5', '3', motion: ChromeCounterMotion.tab);
      expect(roll.rise, isTrue);
      final first = roll.frameAt(0, slotOf: slotOf).layers.first;
      expect(first.dy, ChromeCounterMotion.tab.travel);
    });

    test('a fall does not bump when only a rise bumps', () {
      final roll = ChromeCounterRoll(
        '5',
        '3',
        motion: ChromeCounterMotion.sideControl,
      );
      expect(roll.frameAt(0.3, slotOf: slotOf).scale, 1);
      final rise = ChromeCounterRoll(
        '3',
        '5',
        motion: ChromeCounterMotion.sideControl,
      );
      expect(rise.frameAt(0.3, slotOf: slotOf).scale, greaterThan(1));
    });

    test('a jump past the skip shows at once', () {
      final roll = ChromeCounterRoll(
        '1',
        '150',
        motion: ChromeCounterMotion.sideControl,
      );
      expect(roll.phase, ChromeCounterPhase.rest);
      expect(roll.to, '150');
      expect(
        ChromeCounterRoll(
          '1',
          '100',
          motion: ChromeCounterMotion.sideControl,
        ).phase,
        ChromeCounterPhase.replace,
      );
    });

    test('a shortened count rolls by the change given with it', () {
      ChromeCounterRoll roll(String from, String to, int change) =>
          ChromeCounterRoll(
            from,
            to,
            motion: ChromeCounterMotion.reactionChip,
            change: change,
          );
      expect(roll('1.2K', '1.3K', 20).phase, ChromeCounterPhase.replace);
      expect(roll('1.2K', '1.3K', 20).rise, isTrue);
      expect(roll('1.3K', '1.2K', -20).rise, isFalse);
      expect(roll('1.2K', '1.4K', 200).phase, ChromeCounterPhase.rest);
    });

    test('over the whole replace when not in the first half', () {
      final roll = ChromeCounterRoll('3', '5', motion: ChromeCounterMotion.tab);
      const t = 0.5;
      final p = ChromeCounterMotion.tab.replace.curve.transform(t);
      final incoming = roll.frameAt(t, slotOf: slotOf).layers.first;
      expect(incoming.alpha, closeTo(p, 1e-9));
    });

    test('the appear overshoots past 1 in the row preset', () {
      final roll = ChromeCounterRoll(null, '3');
      final scales = [
        for (var t = 0.0; t <= 1; t += 0.05)
          roll.frameAt(t, slotOf: slotOf).scale,
      ];
      expect(scales.reduce((a, b) => a > b ? a : b), greaterThan(1));
      expect(roll.frameAt(1, slotOf: slotOf).scale, closeTo(1, 1e-9));
    });

    test('the box takes the text it leaves only while it goes', () {
      expect(ChromeCounterRoll('3', null).boxText, '3');
      expect(ChromeCounterRoll('3', '12').boxText, '12');
      expect(ChromeCounterRoll(null, '4').boxText, '4');
    });

    test('textOf: digits, a dot, or none', () {
      expect(ChromeCounterRoll.textOf(3), '3');
      expect(ChromeCounterRoll.textOf(0, dot: true), '');
      expect(ChromeCounterRoll.textOf(0), isNull);
      expect(ChromeCounterRoll.textOf(-1), isNull);
    });
  });

  group('presets', () {
    test('the row: 220 in with overshoot, 150 out, 430 replace, 17, 1.10, '
        '100 ms quiet', () {
      const row = ChromeCounterMotion.dialogRow;
      expect(row.appear.duration, const Duration(milliseconds: 220));
      expect(row.appear.curve, const OvershootCurve());
      expect(row.disappear.duration, const Duration(milliseconds: 150));
      expect(row.disappear.curve, const Cubic(0.25, 0.1, 0.25, 1));
      expect(row.replace.duration, const Duration(milliseconds: 430));
      expect(row.travel, 17);
      expect(row.bump, 0.1);
      expect(row.bumpOnRiseOnly, isFalse);
      expect(row.firstHalf, isTrue);
      expect(row.clip, isFalse);
      expect(row.rebindQuiet, const Duration(milliseconds: 100));
      expect(row.appearOnMount, isFalse);
    });

    test('the tab: 250 ms, 15, always up, no bump, over the whole', () {
      const tab = ChromeCounterMotion.tab;
      expect(tab.replace.duration, const Duration(milliseconds: 250));
      expect(tab.travel, 15);
      expect(tab.upOnly, isTrue);
      expect(tab.bump, 0);
      expect(tab.firstHalf, isFalse);
    });

    test('the side control: 13, clipped, a rise bumps, skips past 99, '
        'appears on mount', () {
      const side = ChromeCounterMotion.sideControl;
      expect(side.travel, 13);
      expect(side.clip, isTrue);
      expect(side.bumpOnRiseOnly, isTrue);
      expect(side.skipBeyond, 99);
      expect(side.appearOnMount, isTrue);
      expect(side.replace.duration, const Duration(milliseconds: 430));
    });
  });
}
