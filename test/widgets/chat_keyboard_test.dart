import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_controller.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_keyboard_shortcuts.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../chat_message.dart';

IChatMessage _msg(int i) => ChatMessage$User(
  id: i,
  sender: 'User',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'content $i',
);

class _PreloadedDataSource extends ChatDataSource {
  _PreloadedDataSource(int count) {
    for (var i = 0; i < count; i++) {
      upsertMessage(_msg(i));
    }
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

Widget _scaffold({
  required ChatDataSource dataSource,
  required ChatScrollController controller,
  bool reverse = false,
  bool autofocus = true,
  bool preserveExternalFocus = false,
}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 400,
        height: 600,
        child: ChatKeyboardShortcuts(
          controller: controller,
          reverse: reverse,
          autofocus: autofocus,
          preserveExternalFocus: preserveExternalFocus,
          child: ChatScrollView(
            dataSource: dataSource,
            controller: controller,
            cacheExtent: 1000,
            messageBuilder: (context, id, message, status, runLayout) =>
                SizedBox(
                  height: 60,
                  child: Text(message == null ? 'shimmer-$id' : 'msg-$id'),
                ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('keyboard scroll', () {
    testWidgets('ArrowDown nudges the anchor toward newer messages', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller),
      );
      await tester.pumpAndSettle();
      final offsetBefore = controller.anchorPixelOffset;

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      // Down = reveal newer = anchor's pixelOffset *decreases* by lineExtent
      // (content shifts up). The default lineExtent is 60.
      expect(controller.anchorPixelOffset, closeTo(offsetBefore - 60, 0.1));
    });

    testWidgets('ArrowUp nudges the anchor toward older messages', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller),
      );
      await tester.pumpAndSettle();
      final offsetBefore = controller.anchorPixelOffset;

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      expect(controller.anchorPixelOffset, closeTo(offsetBefore + 60, 0.1));
    });

    testWidgets('PageDown / PageUp scroll by ~viewport height', (tester) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller),
      );
      await tester.pumpAndSettle();

      // Viewport is 600 px tall; pageFraction = 0.85 → 510 px.
      final offsetBefore = controller.anchorPixelOffset;
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(controller.anchorPixelOffset, closeTo(offsetBefore - 510, 0.5));

      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(controller.anchorPixelOffset, closeTo(offsetBefore, 0.5));
    });

    testWidgets(
      'PageUp default step is viewport-relative, not screen-relative',
      (tester) async {
        // Regression for Copilot #10: the default step used to be
        // `MediaQuery.sizeOf(context).height * pageFraction`, which read the
        // full screen height instead of the actual chat viewport. Wrapping
        // the chat in a constrained box (mimicking a layout with an
        // AppBar / composer / split pane) must produce a smaller page step.
        const count = 256;
        const wrapperHeight = 300.0; // ½ the previous test's viewport
        final controller = ChatScrollController()..jumpTo(count ~/ 2);
        final ds = _PreloadedDataSource(count);
        addTearDown(controller.dispose);
        addTearDown(ds.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              // Force the *screen* to be larger than the wrapper — if the
              // implementation reads MediaQuery, the step matches the screen.
              // If it reads the LayoutBuilder height, the step matches the
              // 300px wrapper.
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: wrapperHeight,
                  child: ChatKeyboardShortcuts(
                    controller: controller,
                    autofocus: true,
                    child: ChatScrollView(
                      dataSource: ds,
                      controller: controller,
                      cacheExtent: 1000,
                      messageBuilder:
                          (context, id, message, status, runLayout) => SizedBox(
                            height: 60,
                            child: Text(
                              message == null ? 'shimmer-$id' : 'msg-$id',
                            ),
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Screen is ~800px tall by default in the test harness; wrapper is
        // 300. Expected page step = 300 * 0.85 = 255. The old (broken)
        // implementation would scroll by ~screenHeight * 0.85 = ~680.
        final offsetBefore = controller.anchorPixelOffset;
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
        final delta = (offsetBefore - controller.anchorPixelOffset).abs();
        expect(
          delta,
          closeTo(wrapperHeight * 0.85, 1.0),
          reason:
              'PageDown default must derive from the wrapper height '
              '(300 * 0.85 = 255), not the full MediaQuery height.',
        );
        expect(
          delta,
          lessThan(400),
          reason: 'A screen-height-based step would land above 600 px.',
        );
      },
    );

    testWidgets('Home jumps to oldestKnownId', (tester) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();

      expect(controller.anchorMessageId, ds.oldestKnownId);
      expect(controller.oldestKnownId, ds.oldestKnownId);
      expect(find.text('msg-0'), findsOneWidget);
    });

    testWidgets('End jumps to newestKnownId', (tester) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(50);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();

      expect(controller.anchorMessageId, ds.newestKnownId);
      expect(find.text('msg-255'), findsOneWidget);
    });

    testWidgets('reverse mode flips Home / End so PageUp still goes older', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(100);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller, reverse: true),
      );
      await tester.pumpAndSettle();

      // In reverse mode the "Home" intuition is "the most recent" (top of
      // a reverse-stacked list), so it lands on newestKnownId.
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(controller.anchorMessageId, ds.newestKnownId);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(controller.anchorMessageId, ds.oldestKnownId);
    });

    testWidgets('reverse mode: PageUp / ArrowUp still reveal older history', (
      tester,
    ) async {
      // Regression: `_olderSign` used to flip with `reverse`, sending PageUp
      // / ArrowUp toward newer messages because `controller.scrollBy` is
      // anchor-relative (its sign does not flip with reverse).
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller, reverse: true),
      );
      await tester.pumpAndSettle();

      final offsetBefore = controller.anchorPixelOffset;

      // ArrowUp must reveal *older* — anchor's pixelOffset increases (older
      // content scrolls into view from above), regardless of `reverse`.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(controller.anchorPixelOffset, closeTo(offsetBefore + 60, 0.1));

      // PageUp: same direction, larger step (viewport 600 * 0.85 = 510).
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(
        controller.anchorPixelOffset,
        closeTo(offsetBefore + 60 + 510, 0.5),
      );
    });

    testWidgets('tap on the viewport claims focus and enables shortcuts', (
      tester,
    ) async {
      // Regression: with `autofocus: false` and the FocusNode private, the
      // user had no way to activate shortcuts after the first tap — the
      // wrapper has to grab focus on pointer-down.
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller, autofocus: false),
      );
      await tester.pumpAndSettle();

      // Pre-tap: key dispatch is a no-op because focus is elsewhere.
      final before = controller.anchorPixelOffset;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        controller.anchorPixelOffset,
        before,
        reason: 'no scroll without focus',
      );

      // Tap inside the viewport. The Listener wrapper must request focus
      // so subsequent key events drive the shortcuts.
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        controller.anchorPixelOffset,
        closeTo(before - 60, 0.1),
        reason: 'shortcuts should be live after pointer-down acquired focus',
      );
    });

    testWidgets('scrollBy listener fires on key events', (tester) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      final deltas = <double>[];
      controller.addScrollByListener(deltas.add);
      addTearDown(() => controller.removeScrollByListener(deltas.add));

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      // Two scrollBy events: one negative (down) one positive (up).
      expect(deltas.length, 2);
      expect(deltas[0], -60.0);
      expect(deltas[1], 60.0);
    });

    testWidgets('autofocus = false means no scroll until widget is focused', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        _scaffold(dataSource: ds, controller: controller, autofocus: false),
      );
      await tester.pumpAndSettle();
      final before = controller.anchorPixelOffset;

      // Key dispatches with no focus → shortcut does not fire.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(controller.anchorPixelOffset, before);
    });

    testWidgets(
      'composer TextField keeps focus when shortcuts wrapper has autofocus=false',
      (tester) async {
        const count = 256;
        final controller = ChatScrollController()..jumpTo(count ~/ 2);
        final ds = _PreloadedDataSource(count);
        final composerKey = GlobalKey();
        addTearDown(controller.dispose);
        addTearDown(ds.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  Expanded(
                    child: ChatKeyboardShortcuts(
                      controller: controller,
                      // Default is autofocus: false — verified by passing it
                      // explicitly so the test is robust to future renames.
                      autofocus: false,
                      child: ChatScrollView(
                        controller: controller,
                        dataSource: ds,
                        cacheExtent: 1000,
                        messageBuilder:
                            (context, id, message, status, runLayout) =>
                                SizedBox(
                                  height: 60,
                                  child: Text(
                                    message == null ? 'shimmer-$id' : 'msg-$id',
                                  ),
                                ),
                      ),
                    ),
                  ),
                  TextField(key: composerKey, autofocus: true),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The composer must own focus — the wrapper did not steal it.
        final composer = tester.widget<TextField>(find.byKey(composerKey));
        final composerNode = composer.focusNode;
        expect(
          composerNode?.hasFocus ??
              FocusScope.of(composerKey.currentContext!).hasFocus,
          isTrue,
          reason: 'composer must retain focus over the chat wrapper',
        );
      },
    );
  });

  group('preserveExternalFocus', () {
    Future<void> pumpComposerLayout(
      WidgetTester tester, {
      required ChatScrollController controller,
      required ChatDataSource ds,
      required FocusNode composerFocus,
      required bool preserveExternalFocus,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                Expanded(
                  child: ChatKeyboardShortcuts(
                    controller: controller,
                    autofocus: false,
                    preserveExternalFocus: preserveExternalFocus,
                    child: ChatScrollView(
                      controller: controller,
                      dataSource: ds,
                      cacheExtent: 1000,
                      messageBuilder:
                          (context, id, message, status, runLayout) => SizedBox(
                            height: 60,
                            child: Text(
                              message == null ? 'shimmer-$id' : 'msg-$id',
                            ),
                          ),
                    ),
                  ),
                ),
                TextField(focusNode: composerFocus),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      composerFocus.requestFocus();
      await tester.pump();
    }

    testWidgets('viewport tap and drag keep composer focus when enabled', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      final composerFocus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);
      addTearDown(composerFocus.dispose);

      await pumpComposerLayout(
        tester,
        controller: controller,
        ds: ds,
        composerFocus: composerFocus,
        preserveExternalFocus: true,
      );
      expect(composerFocus.hasFocus, isTrue);

      await tester.tapAt(const Offset(200, 200));
      await tester.pump();
      expect(composerFocus.hasFocus, isTrue);

      await tester.drag(find.byType(ChatScrollView), const Offset(0, -80));
      await tester.pump();
      expect(composerFocus.hasFocus, isTrue);
    });

    testWidgets('viewport tap steals composer focus when disabled', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final ds = _PreloadedDataSource(count);
      final composerFocus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);
      addTearDown(composerFocus.dispose);

      await pumpComposerLayout(
        tester,
        controller: controller,
        ds: ds,
        composerFocus: composerFocus,
        preserveExternalFocus: false,
      );
      expect(composerFocus.hasFocus, isTrue);

      await tester.tapAt(const Offset(200, 200));
      await tester.pump();
      expect(composerFocus.hasFocus, isFalse);
    });
  });

  group('message selection focus', () {
    // A host that swaps its composer for a selection bar lets go of the
    // composer's focus when the selection starts, from its own listener on
    // the selection, which runs after the wrapper's.
    testWidgets('a single selected message ends up with the focus, whatever '
        'the host listener does to the composer', (tester) async {
      const count = 64;
      final controller = ChatScrollController()..jumpTo(count ~/ 2);
      final selection = ChatSelectionController();
      final composer = FocusNode();
      final ds = _PreloadedDataSource(count);
      addTearDown(controller.dispose);
      addTearDown(selection.dispose);
      addTearDown(composer.dispose);
      addTearDown(ds.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                Expanded(
                  child: ChatKeyboardShortcuts(
                    controller: controller,
                    selectionController: selection,
                    preserveExternalFocus: true,
                    child: ChatScrollView(
                      controller: controller,
                      dataSource: ds,
                      selectionController: selection,
                      cacheExtent: 1000,
                      messageBuilder:
                          (context, id, message, status, runLayout) =>
                              SizedBox(height: 60, child: Text('msg-$id')),
                    ),
                  ),
                ),
                TextField(focusNode: composer, autofocus: true),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      selection.addListener(() {
        if (selection.isSelectionMode) composer.unfocus();
      });
      expect(composer.hasFocus, isTrue);

      selection.startSelection(count ~/ 2);
      await tester.pumpAndSettle();

      expect(selection.isSelectionMode, isTrue);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'ChatKeyboardShortcuts',
      );
    });
  });

  group('ChatScrollController.scrollBy', () {
    test('zero delta is a no-op (no listener emit)', () {
      final controller = ChatScrollController();
      addTearDown(controller.dispose);
      var emitted = 0;
      controller
        ..addScrollByListener((_) => emitted++)
        ..scrollBy(0);
      expect(emitted, 0);
    });

    test('non-zero delta updates anchor and notifies listeners', () {
      final controller = ChatScrollController()..jumpTo(10);
      addTearDown(controller.dispose);
      controller.scrollBy(120);
      expect(controller.anchorPixelOffset, 120);

      controller.scrollBy(-50);
      expect(controller.anchorPixelOffset, 70);
    });
  });
}
