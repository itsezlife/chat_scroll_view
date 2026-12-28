/// The chat preview from the app's chat list: a long press on a row's
/// avatar shows the real chat screen in a card (no composer, no room kept
/// for one), its menu
/// under it; a row closes the card and does its command with its notice on
/// the list; a tap on the card opens the same chat screen fully, its state
/// kept (the reparent), with the composer back; the saved chat's avatar.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// list screen it opens on, and the demo server's update log behind it.
library;

import 'dart:math' as math;

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatFilterWrite, ChatScrollView;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_top_fade.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_row_frame.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatAvatar, ChatListFilterPager, ChatListView;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart' show expectChromeText;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;

  Future<void> pumpList(WidgetTester tester) async {
    // The bundle keeps what it read as futures of the test that read them
    // first, which never complete in another test's clock: read afresh.
    rootBundle.clear();
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await _settle(tester);
  }

  Finder row(String id) => find.byKey(ValueKey<Object>(CachedChatId(id)));

  ChatListActionStrings stringsOf(WidgetTester tester) =>
      ChromeStringsScope.chatListOf(
        tester.element(find.byType(ChatListScreen, skipOffstage: false)),
      ).actions;

  // Holds a press on [id]'s avatar until its card is up, then lifts: the
  // card stays with its menu.
  Future<void> preview(WidgetTester tester, String id) async {
    final rect = tester.getRect(row(id));
    final gesture = await tester.startGesture(
      Offset(rect.left + 30, rect.center.dy),
    );
    await tester.pump(PeekTiming.rowHold);
    await tester.pump(const Duration(milliseconds: 1));
    // The chat's first page (or the 200 ms wait), then the open.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await gesture.up();
    // The open runs to its end (the card waited for the chat's first
    // frames); then the card is pinned and takes taps.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('a long press on the avatar shows the chat read only in a '
      'card, the page-down keeping its taps, the menu under it', (
    tester,
  ) async {
    await pumpList(tester);
    await preview(tester, 'ada');

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(find.byType(ComposerView), findsNothing);
    expect(find.byKey(ChatHeader.backKey), findsNothing);
    final strings = stringsOf(tester);
    expect(find.text(strings.pin), findsOneWidget);
    expect(find.text(strings.delete), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(ChatScrollToBottomButton),
        matching: find.byType(PeekKeepsTap),
      ),
      findsOneWidget,
    );
    expectChromeText(tester);
    expect(dependencies.panel.packs.previews.isOpen.value, isTrue);

    // Back closes the card, not the list.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  testWidgets('a row closes the card, then does its command with its notice '
      'on the list', (tester) async {
    await pumpList(tester);
    await preview(tester, 'ada');
    final strings = stringsOf(tester);

    await tester.tap(find.text(strings.mute));
    await _settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.text(strings.notificationsMuted), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    }
    expect(dependencies.serverLog.isMuted(const ChatId('ada')), isTrue);
    await _settle(tester);
  });

  testWidgets('the folders go while a row is held: the list and the card '
      'stay, and a menu row still does its command', (tester) async {
    await pumpList(tester);
    expect(find.byType(ChatListFilterPager), findsOneWidget);
    final list = tester.state(find.byType(ChatListView));
    final rect = tester.getRect(row('ada'));
    final gesture = await tester.startGesture(
      Offset(rect.left + 30, rect.center.dy),
    );
    await tester.pump(PeekTiming.rowHold);
    await tester.pump(const Duration(milliseconds: 1));
    for (final id in const [ChatFilterId(2), ChatFilterId(3)]) {
      await tester.runAsync(
        () => dependencies.account.backend.commands.filter(
          ChatFilterWrite.delete(id),
        ),
      );
    }
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(ChatListFilterPager), findsNothing);
    expect(tester.state(find.byType(ChatListView)), same(list));
    await gesture.up();
    await _settle(tester);

    final strings = stringsOf(tester);
    await tester.tap(find.text(strings.mute));
    await _settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.text(strings.notificationsMuted), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('delete asks the question of its kind of chat on the list', (
    tester,
  ) async {
    await pumpList(tester);
    await preview(tester, 'ada');
    final strings = stringsOf(tester);

    await tester.tap(find.text(strings.delete));
    await _settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(find.text(strings.deleteChatTitle), findsWidgets);
    expectChromeText(tester);
  });

  testWidgets('a tap on the card opens the same chat screen fully: its state '
      'kept, the composer back, in a chat route over the list', (tester) async {
    await pumpList(tester);
    await preview(tester, 'ada');
    final state = tester.state(find.byType(ChatScope));

    // A tap on the card, away from its controls.
    final card = tester.getRect(find.byType(ChatScrollView));
    await tester.tapAt(card.center);
    await tester.pump();

    // The only motion is the expand: the frame fills the window at once,
    // then bounces 1 → 1.05 → 1 over 200 ms, ease-in-out.
    double bounce() => tester
        .widgetList<Transform>(
          find.ancestor(
            of: find.byType(ChatScreen),
            matching: find.byType(Transform),
          ),
        )
        .map((t) => t.transform.getMaxScaleOnAxis())
        .fold(1, (a, b) => a * b);
    await tester.pump(const Duration(milliseconds: 1));
    // The frame snapped to the window (the bounce has barely begun).
    final full = tester.getRect(find.byType(ChatScreen));
    expect(full.width, closeTo(400, 0.5));
    expect(full.height, closeTo(860, 0.5));
    await tester.pump(const Duration(milliseconds: 49));
    // A quarter in: easeInOut(0.25) = 0.15625, the bounce's up stroke.
    expect(
      bounce(),
      closeTo(1 + 0.05 * 2 * Curves.easeInOut.transform(0.25), 0.002),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(bounce(), closeTo(1.05, 0.002), reason: 'the top, at 100 ms');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump();
    // Handed over to the chat's route, already open: no route transition.
    final pushed = ModalRoute.of(tester.element(find.byType(ChatScreen)))!;
    expect(pushed.animation!.status, AnimationStatus.completed);
    expect(bounce(), 1);
    final listRoute = ModalRoute.of(
      tester.element(find.byType(ChatListScreen, skipOffstage: false)),
    )!;
    expect(
      listRoute.secondaryAnimation!.isAnimating,
      isFalse,
      reason: 'the list under it does not slide either',
    );
    await _settle(tester);

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(
      tester.state(find.byType(ChatScope)),
      same(state),
      reason: 'the same screen, moved, not a second one',
    );
    expect(find.byType(ComposerView), findsOneWidget);
    expect(find.byKey(ChatHeader.backKey), findsOneWidget);
    final route = ModalRoute.of(tester.element(find.byType(ChatScreen)));
    expect(route, isA<AppPageRoute<void>>());
    expect((route! as AppPageRoute<void>).expanded, isTrue);
    expect(route.isCurrent, isTrue);
    expect(dependencies.panel.packs.previews.isOpen.value, isFalse);

    // Back returns to the list.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  testWidgets('the card keeps no composer room; the expand: the composer\'s '
      'room and the back come in the frame the card snaps, the rows move '
      'over it in that frame, and nothing moves after the bounce', (
    tester,
  ) async {
    await pumpList(tester);
    await preview(tester, 'ada');

    // The newest row's bottom: the lowest message on the screen.
    double newestBottom() => tester
        .widgetList(find.byType(MessageRowFrame))
        .map((w) => tester.getRect(find.byWidget(w)).bottom)
        .reduce(math.max);
    // The chat's rows in the card (its history read off the test's clock).
    for (var i = 0; i < 20; i++) {
      if (find.byType(MessageRowFrame).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 100));
    final card = tester.getRect(find.byType(ChatScrollView));
    final gapInCard = card.bottom - newestBottom();
    ValueListenable<double> bottomPadding() => tester
        .widget<ChatScrollView>(find.byType(ChatScrollView))
        .bottomPadding!;
    // No room kept for a composer: the newest row sits the preview's gap
    // over the card's bottom edge.
    expect(bottomPadding().value, ChatViewportInsets.previewGap);
    expect(
      gapInCard,
      moreOrLessEquals(ChatViewportInsets.previewGap, epsilon: 0.5),
    );
    expect(find.byKey(ChatHeader.backKey), findsNothing);

    await tester.tapAt(card.center);
    await tester.pump();
    // The frame the card snaps to the window: the back and the composer
    // are there, the composer's room reserved, the rows already over it,
    // as far from the band's edge as they were from the card's.
    expect(find.byKey(ChatHeader.backKey), findsOneWidget);
    expect(find.byType(ComposerView), findsOneWidget);
    expect(bottomPadding().value, greaterThan(0));
    final snapped = newestBottom();
    expect(
      860 - snapped,
      moreOrLessEquals(
        gapInCard - ChatViewportInsets.previewGap + bottomPadding().value,
        epsilon: 1,
      ),
    );
    await tester.pump(const Duration(milliseconds: 1));
    expect(newestBottom(), moreOrLessEquals(snapped, epsilon: 0.5));

    // Through the bounce (200 ms) and long after it: the rows stay put
    // (measured with the bounce back at 1).
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump();
    expect(newestBottom(), moreOrLessEquals(snapped, epsilon: 0.5));
    await _settle(tester);
    expect(newestBottom(), moreOrLessEquals(snapped, epsilon: 0.5));
    await tester.binding.handlePopRoute();
    await _settle(tester);
  });

  testWidgets('a press on the card\'s header opens the chat fully', (
    tester,
  ) async {
    await pumpList(tester);
    await preview(tester, 'ada');
    await tester.tap(find.byKey(ChatHeader.titleKey));
    await tester.pump();
    expect(find.byType(ComposerView), findsOneWidget);
    await _settle(tester);
    final route = ModalRoute.of(tester.element(find.byType(ChatScreen)));
    expect(route, isA<AppPageRoute<void>>());
    expect(route!.isCurrent, isTrue);
    await tester.binding.handlePopRoute();
    await _settle(tester);
  });

  testWidgets('the fade under the header, in the card and in the full chat', (
    tester,
  ) async {
    await pumpList(tester);
    await preview(tester, 'ada');
    final header = tester.getRect(find.byType(ChatHeader));
    final fade = tester.getRect(find.byKey(ChatTopFade.fadeKey));
    expect(fade.top, moreOrLessEquals(header.top, epsilon: 0.5));
    expect(fade.height, greaterThan(header.height));

    await tester.tapAt(tester.getRect(find.byType(ChatScrollView)).center);
    await _settle(tester);
    expect(find.byKey(ChatTopFade.fadeKey), findsOneWidget);
    expect(tester.getRect(find.byKey(ChatTopFade.fadeKey)).top, 0);
    await tester.binding.handlePopRoute();
    await _settle(tester);
  });

  testWidgets('the chat opened fully closes by a drag from the middle, as a '
      'chat opened from its row', (tester) async {
    await pumpList(tester);
    await preview(tester, 'ada');
    await tester.tapAt(tester.getRect(find.byType(ChatScrollView)).center);
    await _settle(tester);
    expect(find.byType(ComposerView), findsOneWidget);

    final gesture = await tester.startGesture(const Offset(200, 430));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(13, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await _settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  testWidgets('back from a chat opened from the card plays as back from one '
      'opened by a tap', (tester) async {
    await pumpList(tester);

    // The chat page's left edge and the list's, through the back.
    Future<List<(double, double)>> back() async {
      await tester.binding.handlePopRoute();
      final frames = <(double, double)>[];
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byType(ChatScreen).evaluate().isEmpty) break;
        frames.add((
          tester.getTopLeft(find.byType(ChatScreen)).dx,
          tester.getTopLeft(find.byType(ChatListScreen)).dx,
        ));
      }
      await _settle(tester);
      return frames;
    }

    await preview(tester, 'ada');
    await tester.tapAt(tester.getRect(find.byType(ChatScrollView)).center);
    await _settle(tester);
    final fromCard = await back();

    await tester.tap(row('ada'));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await _settle(tester);
    }
    final fromTap = await back();

    expect(fromCard, hasLength(fromTap.length));
    for (var i = 0; i < fromTap.length; i++) {
      expect(fromCard[i].$1, moreOrLessEquals(fromTap[i].$1, epsilon: 0.5));
      expect(fromCard[i].$2, moreOrLessEquals(fromTap[i].$2, epsilon: 0.5));
    }
  });

  testWidgets('one avatar everywhere: the saved chat\'s bookmark in its '
      'row, its preview\'s header, the delete question and its header; '
      'another chat\'s initials on its gradient in its row and its header', (
    tester,
  ) async {
    await pumpList(tester);
    // The bookmark glyph inside a chat avatar under [of].
    Finder bookmarkIn(Finder of) => find.descendant(
      of: find.descendant(of: of, matching: find.byType(ChatAvatar)),
      matching: find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.saved,
      ),
    );
    ChromeIcon bookmark(Finder of) => tester.widget<ChromeIcon>(bookmarkIn(of));

    expect(bookmarkIn(row('saved')), findsOneWidget);
    expect(bookmarkIn(row('ada')), findsNothing);

    // The preview's header: the bookmark at the header's size.
    await preview(tester, 'saved');
    expect(bookmarkIn(find.byType(ChatHeader)), findsOneWidget);
    expect(
      bookmark(find.byType(ChatHeader)).size,
      ChatAvatar.headerSavedIconSize,
    );
    // The delete from the preview's menu: the question's avatar too.
    await tester.tap(find.text(stringsOf(tester).delete));
    await _settle(tester);
    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(bookmarkIn(find.byType(ChromeAlert)), findsOneWidget);
    expect(
      bookmark(find.byType(ChromeAlert)).size,
      ChatAvatar.alertSavedIconSize,
    );
    await tester.tap(find.byKey(const ValueKey('chrome-alert-cancel')));
    await _settle(tester);

    Future<void> open(String id) async {
      await tester.tap(row(id));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await _settle(tester);
      }
      expect(find.byType(ChatScreen), findsOneWidget);
    }

    await open('saved');
    expect(bookmarkIn(find.byType(ChatHeader)), findsOneWidget);
    expect(
      bookmark(find.byType(ChatHeader)).size,
      ChatAvatar.headerSavedIconSize,
    );
    await tester.binding.handlePopRoute();
    await _settle(tester);

    // Another chat: the header's avatar is its row's, at 42.
    final rowAvatar = tester.widget<ChatAvatar>(
      find.descendant(of: row('ada'), matching: find.byType(ChatAvatar)),
    );
    await open('ada');
    final headerAvatar = find.descendant(
      of: find.byType(ChatHeader),
      matching: find.byType(ChatAvatar),
    );
    expect(bookmarkIn(find.byType(ChatHeader)), findsNothing);
    expect(tester.widget<ChatAvatar>(headerAvatar).chat, rowAvatar.chat);
    expect(tester.getSize(headerAvatar), const Size.square(42));
    expect(
      find.descendant(
        of: headerAvatar,
        matching: find.text(ChatAvatar.initialsOf(rowAvatar.title)),
      ),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await tester.pump(const Duration(seconds: 2));
  });
}

// A few frames: the list's moves and the surfaces' opens run to their end.
// Not pumpAndSettle: the connection's status line animates while the
// account updates.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
