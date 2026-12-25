/// Whose the back is while something without a route is over a page.
///
/// **Seam:** [ChromeBackClaim] and [ChromeMenu.show] on a page whose own
/// [PopScope] leaves by itself, under the platform's back.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BuildContext page;
  late int steps;

  Future<void> pump(WidgetTester tester) async {
    steps = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: ChromeMotionScope(child: child!),
        ),
        home: Builder(
          builder: (context) {
            page = context;
            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (_, _) {
                if (ChromeBackClaim.isHeldOn(ModalRoute.of(context))) return;
                steps++;
              },
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
  }

  testWidgets('the newest claim alone hears a back, then the one under it, '
      'then the page', (tester) async {
    await pump(tester);
    final heard = <String>[];
    ChromeBackClaim claim(String name) {
      late final ChromeBackClaim held;
      return held = ChromeBackClaim.hold(
        ModalRoute.of(page),
        onBack: () {
          heard.add(name);
          held.release();
        },
      );
    }

    claim('menu');
    final top = claim('peek');
    expect(ChromeBackClaim.isHeldOn(ModalRoute.of(page)), isTrue);
    await back(tester);
    expect(heard, ['peek']);
    top.release();
    await back(tester);
    expect(heard, ['peek', 'menu']);
    expect(steps, 0);
    expect(ChromeBackClaim.isHeldOn(ModalRoute.of(page)), isFalse);
    await back(tester);
    expect(heard, ['peek', 'menu']);
    expect(steps, 1);
  });

  testWidgets('without a page there is nothing to claim', (tester) async {
    ChromeBackClaim.hold(null, onBack: () => fail('no back')).release();
    await tester.pump();
    expect(ChromeBackClaim.isHeldOn(null), isFalse);
  });

  testWidgets('a menu has the back until it closes', (tester) async {
    await pump(tester);
    final menu = ChromeMenu.show(
      page,
      anchor: const Rect.fromLTWH(100, 100, 40, 40),
      look: const ClassicMenuLook(),
      entries: [
        ChromeMenuEntry.custom(
          height: 48,
          builder: (_, _) => const SizedBox.expand(),
        ),
      ],
    );
    await tester.pumpAndSettle();
    await back(tester);
    expect(menu.phase.value, isA<ChromeMenuPhase$Closing>());
    expect(steps, 0);
    await back(tester);
    expect(steps, 1);
    await tester.pumpAndSettle();
    expect(menu.isOpen, isFalse);
  });
}
