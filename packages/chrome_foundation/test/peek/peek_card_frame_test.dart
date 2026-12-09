/// The card frame's presses and motion: what a press on the card's content
/// does (a tap expands, a hold and a link take nothing, a scroll scrolls, a
/// control keeps its own, a header expands as it lifts, a passive card
/// takes nothing), how the card and its menu go, the scrim's per-direction
/// fades, and the menu card's shadow.
///
/// **Seam:** `PeekSession.show` with a `PeekCardFrame` from a page of a real
/// navigator, its content a stand-in screen whose parts log what they get;
/// driven by gestures on screen and read back through the session's phase,
/// the log and the painted geometry. 400 x 800 at a device pixel ratio of
/// 1, motion at normal speed.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  late BuildContext context;
  final controller = PeekController();
  final log = <String>[];
  final scroll = ScrollController();

  Future<void> pump() async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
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
  }

  // The stand-in screen: a header that expands as it lifts, a scrolling
  // history whose rows take taps and long presses (a link), and a control
  // that keeps its taps.
  Widget _screen(BuildContext context) => Column(
    children: [
      PeekExpandsOnLift(
        child: GestureDetector(
          onTap: () => log.add('header'),
          child: const SizedBox(height: 56, child: Text('Header')),
        ),
      ),
      Expanded(
        child: Stack(
          children: [
            ListView(
              controller: scroll,
              children: [
                for (var i = 0; i < 30; i++)
                  GestureDetector(
                    onTap: () => log.add('link $i'),
                    onLongPress: () => log.add('hold $i'),
                    child: SizedBox(height: 60, child: Text('Row $i')),
                  ),
              ],
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: PeekKeepsTap(
                child: GestureDetector(
                  onTap: () => log.add('control'),
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Text('Control'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Future<PeekSession<String>> open({
    PeekPolicy policy = PeekPolicy.chatPreview,
    bool menu = true,
  }) async {
    final session = PeekSession.show<String>(
      context,
      source: 'chat',
      policy: policy,
      frame: PeekCardFrame<String>(
        content: (context, _) => _screen(context),
        menu: menu
            ? (_) => [
                ChromeMenuEntry.action(
                  id: 'read',
                  label: 'Read',
                  onSelected: () => log.add('read'),
                ),
              ]
            : null,
      ),
      controller: controller,
      scrim: ChromeScrimPreset.peekCard,
      onExpand: (source) => log.add('expand'),
    )!;
    session.ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    if (menu) {
      session.end();
      await tester.pump();
    }
    return session;
  }
}

Rect _scaled(Rect rect, double scale, Offset about) => Rect.fromLTRB(
  about.dx + (rect.left - about.dx) * scale,
  about.dy + (rect.top - about.dy) * scale,
  about.dx + (rect.right - about.dx) * scale,
  about.dy + (rect.bottom - about.dy) * scale,
);

void main() {
  group('a press on the card', () {
    testWidgets('a tap on the content expands, and the content takes no tap '
        '(a link under it is not followed)', (tester) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      await tester.tap(find.text('Row 3'));
      await tester.pump();
      expect(session.phase.value, const PeekPhase.expanding());
      expect(h.log, isNot(contains('link 3')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.log, ['expand']);
    });

    testWidgets('a long press on the content does nothing: no long press in '
        'it, no tap, no expand', (tester) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      final press = await tester.startGesture(
        tester.getCenter(find.text('Row 3')),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await press.up();
      await tester.pump();
      expect(h.log, isEmpty);
      expect(session.phase.value, const PeekPhase.pinned(menu: true));
    });

    testWidgets('a held press longer than a tap does not expand', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      final press = await tester.startGesture(
        tester.getCenter(find.text('Row 3')),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await press.up();
      await tester.pump();
      expect(h.log, isEmpty);
      expect(session.phase.value, const PeekPhase.pinned(menu: true));
    });

    testWidgets('a drag scrolls the content and does not expand', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      await tester.drag(find.text('Row 3'), const Offset(0, -120));
      await tester.pump();
      expect(h.scroll.offset, greaterThan(0));
      expect(h.log, isEmpty);
      expect(session.phase.value, const PeekPhase.pinned(menu: true));
    });

    testWidgets('a control that keeps its taps gets them, and only it', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      await tester.tap(find.text('Control'));
      await tester.pump();
      expect(h.log, ['control']);
      expect(session.phase.value, const PeekPhase.pinned(menu: true));
    });

    testWidgets('a press on the header expands as it lifts, held or moved, '
        'and the header takes no tap', (tester) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      final press = await tester.startGesture(
        tester.getCenter(find.text('Header')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await press.moveBy(const Offset(20, 0));
      await press.up();
      await tester.pump();
      expect(session.phase.value, const PeekPhase.expanding());
      expect(h.log, isNot(contains('header')));
    });

    testWidgets('a passive card takes no press on its content', (tester) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open(
        policy: PeekPolicy.chatPreviewPassive,
        menu: false,
      );
      // A second finger while the first one holds the card.
      await tester.tap(find.text('Control'));
      await tester.tap(find.text('Row 3'));
      await tester.pump();
      expect(h.log, isEmpty);
      expect(session.phase.value, isNot(const PeekPhase.expanding()));
      session.end();
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  group('the close', () {
    testWidgets('over 150 ms ease-out-quint to 0.9 about the window centre, '
        'the card and the menu staying in place', (tester) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      final card = tester.getRect(find.text('Header'));
      final menu = tester.getRect(find.byType(ChromeMenuBody));
      session.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      // Half the close: the eased value is 1 - quint(0.5).
      final v = 1 - Curves.easeOutQuint.transform(0.5);
      final scale = 0.9 + 0.1 * v;
      const centre = Offset(200, 400);
      final cardNow = tester.getRect(find.text('Header'));
      final menuNow = tester.getRect(find.byType(ChromeMenuBody));
      final cardWant = _scaled(card, scale, centre);
      final menuWant = _scaled(menu, scale, centre);
      expect(cardNow.top, moreOrLessEquals(cardWant.top, epsilon: 0.5));
      expect(cardNow.left, moreOrLessEquals(cardWant.left, epsilon: 0.5));
      expect(menuNow.top, moreOrLessEquals(menuWant.top, epsilon: 0.5));
      expect(menuNow.left, moreOrLessEquals(menuWant.left, epsilon: 0.5));
      final opacity = tester
          .widgetList<Opacity>(
            find.ancestor(
              of: find.text('Header'),
              matching: find.byType(Opacity),
            ),
          )
          .first
          .opacity;
      expect(opacity, moreOrLessEquals(v, epsilon: 0.01));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump();
      expect(find.text('Header'), findsNothing);
    });

    testWidgets('the dim goes on the close: 150 ms, ease-out-quint', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      final session = await h.open();
      Color dim() => tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .map((box) => box.color)
          .firstWhere(
            (color) =>
                color.r == 0 && color.g == 0 && color.b == 0 && color.a > 0,
            orElse: () => const Color(0x00000000),
          );
      expect((dim().a * 255).round(), 0x2E);
      session.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      final want = (0x2E * (1 - Curves.easeOutQuint.transform(0.2))).round();
      expect((dim().a * 255).round(), closeTo(want, 1));
    });
  });

  test('the card scrim fades in on the open and out on the close', () {
    const preset = ChromeScrimPreset.peekCard;
    expect(preset.stillFade.duration, const Duration(milliseconds: 190));
    expect(preset.stillFade.curve, Curves.linear);
    expect(preset.stillFadeOut.duration, const Duration(milliseconds: 150));
    expect(preset.stillFadeOut.curve, Curves.linear);
    expect(preset.dimFade.duration, const Duration(milliseconds: 190));
    expect(preset.dimFade.curve, const OvershootCurve(1.02));
    expect(preset.dimFadeOut.duration, const Duration(milliseconds: 150));
    // Read on the clock running back: after a fraction s of the close the
    // dim is at 1 - quint(s).
    for (final s in [0.1, 0.5, 0.9]) {
      expect(
        preset.dimFadeOut.curve.transform(1 - s),
        moreOrLessEquals(1 - Curves.easeOutQuint.transform(s)),
      );
    }
    // A preset with one fade plays it back the same way.
    expect(ChromeScrimPreset.ios.dimFadeOut, ChromeScrimPreset.ios.dimFade);
    expect(ChromeScrimPreset.ios.stillFadeOut, ChromeScrimPreset.ios.dimFade);
  });

  testWidgets('the menu card has the popup\'s faint shadow, black in both '
      'themes', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    await h.open();
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(ChromeMenuBody),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final shadows = (box.decoration as BoxDecoration).boxShadow!;
    expect(shadows, PeekCardFrame.menuShadow);
    for (final shadow in shadows) {
      expect(shadow.color.a, lessThan(0.15));
      expect(shadow.blurRadius, lessThanOrEqualTo(3));
    }
    expectChromeText(tester);
  });
}
