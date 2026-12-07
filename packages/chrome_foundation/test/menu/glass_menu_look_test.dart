/// The glass menu: a menu that grows out of the glass control it anchors to,
/// opened by a tap or by a press held on the control and slid over the
/// rows.
///
/// **Seam:** a `ChromeMenuAnchor` in the glass look over a real navigator, read through laid-out
/// rects and the rows' callbacks; the finger is a `TestGesture`, because the
/// press that opens the menu also chooses its row.
library;

import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(400, 800);
const _triggerKey = ValueKey<String>('trigger');

final class _Rig {
  _Rig(this.tester, this.chosen, this.opens);

  final WidgetTester tester;
  final List<String> chosen;
  final List<bool> opens;
  static int underlyingTaps = 0;

  static Future<_Rig> pump(
    WidgetTester tester, {
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    ChromeMenuPlacement placement = GlassMenuLook.hangFrom,
  }) async {
    tester.view
      ..physicalSize = _screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    underlyingTaps = 0;
    final chosen = <String>[];
    final opens = <bool>[];
    ChromeMenuAction action(String id, {bool enabled = true}) =>
        ChromeMenuAction(
          id: id,
          label: 'Row $id',
          icon: const Icon(Icons.settings_outlined),
          enabled: enabled,
          onSelected: () => chosen.add(id),
        );
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeMotionScope(
          speed: speed,
          child: MaterialApp(
            home: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => underlyingTaps++,
                  ),
                ),
                Positioned(
                  top: placement == GlassMenuLook.hangFrom ? 30 : null,
                  bottom: placement == GlassMenuLook.standOn ? 30 : null,
                  right: 6,
                  child: ChromeMenuAnchor(
                    look: GlassMenuLook(
                      placement: placement,
                      content: const SizedBox(width: 46, height: 46),
                    ),
                    onOpenChanged: opens.add,
                    entries: () => [
                      action('a'),
                      action('b'),
                      const ChromeMenuEntry.gap(),
                      action('off', enabled: false),
                    ],
                    child: Builder(
                      builder: (context) => ChromeMenuTrigger(
                        child: GestureDetector(
                          key: _triggerKey,
                          behavior: HitTestBehavior.opaque,
                          onTap: () => ChromeMenuAnchor.of(context).open(),
                          child: const SizedBox(width: 46, height: 46),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return _Rig(tester, chosen, opens);
  }

  Finder row(String id) => find.text('Row $id');

  bool get isOpen => row('a').evaluate().isNotEmpty;

  Future<void> settle() async {
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> tapTrigger() async {
    await tester.tap(find.byKey(_triggerKey));
    await settle();
  }

  /// A press held on the trigger past the hold, still down.
  Future<TestGesture> hold() async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_triggerKey)),
    );
    await tester.pump(
      ChromeMenuTrigger.holdDuration + const Duration(milliseconds: 10),
    );
    await settle();
    return gesture;
  }
}

void main() {
  group('GlassMenuMotion', () {
    test('opens past full size and rests on it', () {
      var peak = 0.0;
      for (var t = 0.0; t < GlassMenuMotion.openSeconds; t += 0.005) {
        final f = GlassMenuMotion.openAt(t);
        if (f.width > peak) peak = f.width;
      }
      expect(peak, greaterThan(1));
      expect(peak, lessThan(1.05));
      expect(GlassMenuMotion.openAt(0), (width: 0.0, height: 0.0));
      expect(GlassMenuMotion.openAt(0.71), (width: 1.0, height: 1.0));
    });

    test('closes to the anchor, the width first', () {
      final early = GlassMenuMotion.closeAt(0.1);
      expect(early.width, lessThan(early.height));
      final end = GlassMenuMotion.closeAt(GlassMenuMotion.closeSeconds);
      expect(end.width, 0);
      expect(end.height, 0);
    });

    test('the anchor settles, then rests', () {
      expect(GlassMenuMotion.settleWobble(0), 0);
      expect(GlassMenuMotion.settleWobble(0.04), isNot(0));
      expect(GlassMenuMotion.settleWobble(GlassMenuMotion.settleSeconds), 0);
    });

    test('the rows fade in over the middle of the growth', () {
      expect(GlassMenuMotion.contentOpacity(0.2, opening: true), 0);
      expect(GlassMenuMotion.contentOpacity(0.8, opening: true), 1);
      expect(GlassMenuMotion.contentOpacity(0.45, opening: false), 0);
      expect(GlassMenuMotion.anchorContentOpacity(0.3, opening: true), 0);
    });
  });

  group('the glass look', () {
    testWidgets('a tap opens the rows in the chrome text; a row closes the '
        'menu and runs once', (tester) async {
      final rig = await _Rig.pump(tester);

      await rig.tapTrigger();
      expect(rig.isOpen, isTrue);
      expect(rig.opens, [true]);
      expectChromeText(tester, within: find.byType(ChromeMenuRow).first);

      await tester.tap(rig.row('a'));
      await rig.settle();

      expect(rig.chosen, ['a']);
      expect(rig.isOpen, isFalse);
      expect(rig.opens, [true, false]);
    });

    testWidgets('the menu hangs from the control: top end corner 8 above '
        "the control's, at least 196 wide", (tester) async {
      final rig = await _Rig.pump(tester);
      final trigger = tester.getRect(find.byKey(_triggerKey));

      await rig.tapTrigger();

      final menu = tester.getRect(find.byType(GlassSurface).last);
      expect(menu.right, closeTo(trigger.right, 0.5));
      expect(menu.top, closeTo(trigger.top - 8, 0.5));
      expect(menu.width, greaterThanOrEqualTo(196));
      // 5 above, two rows, a gap, a row, 5 below.
      expect(menu.height, closeTo(5 + 48 * 3 + 8 + 5, 0.5));
    });

    testWidgets('a menu above its control stands on it', (tester) async {
      final rig = await _Rig.pump(tester, placement: GlassMenuLook.standOn);
      final trigger = tester.getRect(find.byKey(_triggerKey));

      await rig.tapTrigger();

      final menu = tester.getRect(find.byType(GlassSurface).last);
      expect(menu.bottom, closeTo(trigger.bottom, 0.5));
      expect(menu.right, lessThanOrEqualTo(_screen.width - 8));
    });

    testWidgets('a burst of opens opens one menu', (tester) async {
      final rig = await _Rig.pump(tester);
      final anchor = tester.state<ChromeMenuAnchorState>(
        find.byType(ChromeMenuAnchor),
      );

      for (var i = 0; i < 5; i++) {
        unawaited(anchor.open());
      }
      await rig.settle();

      expect(rig.row('a'), findsOneWidget);
      expect(rig.opens, [true]);
    });

    testWidgets('a second tap of a double tap on the control closes the menu '
        'and chooses nothing', (tester) async {
      final rig = await _Rig.pump(tester);
      final at = tester.getCenter(find.byKey(_triggerKey));

      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(at);
      await rig.settle();

      expect(rig.isOpen, isFalse);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('a press outside closes the menu and is swallowed', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester);
      await rig.tapTrigger();

      await tester.tapAt(const Offset(40, 700));
      await rig.settle();

      expect(rig.isOpen, isFalse);
      expect(_Rig.underlyingTaps, 0);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('back and Escape close the menu', (tester) async {
      final rig = await _Rig.pump(tester);
      await rig.tapTrigger();

      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(rig.isOpen, isFalse);

      await rig.tapTrigger();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await rig.settle();
      expect(rig.isOpen, isFalse);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('a disabled row is not chosen', (tester) async {
      final rig = await _Rig.pump(tester);
      await rig.tapTrigger();

      await tester.tap(rig.row('off'), warnIfMissed: false);
      await rig.settle();

      expect(rig.chosen, isEmpty);
      expect(rig.isOpen, isTrue);
    });

    testWidgets('opens and closes at once under an instant speed', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester, speed: ChromeMotionSpeed.instant);

      await tester.tap(find.byKey(_triggerKey));
      await tester.pump();
      await tester.pump();
      expect(rig.isOpen, isTrue);

      await tester.tap(rig.row('b'));
      await tester.pump();
      await tester.pump();
      expect(rig.chosen, ['b']);
      expect(rig.isOpen, isFalse);
    });
  });

  // The press held on the control, by phase and event.
  //
  // | press | then | outcome |
  // |---|---|---|
  // | held | slide onto a row, lift | that row runs, the menu closes |
  // | held | lift on the control (past the rows) | the menu stays open, nothing runs |
  // | held | slide past the rows, lift | the menu stays open, nothing runs |
  // | held | slide onto a disabled row, lift | nothing runs, the menu stays |
  // | held | slide onto a row, then off it, lift | nothing runs |
  // | moved past the slop before the hold | — | nothing opens |
  // | lifted before the hold | — | a tap: the menu opens |
  group('the held press', () {
    testWidgets('slides onto a row and chooses it on the lift', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      expect(rig.isOpen, isTrue);
      await gesture.moveTo(tester.getCenter(rig.row('b')));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.chosen, ['b']);
      expect(rig.isOpen, isFalse);
    });

    testWidgets('a lift on the control leaves the menu open', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isTrue);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('a lift past the rows leaves the menu open', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      await gesture.moveTo(const Offset(40, 700));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isTrue);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('a lift on a disabled row chooses nothing', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      await gesture.moveTo(tester.getCenter(rig.row('off')));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.chosen, isEmpty);
      expect(rig.isOpen, isTrue);
    });

    testWidgets('a row slid off before the lift is not chosen', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      await gesture.moveTo(tester.getCenter(rig.row('a')));
      await tester.pump();
      await gesture.moveTo(const Offset(40, 700));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.chosen, isEmpty);
    });

    testWidgets('a drag before the hold opens nothing', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_triggerKey)),
      );
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump(
        ChromeMenuTrigger.holdDuration + const Duration(milliseconds: 50),
      );
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isFalse);
    });

    testWidgets('a lift before the hold is a tap: the menu opens', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_triggerKey)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isTrue);
      expect(rig.chosen, isEmpty);
    });
  });
}
