/// The server changes what the user may do in a chat, or takes them out of
/// it, while the chat is open: the composer takes the denied form at once,
/// whatever becomes of the requests the app makes beside.
///
/// | The server's other answers | Rights changed | Removed from the chat |
/// | --- | --- | --- |
/// | come | the denied form | the removed form; the row is out of the list |
/// | are late | the same | the same |
/// | are refusals | the same | the same |
///
/// **Seam:** the real chat screen of an account's group over the in-process
/// server, its log the only way a push comes.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const _chat = ChatId('design-review');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  bool listed() => dependencies.accountSync.chatList.value.any(
    (summary) => summary.chat == _chat,
  );

  Future<ChatServer$Fake> open(
    WidgetTester tester,
    void Function(ChatServerRequests requests) answer, {
    FakeKeyValueStore? storage,
    bool isListed = true,
  }) async {
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(() async {
      final dependencies = await createTestDependencies(
        accountSync: true,
        storage: storage,
      );
      for (
        var i = 0;
        i < 100 && dependencies.accountSync.chatList.value.isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return dependencies;
    }))!;
    addTearDown(dependencies.dispose);
    final server = LabBackend(dependencies.account).server!;
    answer(server.requests);
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AppChrome(
            dependencies: dependencies.chrome,
            child: MessageMarkdownTheme(child: ChatWidthTheme(child: child!)),
          ),
          home: ChatScreen(
            dependencies: dependencies.chat,
            chats: dependencies.account.chats,
            chatId: _chat,
            kind: ChatDeliveryKind.group,
            softKeyboard: keyboard,
            title: 'Design review',
          ),
        ),
      ),
    );
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(listed(), isListed);
    return server;
  }

  // The panel in place of the input row.
  Finder panel(WriteAccess access) => find.text(
    ChatDenialStrings.of(TestL10n.en).text(
      CapabilityAction.sendText,
      DenialReason.noWriteAccess(access),
      now: DateTime(2026),
    ),
  );
  final readOnly = panel(const WriteAccess.readOnly());
  final removed = panel(const WriteAccess.custom(ChatRights.removedAccess));

  testWidgets('a chat the user was taken out of in an earlier run opens with '
      'its input row replaced, and is not in the list', (tester) async {
    final storage = FakeKeyValueStore();
    await storage.write(
      ChatServer$Fake.namespace,
      'removed',
      const StoredValue('["design-review"]', version: 1),
    );
    await open(tester, (_) {}, storage: storage, isListed: false);

    expect(removed, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    dependencies.dispose();
    await tester.pump(const Duration(hours: 1));
  });

  for (final (name, answer) in <(String, void Function(ChatServerRequests))>[
    ('answers', (_) {}),
    (
      'is slow',
      (requests) => requests.latencies[ChatServerRequest.chatFacts] =
          const Duration(hours: 1),
    ),
    (
      'fails',
      (requests) => requests.refusals[ChatServerRequest.chatFacts] = 'no',
    ),
  ]) {
    testWidgets('a server that $name otherwise: a right taken away and given '
        'back is the composer\'s at once', (tester) async {
      final server = await open(tester, answer);
      expect(readOnly, findsNothing);

      server.changeChatFacts(
        _chat,
        const ChatFacts(rights: ChatRights(writes: false)),
      );
      await settle(tester);
      expect(readOnly, findsOneWidget);

      server.changeChatFacts(_chat, const ChatFacts(rights: ChatRights()));
      await settle(tester);
      expect(readOnly, findsNothing);
      await tester.pumpWidget(const SizedBox());
      dependencies.dispose();
      await tester.pump(const Duration(hours: 1));
    });

    testWidgets('a server that $name otherwise: taken out of the chat, the '
        'row leaves the list and the open chat stays, its input row '
        'replaced', (tester) async {
      final server = await open(tester, answer);

      server.removeFromChat(_chat);
      await settle(tester);

      expect(listed(), isFalse);
      expect(find.byType(ChatScrollView), findsOneWidget);
      expect(removed, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      dependencies.dispose();
      await tester.pump(const Duration(hours: 1));
    });
  }
}
