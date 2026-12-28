/// Back with a popup or a menu over the open chat: it closes that alone.
///
/// **Seam:** the app with account sync on, a group opened from the chat list,
/// and the platform's `popRoute` as the binding hears it.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

const _heart = Reaction.emoji('❤️');

void main() {
  late Dependencies dependencies;

  Future<void> idle(WidgetTester tester, Duration time) async {
    await tester.runAsync(() => Future<void>.delayed(time));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Opens a group whose newest message has a reaction to the user, and
  // another far above it.
  Future<void> openGroup(WidgetTester tester) async {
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
    await idle(tester, const Duration(milliseconds: 600));

    final sync = dependencies.accountSync;
    final group = sync.summaries.value.firstWhere(
      (summary) =>
          summary.kind == ChatKind.group &&
          tester.any(find.byKey(ValueKey<Object>(summary.chat))),
    );
    for (final message in [3, group.topMessage!.id]) {
      dependencies.serverLog.peerReacts(
        ChatId.ofAccount(group.chat),
        message,
        peer: const UserId(900001),
        reactions: const [_heart],
        toUser: true,
      );
    }
    await idle(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byKey(ValueKey<Object>(group.chat)));
    for (var i = 0; i < 4; i++) {
      await idle(tester, const Duration(milliseconds: 150));
    }
    await tester.fling(
      find.byType(ChatScrollView),
      const Offset(0, -3000),
      4000,
    );
    await idle(tester, const Duration(seconds: 1));
  }

  final chat = find.byType(ChatScreen);
  final popup = find.byType(ReactorsList);

  Future<void> holdChip(WidgetTester tester) async {
    await tester.longPress(
      find.byKey(ReactionChips.chipKey(_heart)).hitTestable().last,
    );
    await idle(tester, const Duration(milliseconds: 100));
    expect(popup, findsOneWidget);
  }

  Future<void> finish(WidgetTester tester) async {
    await idle(tester, const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  testWidgets(
    'the popup of a held chip closes with its motion and the chat stays; '
    'the next back leaves',
    (tester) async {
      await openGroup(tester);
      await holdChip(tester);
      final page =
          ModalRoute.of(tester.element(chat))! as AppPageRoute<dynamic>;
      expect(page.popGestureEnabled, isFalse, reason: 'no slide under it');

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pump(const Duration(milliseconds: 40));
      expect(popup, findsOneWidget, reason: 'on its way out');
      expect(page.isActive, isTrue);
      await idle(tester, const Duration(milliseconds: 100));
      expect(popup, findsNothing);
      expect(chat, findsOneWidget);
      expect(page.isActive, isTrue);

      await tester.binding.handlePopRoute();
      await idle(tester, const Duration(milliseconds: 100));
      expect(chat, findsNothing);
      await finish(tester);
    },
  );

  testWidgets('two backs in a row close the popup, then leave the chat', (
    tester,
  ) async {
    await openGroup(tester);
    await holdChip(tester);
    final page = ModalRoute.of(tester.element(chat))!;

    await tester.binding.handlePopRoute();
    expect(page.isActive, isTrue, reason: 'never both on the first');
    await tester.binding.handlePopRoute();
    expect(page.isActive, isFalse);
    await idle(tester, const Duration(milliseconds: 100));
    expect(popup, findsNothing);
    expect(chat, findsNothing);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets("a side control's menu closes and the chat stays", (
    tester,
  ) async {
    await openGroup(tester);
    await tester.longPress(find.byType(UnreadReactionsControl));
    await idle(tester, const Duration(milliseconds: 100));
    final rows = find.byType(ChromeMenuRow);
    expect(rows, findsWidgets);

    await tester.binding.handlePopRoute();
    await idle(tester, const Duration(milliseconds: 100));
    expect(rows, findsNothing);
    expect(chat, findsOneWidget);
    await finish(tester);
  });
}
