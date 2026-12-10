import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The number roll, as a table: each change, its parts (character, x, y,
/// opacity) at the start, the middle and the end of the roll, every
/// character 10 wide on a line 20 tall.
void main() {
  double width(String _) => 10;
  const p = ChromeNumberRollPart.new;

  List<ChromeNumberRollPart> at(ChromeNumberRoll roll, double t) =>
      roll.partsAt(roll.startProgress * (1 - t), widthOf: width, height: 20);

  final rows =
      <(String, ChromeNumberRoll, Map<double, List<ChromeNumberRollPart>>)>[
        (
          '9 -> 10 rolls down; the added last digit rolls in too',
          ChromeNumberRoll(from: 9, to: 10),
          {
            0: [p('9', 0, 0, 1), p('1', 0, -20, 0), p('0', 10, -20, 0)],
            0.5: [
              p('9', 0, 10, 0.5),
              p('1', 0, -10, 0.5),
              p('0', 10, -10, 0.5),
            ],
            1: [p('1', 0, 0, 1), p('0', 10, 0, 1)],
          },
        ),
        (
          '10 -> 9 rolls up; the dropped digit goes up and out',
          ChromeNumberRoll(from: 10, to: 9),
          {
            0: [p('1', 0, 0, 1), p('9', 0, 20, 0), p('0', 10, 0, 1)],
            0.5: [
              p('1', 0, -10, 0.5),
              p('9', 0, 10, 0.5),
              p('0', 10, -10, 0.5),
            ],
            1: [p('9', 0, 0, 1)],
          },
        ),
        (
          '1 -> 2 rolls down',
          ChromeNumberRoll(from: 1, to: 2),
          {
            0: [p('1', 0, 0, 1), p('2', 0, -20, 0)],
            0.5: [p('1', 0, 10, 0.5), p('2', 0, -10, 0.5)],
            1: [p('2', 0, 0, 1)],
          },
        ),
        (
          '12 -> 11 rolls up its last digit; the first stays still',
          ChromeNumberRoll(from: 12, to: 11),
          {
            0: [p('1', 0, 0, 1), p('2', 10, 0, 1), p('1', 10, 20, 0)],
            0.5: [p('1', 0, 0, 1), p('2', 10, -10, 0.5), p('1', 10, 10, 0.5)],
            1: [p('1', 0, 0, 1), p('1', 10, 0, 1)],
          },
        ),
      ];

  for (final (name, roll, frames) in rows) {
    for (final MapEntry(key: t, value: parts) in frames.entries) {
      test('$name, at $t', () => expect(at(roll, t), parts));
    }
  }

  test('with "#" the rule turns over and the slide is 4', () {
    final roll = ChromeNumberRoll(from: 1, to: 2, prefix: true);
    expect(roll.forward, isFalse);
    expect(at(roll, 0.5), [
      p('#', 0, 0, 1),
      p('1', 10, -2, 0.5),
      p('2', 10, 2, 0.5),
    ]);
    expect(ChromeNumberRoll.durationOf(prefix: true).inMilliseconds, 180);
    expect(ChromeNumberRoll.durationOf(prefix: false).inMilliseconds, 150);
  });

  test('the easing accelerates, then decelerates', () {
    expect(ChromeNumberRoll.curve.transform(0.5), closeTo(0.5, 1e-9));
    expect(ChromeNumberRoll.curve.transform(0.25), lessThan(0.25));
    expect(ChromeNumberRoll.curve.transform(0.75), greaterThan(0.75));
  });

  testWidgets('shows its number at once, then rolls each change over 150 ms', (
    tester,
  ) async {
    Widget host(int n) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: ChromeNumberText(
          number: n,
          style: const TextStyle(fontSize: 18, color: Color(0xFF000000)),
        ),
      ),
    );
    await tester.pumpWidget(host(9));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.bySemanticsLabel('9'), findsOneWidget);
    await tester.pumpWidget(host(10));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 151));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.bySemanticsLabel('10'), findsOneWidget);
  });
}
