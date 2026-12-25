/// The chat's page closes by a drag from any point, and its own gestures
/// keep theirs: the history's vertical scroll (straight and diagonal), the
/// long press that selects messages and its drag, the panel's pager on a
/// later page, and the composer's field while it has a text selection. A
/// drag that closes the page leaves the chat whatever is open in it (the
/// panel, a message selection): it is not a back, whose steps close those
/// first.
///
/// **Seam:** the whole app ([App]) with a chat opened from the
/// list, driven by pointer drags; observed through the pages on screen, the
/// chat's selection header and the panel pager's page.
library;

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeMenuRow;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:dismissible_page/dismissible_page.dart' show DismissibleRoute;
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:swipe_pager/swipe_pager.dart';

import '../../../support/predictive_back.dart';
import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SoftKeyboardPort$Fake keyboard;

  setUp(() => keyboard = SoftKeyboardPort$Fake());
  tearDown(() async => keyboard.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  final chat = find.byType(ChatScreen, skipOffstage: false);

  Future<void> openChat(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // What another test read of the bundle completes in its clock alone.
    rootBundle.clear();
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          start: StartDestination.chatList,
          softKeyboard: keyboard,
          presentationPolicy: const PanelPresentationPolicy$Mobile(),
        ),
      ),
    );
    await SyncedChatList.load(tester);
    await tester.tap(SyncedChatList.row(const CachedChatId('ada')));
    await SyncedChatList.until(
      tester,
      'the messages of the chat',
      () => tester.any(find.byType(MessageBubble)),
    );
    await settle(tester);
    expect(chat, findsOneWidget);
  }

  // A slow drag by [by] from [from]: past half the width toward the end
  // edge, no fling decides it.
  Future<void> drag(WidgetTester tester, Offset from, Offset by) async {
    final gesture = await tester.startGesture(from);
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(by / 20);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await settle(tester);
  }

  double pageLeft(WidgetTester tester) =>
      tester.getTopLeft(find.byType(ChatScreen)).dx;

  testWidgets('a vertical drag on the history scrolls it, the page stays', (
    tester,
  ) async {
    await openChat(tester);
    final history = tester.getCenter(find.byType(ChatScrollView));
    await drag(tester, history, const Offset(0, 300));
    expect(chat, findsOneWidget);
    expect(pageLeft(tester), 0);
  });

  testWidgets('a diagonal drag on the history scrolls it, the page stays', (
    tester,
  ) async {
    await openChat(tester);
    final history = tester.getCenter(find.byType(ChatScrollView));
    await drag(tester, history, const Offset(120, 300));
    expect(chat, findsOneWidget);
    expect(pageLeft(tester), 0);
  });

  testWidgets('a mostly sideways drag on the history closes the page', (
    tester,
  ) async {
    await openChat(tester);
    final history = tester.getCenter(find.byType(ChatScrollView));
    await drag(tester, history, const Offset(260, 30));
    expect(chat, findsNothing);
  });

  testWidgets('a long press then a sideways drag is the selection\'s, the '
      'page stays', (tester) async {
    await openChat(tester);
    final bubble = find.byType(MessageBubble).last;
    final gesture = await tester.startGesture(tester.getCenter(bubble));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(13, -4));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await gesture.up();
    await settle(tester);
    expect(chat, findsOneWidget);
    expect(pageLeft(tester), 0);
  });

  testWidgets(
    'a sideways drag on the composer\'s field closes the page',
    (tester) async {
      await openChat(tester);
      final field = tester.getCenter(find.byType(ComposerView));
      await tester.tapAt(field);
      await tester.pump();
      tester.testTextInput.enterText('hello world');
      await settle(tester);

      await drag(tester, field, const Offset(260, 0));
      expect(chat, findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'with a text selection in the field, a sideways drag on it is the '
    'field\'s and the page stays',
    (tester) async {
      await openChat(tester);
      final field = tester.getCenter(find.byType(ComposerView));
      await tester.tapAt(field);
      await tester.pump();
      tester.testTextInput.enterText('hello world');
      await settle(tester);
      // A double tap on the text selects a word.
      final word =
          tester.getTopLeft(find.byType(ComposerView)) +
          Offset(60, tester.getSize(find.byType(ComposerView)).height / 2);
      await tester.tapAt(word);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(word);
      await settle(tester);
      expect(
        tester.testTextInput.editingState?['selectionBase'],
        isNot(tester.testTextInput.editingState?['selectionExtent']),
        reason: 'a word is selected',
      );

      await drag(tester, word, const Offset(260, 0));
      expect(chat, findsOneWidget);
      expect(pageLeft(tester), 0);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('with messages selected, the system\'s back swipe does not '
      'pull the page and ends the selection', (tester) async {
    await openChat(tester);
    await tester.longPress(find.byType(MessageBubble).last);
    await settle(tester);
    expect(find.byKey(ChatHeader.countKey), findsOneWidget);

    await PredictiveBack.pull(tester);
    expect(find.byKey(DismissibleRoute.predictiveBackKey), findsNothing);
    await PredictiveBack.commit(tester);
    await settle(tester);
    expect(find.byKey(ChatHeader.countKey), findsNothing);
    expect(chat, findsOneWidget);
  });

  testWidgets('with messages selected, a drag from the middle leaves the '
      'chat', (tester) async {
    await openChat(tester);
    await tester.longPress(find.byType(MessageBubble).last);
    await settle(tester);

    await drag(
      tester,
      tester.getCenter(find.byType(ChatScrollView)),
      const Offset(260, 0),
    );
    expect(chat, findsNothing);
  });

  testWidgets('a page over the chat closes by the same drag, the chat stays', (
    tester,
  ) async {
    await openChat(tester);
    await tester.tap(find.byKey(ChatHeader.menuKey));
    await settle(tester);
    await tester.tap(find.byKey(ChromeMenuRow.keyOf('settings')));
    await settle(tester);
    expect(find.byType(SettingsPage), findsOneWidget);

    await drag(tester, const Offset(60, 60), const Offset(300, 0));
    expect(find.byType(SettingsPage), findsNothing);
    expect(chat, findsOneWidget);
  });

  testWidgets('a drag let go early settles back, and the chat stays', (
    tester,
  ) async {
    await openChat(tester);
    final history = tester.getCenter(find.byType(ChatScrollView));
    await drag(tester, history, const Offset(80, 0));
    expect(chat, findsOneWidget);
    expect(pageLeft(tester), 0);
    expect(find.byType(ChatListScreen), findsNothing);
  });

  group('the panel', () {
    Finder pager() => find.descendant(
      of: find.byType(ChatScreen),
      matching: find.byType(SwipePager),
    );

    int pageOf(WidgetTester tester) =>
        tester.widget<SwipePager>(pager()).controller!.page;

    Future<void> openPanel(WidgetTester tester) async {
      await openChat(tester);
      await tester.tap(find.byKey(const ValueKey(ChatComposerActions.panel)));
      await settle(tester);
      expect(pager(), findsOneWidget);
    }

    testWidgets('on a later page, a drag toward the end edge pages back and '
        'the page stays', (tester) async {
      await openPanel(tester);
      final panel = tester.getCenter(pager());
      await drag(tester, panel, const Offset(-260, 0));
      expect(pageOf(tester), 1);

      await drag(tester, tester.getCenter(pager()), const Offset(260, 0));
      expect(chat, findsOneWidget);
      expect(pageLeft(tester), 0);
      expect(pageOf(tester), 0);
    });

    testWidgets('the system\'s back swipe is a back: it does not pull the '
        'page, it closes the panel and the page stays; the next one pulls and '
        'leaves', (tester) async {
      await openPanel(tester);
      await PredictiveBack.pull(tester);
      expect(find.byKey(DismissibleRoute.predictiveBackKey), findsNothing);
      await PredictiveBack.commit(tester);
      await settle(tester);
      expect(chat, findsOneWidget);
      expect(pager(), findsNothing);

      await PredictiveBack.pull(tester);
      expect(find.byKey(DismissibleRoute.predictiveBackKey), findsOneWidget);
      await PredictiveBack.commit(tester);
      await settle(tester);
      expect(chat, findsNothing);
    });

    testWidgets('on its first page, a drag leaves the chat, the panel with '
        'it', (tester) async {
      await openPanel(tester);
      await drag(tester, tester.getCenter(pager()), const Offset(260, 0));
      expect(chat, findsNothing);
      expect(pager(), findsNothing);
    });

    testWidgets('a drag from the history leaves the chat, the panel with it', (
      tester,
    ) async {
      await openPanel(tester);
      await drag(
        tester,
        tester.getCenter(find.byType(ChatScrollView)),
        const Offset(260, 0),
      );
      expect(chat, findsNothing);
    });
  });
}
