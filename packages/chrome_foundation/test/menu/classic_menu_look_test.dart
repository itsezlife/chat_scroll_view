/// The classic popup: the chrome menu's card look, with nested pages and
/// host rows, opened from an anchor or from a rectangle.
///
/// **Seam:** a `ChromeMenuAnchor` (and `ChromeMenu.show`) in the classic
/// look over a real navigator, read through laid-out rects and the rows'
/// callbacks.
library;

import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(400, 800);
const _triggerKey = ValueKey<String>('trigger');

final class _Rig {
  _Rig(this.tester, this.chosen);

  final WidgetTester tester;
  final List<String> chosen;
  static int underlyingTaps = 0;
  static int customCloses = 0;

  static Future<_Rig> pump(
    WidgetTester tester, {
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    AppearMotion motion = const AppearMotion.unfold(),
    bool atBottom = false,
    bool? pinsOnLift,
  }) async {
    tester.view
      ..physicalSize = _screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    underlyingTaps = 0;
    final chosen = <String>[];
    ChromeMenuAction action(String id) => ChromeMenuAction(
      id: id,
      label: 'Row $id',
      onSelected: () => chosen.add(id),
    );
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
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
                  top: atBottom ? null : 30,
                  bottom: atBottom ? 30 : null,
                  right: 6,
                  child: ChromeMenuAnchor(
                    look: ChromeMenuLook.classic(motion: motion),
                    pinsOnLift: pinsOnLift,
                    entries: () => [
                      action('a'),
                      const ChromeMenuEntry.subheader('Group'),
                      ChromeMenuEntry.page(
                        id: 'speed',
                        label: 'Speed',
                        backLabel: 'Back',
                        trailing: const Text('1x'),
                        entries: [
                          ChromeMenuEntry.action(
                            id: 'fast',
                            label: 'Row fast',
                            checked: true,
                            onSelected: () => chosen.add('fast'),
                          ),
                          ChromeMenuEntry.custom(
                            height: 44,
                            builder: (context, menu) => GestureDetector(
                              key: const ValueKey('custom'),
                              onTap: () {
                                customCloses++;
                                menu.close();
                              },
                              child: const Text('Custom'),
                            ),
                          ),
                        ],
                      ),
                      const ChromeMenuEntry.gap(),
                      action('b'),
                    ],
                    child: Builder(
                      builder: (context) => ChromeMenuTrigger(
                        child: GestureDetector(
                          key: _triggerKey,
                          behavior: HitTestBehavior.opaque,
                          onTap: () => ChromeMenuAnchor.of(context).open(),
                          child: const SizedBox(width: 48, height: 48),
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
    return _Rig(tester, chosen);
  }

  Finder row(String id) => find.text('Row $id');

  bool get isOpen => row('a').evaluate().isNotEmpty;

  Future<void> settle() async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> open() async {
    await tester.tap(find.byKey(_triggerKey));
    await settle();
  }

  // Holds the control until the menu opens; the press stays down.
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
  group('the classic look', () {
    testWidgets('a tap opens the card over the control, its top end corner '
        "on the control's; a row runs once and closes it", (tester) async {
      final rig = await _Rig.pump(tester);
      final trigger = tester.getRect(find.byKey(_triggerKey));

      await rig.open();

      expect(rig.isOpen, isTrue);
      expectChromeText(tester, within: find.byType(ChromeMenuRow).first);
      final card = tester.getRect(find.byType(AppearFrameView));
      expect(card.top, closeTo(trigger.top, 0.5));
      expect(card.right, closeTo(trigger.right, 0.5));
      expect(card.width, greaterThanOrEqualTo(196));
      // A row, a subheader, a page row, a gap, a row: the first and the
      // last at the card's edges.
      expect(card.height, closeTo(48 + 34 + 48 + 8 + 48, 0.5));

      await tester.tap(rig.row('a'));
      await tester.tap(rig.row('b'), warnIfMissed: false);
      await rig.settle();

      expect(rig.chosen, ['a']);
      expect(rig.isOpen, isFalse);
    });

    testWidgets('a control at the bottom turns the card up', (tester) async {
      final rig = await _Rig.pump(tester, atBottom: true);
      final trigger = tester.getRect(find.byKey(_triggerKey));

      await rig.open();

      final card = tester.getRect(find.byType(AppearFrameView));
      expect(card.bottom, closeTo(trigger.bottom, 0.5));
    });

    testWidgets('a burst of taps on the control opens one menu', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester);
      final anchor = tester.state<ChromeMenuAnchorState>(
        find.byType(ChromeMenuAnchor),
      );
      for (var i = 0; i < 6; i++) {
        unawaited(anchor.open());
      }
      await rig.settle();

      expect(rig.row('a'), findsOneWidget);
      expect(find.byType(AppearFrameView), findsOneWidget);
    });

    testWidgets('a page row opens its page with a back row; back returns', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester);
      await rig.open();

      expect(find.text('1x'), findsOneWidget);
      await tester.tap(find.text('Speed'));
      await rig.settle();
      expect(find.text('Back'), findsOneWidget);
      expect(rig.row('fast'), findsOneWidget);
      expect(rig.row('a'), findsNothing);

      // The system back closes the page first, then the menu.
      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(rig.row('a'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(rig.isOpen, isFalse);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('the back row returns to the menu', (tester) async {
      final rig = await _Rig.pump(tester);
      await rig.open();
      await tester.tap(find.text('Speed'));
      await rig.settle();

      await tester.tap(find.text('Back'));
      await rig.settle();

      expect(rig.row('a'), findsOneWidget);
    });

    testWidgets('a host row closes the menu through its handle', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester);
      _Rig.customCloses = 0;
      await rig.open();
      await tester.tap(find.text('Speed'));
      await rig.settle();

      await tester.tap(find.byKey(const ValueKey('custom')));
      await rig.settle();

      expect(_Rig.customCloses, 1);
      expect(find.text('Custom'), findsNothing);
    });

    testWidgets('a press outside closes the card and is swallowed', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester);
      await rig.open();

      await tester.tapAt(const Offset(40, 700));
      await rig.settle();

      expect(rig.isOpen, isFalse);
      expect(_Rig.underlyingTaps, 0);
    });

    testWidgets('a held press slides onto a page row and opens it on the '
        'lift', (tester) async {
      final rig = await _Rig.pump(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_triggerKey)),
      );
      await tester.pump(
        ChromeMenuTrigger.holdDuration + const Duration(milliseconds: 10),
      );
      await rig.settle();

      await gesture.moveTo(tester.getCenter(find.text('Speed')));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.row('fast'), findsOneWidget);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('the context popup motion opens and closes the same card', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester, motion: const AppearMotion.zoom());
      await rig.open();
      expect(rig.isOpen, isTrue);

      await tester.tap(rig.row('b'));
      await rig.settle();
      expect(rig.chosen, ['b']);
      expect(rig.isOpen, isFalse);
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

  // The press held on the control, by phase and event. The classic popup
  // does not pin: the press that opened it is the whole visit, and its end
  // closes the menu unless it opened a page.
  //
  // | press | then | outcome |
  // |---|---|---|
  // | held | slide onto a row, lift | that row runs, the menu closes |
  // | held | lift on the control (past the rows) | the menu closes, nothing runs |
  // | held | slide past the rows, lift | the menu closes, nothing runs |
  // | held | slide onto a page row, lift | the page opens, the menu stays |
  // | held, the site pins | lift past the rows | the menu stays open |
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

    testWidgets('a lift on the control closes the menu', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      expect(rig.isOpen, isTrue);
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isFalse);
      expect(rig.chosen, isEmpty);
    });

    testWidgets('a lift past the rows closes the menu', (tester) async {
      final rig = await _Rig.pump(tester);

      final gesture = await rig.hold();
      await gesture.moveTo(tester.getCenter(rig.row('a')));
      await tester.pump();
      await gesture.moveTo(const Offset(40, 700));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isFalse);
      expect(rig.chosen, isEmpty);
      expect(_Rig.underlyingTaps, 0);
    });

    testWidgets('a site that pins keeps the menu open past the rows', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester, pinsOnLift: true);

      final gesture = await rig.hold();
      await gesture.moveTo(const Offset(40, 700));
      await tester.pump();
      await gesture.up();
      await rig.settle();

      expect(rig.isOpen, isTrue);
      expect(rig.chosen, isEmpty);
    });
  });

  group('ChromeMenu.show', () {
    testWidgets('opens at a rectangle; its handle closes it', (tester) async {
      tester.view
        ..physicalSize = _screen
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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

      final handle = ChromeMenu.show(
        context,
        anchor: const Rect.fromLTWH(300, 700, 48, 48),
        look: const ChromeMenuLook.classic(
          placement: ClassicMenuLook.popUp,
          motion: AppearMotion.zoom(),
        ),
        entries: [
          ChromeMenuEntry.action(id: 'x', label: 'Send', onSelected: () {}),
        ],
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final card = tester.getRect(find.byType(AppearFrameView));
      expect(card.bottom, closeTo(700 - 8, 0.5));
      expect(handle.isOpen, isTrue);

      handle.close();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(handle.isOpen, isFalse);
      expect(find.text('Send'), findsNothing);
    });
  });
}
