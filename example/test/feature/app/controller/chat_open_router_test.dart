/// Chats asked for from outside the chat list (a tapped notification, the
/// in-app banner): each opens over the list, whatever was over it closed
/// first.
///
/// **Seam:** the app over its own initialization with account sync on, and
/// `NotificationsGroup.opens`, where every such tap ends.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  final first = BundledAccount.chats[1];
  final second = BundledAccount.chats[2];

  // Frames, not pumpAndSettle: the status line animates while the account
  // updates.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The in-process server answers after its latency.
  Future<void> letServerAnswer(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
  }

  Future<void> start(WidgetTester tester) async {
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
  }

  Future<void> pumpApp(WidgetTester tester) async {
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          start: StartDestination.chatList,
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => GeneratedChatDataSource(messageCount: 60),
          ),
        ),
      ),
    );
    await letServerAnswer(tester);
    await settle(tester);
  }

  // The open chat lets go of the outbox before the test frees it, and what it
  // read goes to the server.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  void request(String chat) =>
      dependencies.notifications.opens.request(CachedChatId(chat));

  List<(String, String?)> open(WidgetTester tester) => [
    for (final chat in tester.widgetList<ChatScreen>(
      find.byType(ChatScreen, skipOffstage: false),
    ))
      (chat.chatId, chat.title),
  ];

  testWidgets('a request opens its chat as the row does; back returns to '
      'the list', (tester) async {
    await start(tester);
    await pumpApp(tester);

    request(first.id);
    await settle(tester);
    expect(open(tester), [(first.id, first.title)]);

    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle(tester);
    expect(open(tester), isEmpty);
    expect(find.byType(ChatListScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a request made before the app shows waits for it', (
    tester,
  ) async {
    await start(tester);
    // The account's chats are there, as at a launch from a notification.
    await letServerAnswer(tester);
    request(first.id);

    await pumpApp(tester);

    expect(tester.takeException(), isNull);
    expect(open(tester), [(first.id, first.title)]);
    await close(tester);
  });

  testWidgets('what was open is closed first: a page, another chat', (
    tester,
  ) async {
    await start(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    expect(find.byType(SettingsPage), findsOneWidget);

    request(first.id);
    await settle(tester);
    expect(find.byType(SettingsPage, skipOffstage: false), findsNothing);
    expect(open(tester), [(first.id, first.title)]);

    request(second.id);
    await settle(tester);
    expect(open(tester), [(second.id, second.title)]);
    await close(tester);
  });

  testWidgets('a burst of requests for one chat leaves one open', (
    tester,
  ) async {
    await start(tester);
    await pumpApp(tester);

    for (var i = 0; i < 3; i++) {
      request(first.id);
    }
    await settle(tester);

    expect(open(tester), [(first.id, first.title)]);
    await close(tester);
  });

  testWidgets('a chat with a recording to lose is asked first, once: it stays, '
      'or the last chat asked for opens', (tester) async {
    await start(tester);
    await pumpApp(tester);
    request(first.id);
    await settle(tester);
    final source = GeneratedChatDataSource(messageCount: 1);
    addTearDown(source.dispose);
    var asked = 0;
    late Completer<bool> answer;
    final recording =
        dependencies.playback.open(const ChatId('recording'), source)
          ..mayLeave = () {
            asked++;
            return (answer = Completer()).future;
          };

    request(second.id);
    await settle(tester);
    expect(open(tester), [(first.id, first.title)]);
    answer.complete(false);
    await settle(tester);
    expect(open(tester), [(first.id, first.title)]);

    request('nobody');
    request(second.id);
    await settle(tester);
    expect(asked, 2);
    answer.complete(true);
    await settle(tester);
    expect(open(tester), [(second.id, second.title)]);
    recording.close();
    await close(tester);
  });

  testWidgets('a chat marked unread is not any more, here and on the '
      'server', (tester) async {
    await start(tester);
    await pumpApp(tester);
    final log = dependencies.serverLog..setMarkedUnread(first.id, marked: true);
    await letServerAnswer(tester);
    expect(log.isMarkedUnread(first.id), isTrue);

    request(first.id);
    await settle(tester);
    await letServerAnswer(tester);

    expect(log.isMarkedUnread(first.id), isFalse);
    await close(tester);
  });

  testWidgets('a chat the account does not have opens nothing', (tester) async {
    await start(tester);
    await pumpApp(tester);

    request('nobody');
    await settle(tester);

    expect(open(tester), isEmpty);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
