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

  group('ChromeMenuSpeedSlider', () {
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
