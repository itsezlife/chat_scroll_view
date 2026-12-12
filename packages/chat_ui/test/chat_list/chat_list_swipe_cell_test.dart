import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// A row swiped aside in the list: follow, commit past 0.45 of the width
/// or by a fling, spring back or fly out, the threshold felt, what shows
/// under the row, the guards, right to left, and a burst.
void main() {
  // The list is 400 wide: the threshold is at 180.
  List<ChatSummary> chats() => [
    chat(1, pinned: 0),
    chat(2, ago: 2, unread: 3),
    chat(3, ago: 3),
    chat(4, ago: 4),
  ];

  Future<(FakeChatListCommands, ChatListController, List<ChatListSwipeState>)>
  pump(
    WidgetTester tester, {
    ChatSwipeAction? action,
    ChatListSwipePolicy? policy = ChatListSwipePolicy.$Android,
    TextDirection direction = TextDirection.ltr,
    bool archiveOnCommit = true,
  }) async {
    final commands = FakeChatListCommands(chats());
    final commits = <ChatListSwipeState>[];
    final controller = ChatListController(
      swipeAction: action,
      onSwipe: (swipe) {
        commits.add(swipe);
        final chat = swipe.chat;
        if (chat == null) return;
        switch (swipe.offer.form) {
          case ChatSwipeForm.archive when archiveOnCommit:
            commands.setArchived([chat], archived: true);
          case ChatSwipeForm.pin || ChatSwipeForm.unpin:
            commands.setPinned([
              chat,
            ], pinned: swipe.offer.form == ChatSwipeForm.pin);
          default:
            break;
        }
      },
    );
    addTearDown(() {
      controller.dispose();
      commands.data.dispose();
    });
    await tester.pumpWidget(
      chatListHost(
        Directionality(
          textDirection: direction,
          child: ChatListView(
            dataSource: commands.data,
            controller: controller,
            now: () => chatListNow,
            swipePolicy: policy,
          ),
        ),
      ),
    );
    await tester.pump();
    return (commands, controller, commits);
  }

  List<String> feel(WidgetTester tester) {
    final felt = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method.startsWith('HapticFeedback.')) {
          felt.add('${call.arguments}');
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
    return felt;
  }

  Finder row(int n) => find.byKey(ValueKey<Object>(chatId(n)));

  // Where chat [n]'s row's cell is drawn, from the row's left.
  double cellLeft(WidgetTester tester, int n) =>
      tester.getTopLeft(find.byType(ChatListRowCell).at(n - 1)).dx -
      tester.getTopLeft(row(n)).dx;

  // A finger down on chat [n]'s title, moved by [by] in steps.
  Future<TestGesture> swipe(WidgetTester tester, int n, double by) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Chat $n')),
    );
    final step = by / 10;
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(step, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    return gesture;
  }

  testWidgets('the row follows the finger; under it the action, its glyph '
      'and words', (tester) async {
    await pump(tester);
    final gesture = await swipe(tester, 3, -120);
    expect(cellLeft(tester, 3), -120);
    expect(find.text('Archive'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.archive,
      ),
      findsOneWidget,
    );
    // The glyph's box is centred 43 from the end edge.
    final glyph = tester.getCenter(
      find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.archive,
      ),
    );
    expect(glyph.dx, closeTo(400 - 43, 0.5));
    expectChromeText(tester, within: find.byType(ChatListSwipeCell).at(2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(cellLeft(tester, 3), 0);
    expect(find.text('Archive'), findsNothing);
  });

  testWidgets('short of the threshold: back to rest, nothing runs', (
    tester,
  ) async {
    final (_, controller, commits) = await pump(tester);
    final gesture = await swipe(tester, 3, -170);
    expect(controller.swiping, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
    expect(controller.swipe, isNull);
    expect(cellLeft(tester, 3), 0);
  });

  testWidgets('each crossing of the threshold is felt', (tester) async {
    final felt = feel(tester);
    await pump(tester);
    final gesture = await swipe(tester, 3, -200);
    expect(felt, ['HapticFeedbackType.mediumImpact']);
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(felt, hasLength(2));
    await gesture.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(felt, hasLength(3));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('archive flies the row out, runs when out, and the rows '
      'below rise into its slot', (tester) async {
    final (commands, controller, commits) = await pump(tester);
    final below = tester.getTopLeft(row(4)).dy;
    final slot = tester.getTopLeft(row(3)).dy;
    final gesture = await swipe(tester, 3, -200);
    await gesture.up();
    await tester.pump();
    // Still flying: nothing ran yet.
    await tester.pump(const Duration(milliseconds: 60));
    expect(commits, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(commits.single.offer.form, ChatSwipeForm.archive);
    expect(commits.single.chat, chatId(3));
    expect(commands.data.chatOf(chatId(3))?.folder, ChatFolder.archive);
    // The row is gone; the rows below rise, and nothing is drawn where it
    // was.
    await tester.pump(const Duration(milliseconds: 90));
    expect(find.text('Chat 3'), findsNothing);
    final rising = tester
        .getTopLeft(
          find.descendant(of: row(4), matching: find.byType(ChatListRowCell)),
        )
        .dy;
    expect(rising, lessThan(below));
    expect(rising, greaterThan(slot));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(row(4)).dy, slot);
    expect(controller.swipe, isNull);
  });

  testWidgets('a fly-out whose action leaves the chat listed comes back', (
    tester,
  ) async {
    final (_, controller, commits) = await pump(tester, archiveOnCommit: false);
    final gesture = await swipe(tester, 3, -200);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(commits, hasLength(1));
    expect(cellLeft(tester, 3), -400);
    await tester.pump(ChromeSwipeTiming.flyOutHold);
    await tester.pumpAndSettle();
    expect(cellLeft(tester, 3), 0);
    expect(controller.swipe, isNull);
  });

  testWidgets('a fling commits short of the threshold', (tester) async {
    final (_, _, commits) = await pump(tester, action: ChatSwipeAction.pin);
    await tester.fling(find.text('Chat 3'), const Offset(-90, 0), 3600);
    await tester.pumpAndSettle();
    expect(commits.single.offer.form, ChatSwipeForm.pin);
  });

  testWidgets('pin runs on release and springs back still showing pin', (
    tester,
  ) async {
    final (commands, _, commits) = await pump(
      tester,
      action: ChatSwipeAction.pin,
    );
    final gesture = await swipe(tester, 3, -200);
    expect(find.text('Pin'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(commits.single.offer.form, ChatSwipeForm.pin);
    expect(commands.data.chatOf(chatId(3))?.pinnedRank, isNotNull);
    // The chat is pinned now; the row coming back still shows the pin it
    // ran.
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Unpin'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Pin'), findsNothing);
  });

  testWidgets('a vertical drag scrolls the list, the row stays', (
    tester,
  ) async {
    final (_, controller, _) = await pump(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Chat 3')),
    );
    await gesture.moveBy(const Offset(-10, 40));
    await gesture.moveBy(const Offset(-40, 10));
    await tester.pump();
    expect(controller.swipe, isNull);
    expect(cellLeft(tester, 3), 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a drag toward the end does nothing', (tester) async {
    final (_, controller, _) = await pump(tester);
    final gesture = await swipe(tester, 3, 120);
    expect(controller.swipe, isNull);
    expect(cellLeft(tester, 3), 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('no swipe while selecting', (tester) async {
    final (_, controller, commits) = await pump(tester);
    await tester.longPress(find.text('Chat 4'));
    await tester.pumpAndSettle();
    expect(controller.selecting, isTrue);
    final gesture = await swipe(tester, 3, -200);
    expect(controller.swipe, isNull);
    expect(cellLeft(tester, 3), 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
  });

  testWidgets('selection turning on mid-swipe springs back, nothing runs', (
    tester,
  ) async {
    final (_, controller, commits) = await pump(tester);
    final gesture = await swipe(tester, 3, -200);
    controller.toggle(chatId(4));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
    expect(cellLeft(tester, 3), 0);
  });

  testWidgets('the saved chat does not archive by swipe', (tester) async {
    final commands = FakeChatListCommands(chats());
    final controller = ChatListController();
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
          swipePolicy: ChatListSwipePolicy.$Android,
          actionPolicy: ChatListActionPolicy(
            isSaved: (summary) => summary.chat == chatId(3),
          ),
        ),
      ),
    );
    await tester.pump();
    final gesture = await swipe(tester, 3, -200);
    expect(controller.swipe, isNull);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('desktop: off until the user picks an action', (tester) async {
    final (_, controller, commits) = await pump(
      tester,
      policy: ChatListSwipePolicy.$Desktop,
    );
    var gesture = await swipe(tester, 3, -200);
    expect(controller.swipe, isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    // A setting picked takes the next touch.
    controller.swipeAction = ChatSwipeAction.mute;
    gesture = await swipe(tester, 3, -200);
    expect(find.text('Mute'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits.single.offer.form, ChatSwipeForm.mute);
  });

  testWidgets('the web without touch: no swipe', (tester) async {
    final (_, controller, _) = await pump(
      tester,
      policy: ChatListSwipePolicy.$Web(compact: true, touch: false),
    );
    final gesture = await swipe(tester, 3, -200);
    expect(controller.swipe, isNull);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('right to left: mirrored, from the left edge', (tester) async {
    final (_, _, commits) = await pump(
      tester,
      action: ChatSwipeAction.mute,
      direction: TextDirection.rtl,
    );
    var gesture = await swipe(tester, 3, -200);
    expect(cellLeft(tester, 3), 0);
    await gesture.up();
    await tester.pumpAndSettle();
    gesture = await swipe(tester, 3, 120);
    expect(cellLeft(tester, 3), 120);
    final glyph = tester.getCenter(
      find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.mute,
      ),
    );
    expect(glyph.dx, closeTo(43, 0.5));
    await gesture.moveBy(const Offset(80, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits.single.offer.form, ChatSwipeForm.mute);
  });

  testWidgets('burst: five quick swipes on one row archive it once', (
    tester,
  ) async {
    final (_, _, commits) = await pump(tester, archiveOnCommit: false);
    for (var i = 0; i < 5; i++) {
      await tester.fling(find.text('Chat 3'), const Offset(-250, 0), 4000);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
  });

  testWidgets('two fingers: the second row does not swipe', (tester) async {
    final (_, controller, _) = await pump(tester);
    final first = await swipe(tester, 3, -60);
    final second = await tester.startGesture(
      tester.getCenter(find.text('Chat 4')),
    );
    await second.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(controller.swipe?.chat, chatId(3));
    expect(cellLeft(tester, 4), 0);
    await second.up();
    await first.up();
    await tester.pumpAndSettle();
  });

  group('ChatListSwipePreview', () {
    const rowKey = ValueKey<String>('preview-row');
    Future<void> preview(
      WidgetTester tester,
      ChatSwipeOffer? offer, {
      TextDirection direction = TextDirection.ltr,
    }) => tester.pumpWidget(
      chatListHost(
        Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 72,
              child: ChatListSwipePreview(
                offer: offer,
                child: const ColoredBox(
                  key: rowKey,
                  color: Color(0xFFFFFFFF),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('holds the row aside over the action, its glyph and words', (
      tester,
    ) async {
      await preview(
        tester,
        const ChatSwipeOffer(ChatSwipeForm.mute, ChatSwipeCommit.springBack),
      );
      expect(tester.getTopLeft(find.byKey(rowKey)).dx, -120);
      expect(find.text('Mute'), findsOneWidget);
      final glyph = find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.mute,
      );
      expect(tester.getCenter(glyph).dx, closeTo(400 - 43, 0.5));
      expectChromeText(tester, within: find.byType(ChatListSwipePreview));
    });

    testWidgets('no offer: the row at rest, nothing under it', (tester) async {
      await preview(tester, null);
      expect(tester.getTopLeft(find.byKey(rowKey)).dx, 0);
      expect(find.byType(ChromeIcon), findsNothing);
    });

    testWidgets('right to left: the row moves right, the glyph at the left', (
      tester,
    ) async {
      await preview(
        tester,
        const ChatSwipeOffer(ChatSwipeForm.delete, ChatSwipeCommit.springBack),
        direction: TextDirection.rtl,
      );
      expect(tester.getTopLeft(find.byKey(rowKey)).dx, 120);
      final glyph = find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.delete,
      );
      expect(tester.getCenter(glyph).dx, closeTo(43, 0.5));
    });
  });
}
