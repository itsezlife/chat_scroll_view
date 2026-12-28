import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// The chat list's gestures: the row's hold, pinned chats moved by hand,
/// one row pressed at a time, the back, and the selected check's motion.
void main() {
  // Three pinned chats and two more, over in-memory commands.
  List<ChatSummary> chats() => [
    chat(1, pinned: 0),
    chat(2, pinned: 1, ago: 2),
    chat(3, pinned: 2, ago: 3),
    chat(4, ago: 4),
    chat(5, ago: 5),
  ];

  Future<(FakeChatListCommands, ChatListController, OpenLog)> pump(
    WidgetTester tester, {
    OpenLog? log,
  }) async {
    final commands = FakeChatListCommands(chats());
    final opens = log ?? OpenLog();
    final controller = ChatListController(
      onOpen: opens.open,
      onReorderPinned: commands.reorderPinned,
    );
    addTearDown(() {
      controller.dispose();
      commands.data.dispose();
    });
    await tester.pumpWidget(
      chatListHost(
        ChatListView(
          dataSource: commands.data,
          controller: controller,
          now: () => chatListNow,
        ),
      ),
    );
    await tester.pump();
    return (commands, controller, opens);
  }

  List<String> feel(WidgetTester tester) {
    final felt = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method.startsWith('HapticFeedback.')) felt.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return felt;
  }

  List<CachedChatId> shownOrder(ChatListDataSource data) => [
    for (final summary in data.chats) summary.chat,
  ];

  double extentOf(WidgetTester tester) =>
      tester.getSize(find.byKey(ValueKey<Object>(chatId(1)))).height;

  // Selects chat [n] by a long press, and lets the check settle.
  Future<void> select(WidgetTester tester, int n) async {
    await tester.longPress(find.text('Chat $n'));
    await tester.pumpAndSettle();
  }

  group('the row hold', () {
    testWidgets('a long press takes 500 ms: a press of 450 selects nothing', (
      tester,
    ) async {
      final (_, controller, _) = await pump(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Chat 4')),
      );
      await tester.pump(const Duration(milliseconds: 450));
      expect(controller.selecting, isFalse);
      await tester.pump(const Duration(milliseconds: 60));
      expect(controller.selected, {chatId(4)});
      await gesture.up();
    });
  });

  group('moving pinned chats', () {
    testWidgets('while selecting, each pinned row shows its handle, faded '
        'in over 170 ms; the end of the selection fades it out', (
      tester,
    ) async {
      final (_, controller, _) = await pump(tester);
      final handles = find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.reorder,
      );
      expect(handles, findsNothing);
      await tester.longPress(find.text('Chat 4'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 85));
      expect(handles, findsNWidgets(3));
      double opacityOf(Finder handle) => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: handle, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      expect(opacityOf(handles.first), moreOrLessEquals(0.5, epsilon: 0.1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacityOf(handles.first), 1);
      for (final n in [1, 2, 3]) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey<Object>(chatId(n))),
            matching: handles,
          ),
          findsOneWidget,
        );
      }
      // The handle stands 14 from the end edge; the preview under it fades
      // out through its own alpha (no band of the row's colour over it, so
      // the press feedback shows through).
      final row = find.byKey(ValueKey<Object>(chatId(1)));
      expect(
        tester.getTopRight(row).dx - tester.getTopRight(handles.first).dx,
        14,
      );
      expect(
        find.descendant(of: row, matching: find.byType(ShaderMask)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey<Object>(chatId(4))),
          matching: find.byType(ShaderMask),
        ),
        findsNothing,
        reason: 'an unpinned row has no handle and no fade',
      );
      controller.clearSelection();
      await tester.pumpAndSettle();
      expect(handles, findsNothing);
    });

    testWidgets('only a pinned row lifts, and only while selecting; felt '
        'once', (tester) async {
      final felt = feel(tester);
      final (_, controller, _) = await pump(tester);
      // Not selecting: a pinned row's long press selects it.
      await select(tester, 1);
      expect(controller.selected, {chatId(1)});
      expect(controller.reorder, isNull);
      felt.clear();

      // An unpinned row's long press flips it, lifting nothing.
      await select(tester, 4);
      expect(controller.selected, {chatId(1), chatId(4)});
      expect(controller.reorder, isNull);

      felt.clear();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Chat 2')),
      );
      await tester.pump(PeekTiming.rowHold);
      await tester.pump();
      expect(controller.reorder?.chat, chatId(2));
      expect(felt, ['HapticFeedback.vibrate']);
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
      expect(felt, hasLength(1), reason: 'felt once');
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a drop reorders: the order shown at once and written', (
      tester,
    ) async {
      final (commands, controller, _) = await pump(tester);
      await select(tester, 4);
      final extent = extentOf(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Chat 1')),
      );
      await tester.pump(PeekTiming.rowHold);
      await tester.pump();
      expect(controller.reorder?.chat, chatId(1));
      // Down past the next two rows' middles.
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(Offset(0, extent / 2));
        await tester.pump();
      }
      expect(controller.reorder?.order, [chatId(2), chatId(3), chatId(1)]);
      // Past the pinned block it stays the last pinned chat.
      await gesture.moveBy(Offset(0, extent * 2));
      await tester.pump();
      expect(controller.reorder?.order, [chatId(2), chatId(3), chatId(1)]);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.reorder, isNull);
      expect(shownOrder(commands.data).take(3), [
        chatId(2),
        chatId(3),
        chatId(1),
      ]);
      expect(commands.orders, hasLength(1));
      expect(controller.selecting, isTrue, reason: 'the selection stays');
    });

    testWidgets('a dropped row glides into its slot over 250 ms, slow at '
        'both ends', (tester) async {
      final (_, controller, _) = await pump(tester);
      await select(tester, 4);
      final extent = extentOf(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Chat 1')),
      );
      await tester.pump(PeekTiming.rowHold);
      await tester.pump();
      // Down a row and a half: its middle past the third slot's top, so it
      // takes the third slot and is dropped half a row above it.
      for (var i = 0; i < 3; i++) {
        await gesture.moveBy(Offset(0, extent / 2));
        await tester.pump();
      }
      final lifted = find.ancestor(
        of: find.text('Chat 1'),
        matching: find.byType(PhysicalModel),
      );
      final slotTop = tester
          .getTopLeft(find.byKey(ValueKey<Object>(chatId(1))))
          .dy;
      final droppedTop = tester.getTopLeft(lifted).dy;
      expect(droppedTop - slotTop, moreOrLessEquals(-extent / 2, epsilon: 1));
      await gesture.up();
      await tester.pump();
      expect(controller.reorder, isNull);
      await tester.pump(const Duration(milliseconds: 125));
      // Halfway in time, halfway in place (the curve is symmetric).
      expect(
        tester.getTopLeft(lifted).dy - slotTop,
        moreOrLessEquals(-extent / 4, epsilon: 1),
      );
      await tester.pump(const Duration(milliseconds: 130));
      expect(lifted, findsNothing, reason: 'the slot shows the row again');
    });

    testWidgets('a cancelled lift restores the order; nothing is written', (
      tester,
    ) async {
      final (commands, controller, _) = await pump(tester);
      await select(tester, 4);
      final extent = extentOf(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Chat 3')),
      );
      await tester.pump(PeekTiming.rowHold);
      await tester.pump();
      await gesture.moveBy(Offset(0, -extent * 2));
      await tester.pump();
      expect(controller.reorder?.order, [chatId(3), chatId(1), chatId(2)]);
      controller.cancelLift();
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(shownOrder(commands.data).take(3), [
        chatId(1),
        chatId(2),
        chatId(3),
      ]);
      expect(commands.orders, isEmpty);
    });

    testWidgets('a second lift while one is lifted is refused', (tester) async {
      final (_, controller, _) = await pump(tester);
      await select(tester, 4);
      final first = await tester.startGesture(
        tester.getCenter(find.text('Chat 1')),
      );
      await tester.pump(PeekTiming.rowHold);
      await tester.pump();
      expect(controller.lift(chatId(2), [chatId(1), chatId(2)]), isFalse);
      expect(controller.reorder?.chat, chatId(1));
      await first.up();
      await tester.pumpAndSettle();
    });
  });

  group('one row at a time', () {
    testWidgets('two fingers tapping two rows at once open one chat', (
      tester,
    ) async {
      final (_, _, log) = await pump(tester);
      final a = await tester.startGesture(
        tester.getCenter(find.text('Chat 4')),
      );
      final b = await tester.startGesture(
        tester.getCenter(find.text('Chat 5')),
        pointer: 7,
      );
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      expect(log.opened, [chatId(4)]);
    });

    testWidgets('two long presses at once select only the first row', (
      tester,
    ) async {
      final (_, controller, _) = await pump(tester);
      final a = await tester.startGesture(
        tester.getCenter(find.text('Chat 4')),
      );
      final b = await tester.startGesture(
        tester.getCenter(find.text('Chat 5')),
        pointer: 7,
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(controller.selected, {chatId(4)});
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      expect(controller.selected, {chatId(4)});
    });

    testWidgets('a tap while the rows slide to a new order presses nothing', (
      tester,
    ) async {
      final (commands, _, log) = await pump(tester);
      // A new message moves chat 5 above chat 4.
      commands.serverChats = [...chats().take(4), chat(5, ago: 0)];
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Chat 5'));
      await tester.pump();
      expect(log.opened, isEmpty, reason: 'the rows slide');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat 5'));
      await tester.pump();
      expect(log.opened, [chatId(5)]);
    });
  });

  group('back', () {
    testWidgets('a back with chats selected ends the selection, the page '
        'stays; with none it leaves', (tester) async {
      final (_, controller, _) = await pump(tester);
      await select(tester, 4);
      final popped = await tester.binding.handlePopRoute();
      await tester.pump();
      expect(popped, isTrue, reason: 'the list took the back');
      expect(controller.selecting, isFalse);
      expect(find.byType(ChatListView), findsOneWidget);
    });

    testWidgets('a menu over the selecting list takes the back alone; two in '
        'a row close it, then end the selection', (tester) async {
      final (_, controller, _) = await pump(tester);
      await select(tester, 4);
      ChromeMenuHandle open() => ChromeMenu.show(
        tester.element(find.byType(ChatListView)),
        anchor: const Rect.fromLTWH(300, 20, 48, 48),
        look: const ClassicMenuLook(),
        entries: [
          ChromeMenuEntry.action(id: 'a', label: 'Row', onSelected: () {}),
        ],
      );

      final first = open();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(first.isOpen, isFalse);
      expect(controller.selected, {chatId(4)});

      open();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      expect(controller.selecting, isTrue, reason: 'never both on the first');
      await tester.binding.handlePopRoute();
      expect(controller.selecting, isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Row'), findsNothing);
    });

    // What the platform is told: the app takes the back while chats are
    // selected and gives it back once the selection ends; a back button's
    // gesture (a press of the navigation bar's back, edge 2 and no touch)
    // ends the selection without leaving the app.
    testWidgets('the platform hears the list take the back while selecting, '
        'and a back button\'s gesture ends the selection without leaving', (
      tester,
    ) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final told = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method.startsWith('SystemNavigator.')) {
            told.add('${call.method}(${call.arguments ?? ''})');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      Future<void> gesture(String method, [Object? arguments]) =>
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            SystemChannels.backGesture.name,
            SystemChannels.backGesture.codec.encodeMethodCall(
              MethodCall(method, arguments),
            ),
            (_) {},
          );

      final (_, controller, _) = await pump(tester);
      await tester.pumpAndSettle();
      told.clear();
      await select(tester, 4);
      expect(told, ['SystemNavigator.setFrameworkHandlesBack(true)']);
      told.clear();

      await gesture('startBackGesture', {
        'touchOffset': null,
        'progress': 0.0,
        'swipeEdge': 2,
      });
      await gesture('commitBackGesture');
      await tester.pumpAndSettle();
      expect(controller.selecting, isFalse);
      expect(told, ['SystemNavigator.setFrameworkHandlesBack(false)']);
    });
  });

  group('the selected check', () {
    double progressOf(WidgetTester tester, int n) {
      final paint = tester.widget<CustomPaint>(
        find
            .descendant(
              of: find.descendant(
                of: find.byKey(ValueKey<Object>(chatId(n))),
                matching: find.byType(ChatListSelectedCheck),
              ),
              matching: find.byType(CustomPaint),
            )
            .last,
      );
      // ignore: avoid_dynamic_calls
      return ((paint.painter! as dynamic).progress as Animation<double>).value;
    }

    testWidgets('fills and ticks over 200 ms, and goes back the same way', (
      tester,
    ) async {
      final (_, controller, _) = await pump(tester);
      controller.toggle(chatId(4));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = progressOf(tester, 4);
      expect(mid, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 110));
      expect(progressOf(tester, 4), 1);

      controller.toggle(chatId(4));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        progressOf(tester, 4),
        inExclusiveRange(0, 1),
        reason: 'unselected, the check animates out, not at once',
      );
      await tester.pump(const Duration(milliseconds: 110));
      expect(progressOf(tester, 4), 0);
    });

    test('the tick is one stroke through its corner', () {
      final glyph = ChatListSelectedCheck.tickAt(1, const Offset(12, 12));
      expect(glyph, isA<ChromeStrokeGlyph$Polylines>());
      final strokes = (glyph as ChromeStrokeGlyph$Polylines).strokes;
      expect(strokes, hasLength(1));
      expect(strokes.single, hasLength(3));
      expect(strokes.single[1], const Offset(10.5, 16));
    });
  });

  testWidgets('row marks are stock icons, never hand-drawn strokes', (
    tester,
  ) async {
    await pump(tester);
    for (final paint in tester.widgetList<CustomPaint>(
      find.descendant(
        of: find.byType(ChatListView),
        matching: find.byType(CustomPaint),
      ),
    )) {
      expect(
        '${paint.painter.runtimeType}',
        isNot(contains('Mark')),
        reason: 'a mark is a ChromeIcon',
      );
    }
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.pinned,
      ),
      findsNWidgets(3),
    );
  });
}
