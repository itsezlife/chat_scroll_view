/// The peek's runtime with the card frame: the root-overlay entry and its
/// text root, the wait for the content, the guards while it opens, the pin,
/// a row chosen, the expand, the back, the metrics, the keyboard, and a
/// burst of presses.
///
/// **Seam:** `PeekSession.show` from a page of a real navigator, with a
/// `PeekController`, driven through its gesture calls (`update`, `end`), the
/// controller's `dismiss`, the system back and taps; read back through the
/// session's listenables and the widgets on screen. 400 x 800 at a device
/// pixel ratio of 1, motion at normal speed.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  late BuildContext context;
  final controller = PeekController();
  final focus = FocusNode();
  final log = <String>[];

  Future<void> pump() async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (c) {
                  context = c;
                  return Column(
                    children: [
                      TextField(focusNode: focus),
                      const Expanded(child: SizedBox.expand()),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  PeekSession<String>? show({
    PeekPolicy policy = PeekPolicy.chatPreview,
    bool menu = true,
    int rows = 2,
  }) => PeekSession.show<String>(
    context,
    source: 'chat',
    policy: policy,
    frame: PeekCardFrame<String>(
      content: (context, source) => Stack(
        children: [
          Center(child: Text('Card $source')),
          // A control of the content that keeps its taps: the page-down.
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
      menu: menu
          ? (source) => [
              for (var i = 0; i < rows; i++)
                ChromeMenuEntry.action(
                  id: 'row$i',
                  label: 'Row $i',
                  onSelected: () => log.add('row$i'),
                ),
              ChromeMenuEntry.page(
                id: 'more',
                label: 'More',
                backLabel: 'Back',
                entries: [
                  ChromeMenuEntry.action(
                    id: 'deep',
                    label: 'Deep',
                    onSelected: () => log.add('deep'),
                  ),
                ],
              ),
            ]
          : null,
    ),
    controller: controller,
    scrim: ChromeScrimPreset.peekCard,
    onClosing: () => log.add('closing'),
    onExpand: (source) => log.add('expand $source'),
  );

  /// Shows a card, makes it ready and plays its open.
  Future<PeekSession<String>> open({bool menu = true}) async {
    final session = show(menu: menu)!;
    session.ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return session;
  }

  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  testWidgets('it stands in the root overlay under the chrome text, its menu '
      'under the card', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();

    expect(find.text('Card chat'), findsOneWidget);
    expect(find.text('Row 0'), findsOneWidget);
    expect(session.phase.value, const PeekPhase.peeking(up: true));
    expect(h.controller.isOpen.value, isTrue);
    expectChromeText(tester);
    // The card spans the window less 8 each side; the menu sits under it at
    // the start edge.
    final card = tester.getRect(find.byType(ClipRRect).first);
    final menu = tester.getRect(find.byType(ChromeMenuBody));
    expect(card.left, moreOrLessEquals(8, epsilon: 0.5));
    expect(card.right, moreOrLessEquals(392, epsilon: 0.5));
    expect(menu.left, moreOrLessEquals(8, epsilon: 0.5));
    expect(menu.top, greaterThan(card.bottom));
  });

  testWidgets('it waits for its content, at most 200 ms', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final session = h.show()!;
    await tester.pump();
    expect(session.phase.value, const PeekPhase.opening(ready: false));
    final card = find.text('Card chat');
    double opacity() => tester
        .widgetList<Opacity>(
          find.ancestor(of: card, matching: find.byType(Opacity)),
        )
        .first
        .opacity;
    expect(opacity(), 0);

    await tester.pump(const Duration(milliseconds: 199));
    expect(session.phase.value, const PeekPhase.opening(ready: false));
    await tester.pump(const Duration(milliseconds: 1));
    expect(session.phase.value, const PeekPhase.opening());
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(session.phase.value, const PeekPhase.peeking(up: true));
  });

  testWidgets('while it opens it refuses back and presses, and remembers '
      'the lift', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final session = h.show()!..ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(h.controller.dismiss(), isTrue, reason: 'the back is taken');
    expect(session.isOpen.value, isTrue, reason: 'but refused');
    await tester.tapAt(const Offset(2, 400));
    expect(session.isOpen.value, isTrue);
    session.end();
    expect(session.phase.value, const PeekPhase.opening(held: false));

    await tester.pump(const Duration(milliseconds: 200));
    expect(session.phase.value, const PeekPhase.pinned(menu: true));
    expect(session.isOpen.value, isTrue);
  });

  testWidgets('a row chosen closes the peek first, then does its work', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();

    var openWhenRun = true;
    h.log.clear();
    session.isOpen.addListener(() => openWhenRun = session.isOpen.value);
    await tester.tap(find.text('Row 1'));
    expect(h.log, ['closing', 'row1']);
    expect(openWhenRun, isFalse);
    await h.settle();
    expect(find.text('Card chat'), findsNothing);
    expect(session.phase.value, const PeekPhase.idle());
    expect(h.controller.isOpen.value, isFalse);
  });

  testWidgets('a held finger cannot choose a row: its lift pins the card', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    expect(
      tester
          .widget<IgnorePointer>(
            find
                .ancestor(
                  of: find.byType(ChromeMenuBody),
                  matching: find.byType(IgnorePointer),
                )
                .first,
          )
          .ignoring,
      isTrue,
    );
    session.end();
    await tester.pump();
    expect(session.phase.value, const PeekPhase.pinned(menu: true));
  });

  testWidgets('a tap on the pinned card expands it and hands it over', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();

    await tester.tap(find.text('Card chat'));
    await tester.pump();
    expect(session.phase.value, const PeekPhase.expanding());
    expect(session.isPreviewing.value, isTrue);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(h.log, contains('expand chat'));
    expect(session.isPreviewing.value, isFalse);
    expect(find.text('Card chat'), findsNothing);
    expect(h.controller.isOpen.value, isFalse, reason: 'none is up');
  });

  testWidgets('a peek cancelled at once leaves the controller with none up', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.cancel();
    await tester.pump();
    expect(h.controller.isOpen.value, isFalse);
    final next = h.show();
    expect(next, isNotNull, reason: 'a next peek opens');
    next?.cancel();
    await tester.pump();
  });

  testWidgets('a long press on the card is no tap: it does not expand', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();

    final press = await tester.startGesture(
      tester.getCenter(find.text('Card chat')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await press.up();
    await tester.pump();
    expect(session.phase.value, const PeekPhase.pinned(menu: true));
  });

  testWidgets('a control that keeps its taps does not expand the card; '
      'a tap beside it still does', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();

    h.log.clear();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Control'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(h.log, ['control', 'control', 'control']);
    expect(session.phase.value, const PeekPhase.pinned(menu: true));

    await tester.tap(find.text('Card chat'));
    await tester.pump();
    expect(session.phase.value, const PeekPhase.expanding());
  });

  testWidgets('outside a peek a control that keeps its taps is just itself', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: PeekKeepsTap(
            child: GestureDetector(
              onTap: () => taps++,
              child: const ColoredBox(
                color: Color(0xFF000000),
                child: SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(400, 300));
    expect(taps, 1);
  });

  testWidgets('back steps a page of the menu back, then closes the peek', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Deep'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Deep'), findsNothing);
    expect(session.isOpen.value, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(session.isOpen.value, isFalse);
    await h.settle();
    expect(find.text('Card chat'), findsNothing);
  });

  testWidgets('a press outside closes it', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();

    await tester.tapAt(const Offset(2, 400));
    await tester.pump();
    expect(session.isOpen.value, isFalse);
    await h.settle();
    expect(find.text('Card chat'), findsNothing);
  });

  testWidgets('a rotation closes it', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();

    tester.view.physicalSize = const Size(800, 400);
    await tester.pump();
    await tester.pump();
    expect(session.isOpen.value, isFalse);
    await h.settle();
    expect(find.text('Card chat'), findsNothing);
  });

  testWidgets('it closes the keyboard and gives none back', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    h.focus.requestFocus();
    await tester.pump();
    expect(h.focus.hasFocus, isTrue);

    final session = await h.open();
    expect(h.focus.hasFocus, isFalse);
    session.close();
    await h.settle();
    expect(h.focus.hasFocus, isFalse);
  });

  testWidgets('a burst of presses opens one peek', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final sessions = [for (var i = 0; i < 5; i++) h.show()];
    await tester.pump();
    expect(sessions.first, isNotNull);
    expect(sessions.skip(1), everyElement(isNull));
    sessions.first!.ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Card chat'), findsOneWidget);

    // A press while it is up is refused too, and so is one while it goes.
    expect(h.show(), isNull);
    sessions.first!.close();
    await tester.pump();
    expect(h.show(), isNull);
    await h.settle();
    final next = h.show();
    expect(next, isNotNull, reason: 'once it is gone, a new one opens');
    next!.cancel();
  });

  testWidgets('a passive card follows a pull, clamped, and expands at 60', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final session = PeekSession.show<String>(
      h.context,
      source: 'chat',
      policy: PeekPolicy.chatPreviewPassive,
      frame: PeekCardFrame<String>(
        content: (context, source) => Text('Card $source'),
      ),
      controller: h.controller,
      scrim: ChromeScrimPreset.peekCard,
      origin: const Offset(30, 400),
      onExpand: (source) => h.log.add('expand $source'),
    )!..ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final rest = tester.getRect(find.text('Card chat')).top;

    session
      ..update(const Offset(30, 400))
      ..update(const Offset(30, 370));
    await tester.pump();
    expect(
      tester.getRect(find.text('Card chat')).top,
      moreOrLessEquals(rest - 30),
    );
    session.update(const Offset(30, 330));
    await tester.pump();
    expect(session.phase.value, const PeekPhase.expanding());
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(h.log, ['expand chat']);
  });

  testWidgets('it is felt once as it opens; a held lift is not felt', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add('$call');
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final h = _Harness(tester);
    await h.pump();
    final session = await h.open();
    session.end();
    await tester.pump();
    expect(calls, hasLength(1));
  });
}
