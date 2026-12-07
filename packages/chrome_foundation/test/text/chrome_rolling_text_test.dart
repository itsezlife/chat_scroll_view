/// The rolling text: which parts of a changing line stay and which roll,
/// the roll's clock and its queue, and the widget and the menu's speed
/// slider rolling on a change.
///
/// **Seam:** `ChromeRollingLine` and `ChromeTextRoll` as plain values on a
/// test ticker; `ChromeRollingText` and `ChromeMenuSpeedSlider` pumped,
/// read through their sizes and the frames they schedule.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const TextStyle _style = TextStyle(fontSize: 14, fontFamily: 'Roboto');

ChromeRollingLine _line(
  String from,
  String to, {
  ChromeRollingSplit split = ChromeRollingSplit.characters,
}) => ChromeRollingLine(
  from: from,
  to: to,
  style: _style,
  direction: TextDirection.ltr,
  split: split,
);

void main() {
  group('ChromeRollingLine', () {
    // (split, from, to, for each new part the old part it stays as).
    final table = <(ChromeRollingSplit, String, String, List<int>)>[
      // A digit that changes rolls; the rest stays where it is from the end.
      (ChromeRollingSplit.characters, '1.5x', '2.5x', [-1, 1, 2, 3]),
      // A shorter value: matched from the end.
      (ChromeRollingSplit.characters, '1.5x', '2x', [-1, 3]),
      (ChromeRollingSplit.characters, '1x', '1x', [0, 1]),
      (ChromeRollingSplit.characters, '', '2x', [-1, -1]),
      (ChromeRollingSplit.words, '3 messages', '4 messages', [-1, 1]),
      (ChromeRollingSplit.words, '1 message', '2 messages', [-1, -1]),
      // The same word at the same place from the end stays, even when a
      // word after it changed.
      (ChromeRollingSplit.words, '3 of 12', '4 of 13', [-1, 1, -1]),
    ];
    for (final (split, from, to, stays) in table) {
      test('${split.name}: "$from" → "$to"', () {
        final line = _line(from, to, split: split);
        addTearDown(line.dispose);
        expect(line.stays, stays);
      });
    }

    test('its width moves with the roll', () {
      final line = _line('1.5x', '2x');
      addTearDown(line.dispose);
      expect(line.sizeAt(0).width, line.fromWidth);
      expect(line.sizeAt(1).width, line.toWidth);
      expect(
        line.sizeAt(0.5).width,
        closeTo((line.fromWidth + line.toWidth) / 2, 1e-9),
      );
    });
  });

  group('ChromeTextRoll', () {
    testWidgets('rolls to a new text, and a text asked for meanwhile waits '
        'for the roll to end; a later one replaces it', (tester) async {
      final roll = ChromeTextRoll(
        vsync: const TestVSync(),
        text: '1x',
        motion: ChromeRollingMotion.quick,
      );
      addTearDown(roll.dispose);
      expect(roll.value, 1);
      expect(roll.isRolling, isFalse);

      roll.go('1.5x');
      expect((roll.from, roll.to), ('1x', '1.5x'));
      expect(roll.isRolling, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 80));
      expect(roll.value, inExclusiveRange(0, 1));

      roll
        ..go('2x')
        ..go('2.5x');
      // Still on the first roll.
      expect(roll.to, '1.5x');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 1));
      expect((roll.from, roll.to), ('1.5x', '2.5x'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(roll.isRolling, isFalse);
      expect(roll.value, 1);
    });

    test('lands at once under instant motion', () {
      final roll = ChromeTextRoll(vsync: const TestVSync(), text: 'a')
        ..go('b', speed: ChromeMotionSpeed.instant);
      addTearDown(roll.dispose);
      expect(roll.isRolling, isFalse);
      expect((roll.from, roll.to, roll.value), ('a', 'b', 1.0));
    });
  });

  group('ChromeRollingText', () {
    Widget host(String text) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: ChromeRollingText(
          key: const ValueKey('rolling'),
          text: text,
          style: _style,
        ),
      ),
    );

    testWidgets('a change rolls over the motion, its box moving to the new '
        'width; its label is the text', (tester) async {
      await tester.pumpWidget(host('1x'));
      final rolling = find.byKey(const ValueKey('rolling'));
      final from = tester.getSize(rolling).width;
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(host('1.5x'));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 60));
      final mid = tester.getSize(rolling).width;
      await tester.pump(const Duration(milliseconds: 400));
      final to = tester.getSize(rolling).width;
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(mid, greaterThan(from));
      expect(mid, lessThan(to));
      expect(tester.getSemantics(rolling).label, '1.5x');
    });
  });

  group('ChromeMenuSpeedSlider', () {
    Future<void> open(WidgetTester tester, ChromeMotionSpeed speed) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext context;
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeMotionScope(
            speed: speed,
            child: MaterialApp(
              home: Builder(
                builder: (c) {
                  context = c;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      ChromeMenu.show(
        context,
        anchor: const Rect.fromLTWH(300, 40, 48, 48),
        look: const ChromeMenuLook.classic(),
        entries: [
          ChromeMenuSpeedSlider.entry(
            speed: 1,
            label: 'Speed',
            onChanged: (speed, {required isFinal}) {},
          ),
        ],
      );
      await tester.pumpAndSettle();
    }

    testWidgets('its speed rolls as a tap changes it, and settles', (
      tester,
    ) async {
      await open(tester, ChromeMotionSpeed.normal);
      final slider = find.byType(ChromeMenuSpeedSlider);
      final box = tester.getRect(slider);
      expect(tester.binding.hasScheduledFrame, isFalse);
      // A tap sets the value at once: only the words' roll moves after it.
      await tester.tapAt(
        Offset(
          box.left + box.width * ChromeMenuSpeed.valueOf(2),
          box.center.dy,
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('under instant motion the speed changes without a roll', (
      tester,
    ) async {
      await open(tester, ChromeMotionSpeed.instant);
      final box = tester.getRect(find.byType(ChromeMenuSpeedSlider));
      await tester.tapAt(
        Offset(
          box.left + box.width * ChromeMenuSpeed.valueOf(2),
          box.center.dy,
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
