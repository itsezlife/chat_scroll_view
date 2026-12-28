/// The speed slider row of a chrome menu: its arithmetic, and a drag and a
/// tap in an open menu.
///
/// **Seam:** `ChromeMenuSpeed` as plain Dart; the slider inside a classic
/// menu opened by `ChromeMenu.show`, driven by real gestures.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChromeMenuSpeed', () {
    test('writes a speed with one decimal, none when whole', () {
      expect(ChromeMenuSpeed.format(1), '1x');
      expect(ChromeMenuSpeed.format(1.5), '1.5x');
      expect(ChromeMenuSpeed.format(0.2), '0.2x');
      expect(ChromeMenuSpeed.format(2.04), '2x');
    });

    test('maps 0.2 to 3 onto the track and back', () {
      expect(ChromeMenuSpeed.valueOf(0.2), 0);
      expect(ChromeMenuSpeed.valueOf(3), 1);
      expect(ChromeMenuSpeed.speedOf(ChromeMenuSpeed.valueOf(1.5)), 1.5);
    });

    test('snaps to a stop within the window, and only there', () {
      final one = ChromeMenuSpeed.valueOf(1);
      expect(ChromeMenuSpeed.snap(one + 0.04), one);
      expect(ChromeMenuSpeed.snap(one + 0.07), one + 0.07);
      expect(
        ChromeMenuSpeed.snap(one + 0.07, within: ChromeMenuSpeed.tapSnap),
        one,
      );
    });
  });

  group('ChromeMenuSpeedRange', () {
    test('a range of its own has its own ends and stops', () {
      const range = ChromeMenuSpeedRange(min: 0.5, max: 2.5, stops: [1, 1.7]);
      expect(range.valueOf(0.5), 0);
      expect(range.valueOf(2.5), 1);
      expect(range.valueOf(1), 0.25);
      expect(range.speedOf(0.25), 1);
      expect(range.snap(0.27), 0.25);
      expect(range.snap(0.4), 0.4);
    });

    test('the standard one is the slider without a range', () {
      expect(
        ChromeMenuSpeedRange.standard.valueOf(1.4),
        ChromeMenuSpeed.valueOf(1.4),
      );
    });
  });

  group('ChromeMenuSpeedSlider', () {
    testWidgets('a tap in the middle of a narrower range gives its middle', (
      tester,
    ) async {
      final changes = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          home: ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: Center(
              child: SizedBox(
                width: 200,
                child: ChromeMenuSpeedSlider(
                  speed: 1,
                  label: 'Speed',
                  range: const ChromeMenuSpeedRange(
                    min: 0.5,
                    max: 2.5,
                    stops: [],
                  ),
                  onChanged: (speed, {required isFinal}) => changes.add(speed),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(ChromeMenuSpeedSlider));
      expect(changes, [1.5]);
    });

    testWidgets('its name is written at the start, or the speed is there', (
      tester,
    ) async {
      Future<void> pump({required bool writesLabel}) => tester.pumpWidget(
        MaterialApp(
          home: ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: Center(
              child: SizedBox(
                width: 400,
                child: ChromeMenuSpeedSlider(
                  speed: 1,
                  label: 'Speed',
                  writesLabel: writesLabel,
                  onChanged: (_, {required isFinal}) {},
                ),
              ),
            ),
          ),
        ),
      );
      final slider = find.descendant(
        of: find.byType(ChromeMenuSpeedSlider),
        matching: find.byType(CustomPaint),
      );
      bool atStart(Offset at) => at.dx >= 20 && at.dx < 40;
      final startsWithWords = paints
        ..something((name, arguments) {
          if (name != #drawParagraph) return false;
          return atStart(arguments[1] as Offset);
        });
      await pump(writesLabel: true);
      expect(slider, startsWithWords);
      final named = tester.renderObject(slider);
      var count = 0;
      final counts = paints
        ..everything((name, arguments) {
          if (name == #drawParagraph) count++;
          return true;
        });
      expect(named, counts);
      final all = count;
      await pump(writesLabel: false);
      count = 0;
      expect(slider, counts);
      expect(count, all - 2, reason: 'the name goes, twice drawn');
      expect(find.bySemanticsLabel('Speed'), findsOneWidget);
    });

    Future<List<(double, bool)>> openSlider(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final changes = <(double, bool)>[];
      late BuildContext context;
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: MaterialApp(
            home: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.expand();
              },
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
            onChanged: (speed, {required isFinal}) =>
                changes.add((speed, isFinal)),
          ),
        ],
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      return changes;
    }

    testWidgets('a drag moves the speed by the finger\'s travel and ends '
        'final; the menu stays open', (tester) async {
      final changes = await openSlider(tester);
      final slider = find.byType(ChromeMenuSpeedSlider);
      final width = tester.getSize(slider).width;

      await tester.drag(slider, Offset(width * 0.25, 0));
      await tester.pump();

      expect(changes.last.$2, isTrue);
      expect(changes.where((c) => !c.$2), isNotEmpty);
      expect(changes.last.$1, greaterThan(1.5));
      expect(slider, findsOneWidget);
    });

    testWidgets('a tap sets the speed under the finger, snapping to a stop', (
      tester,
    ) async {
      final changes = await openSlider(tester);
      final slider = find.byType(ChromeMenuSpeedSlider);
      final box = tester.getRect(slider);
      final at = ChromeMenuSpeed.valueOf(2) + 0.06;

      await tester.tapAt(Offset(box.left + box.width * at, box.center.dy));
      await tester.pump();

      expect(changes.single.$1, closeTo(2, 1e-9));
      expect(changes.single.$2, isTrue);
    });
  });
}
