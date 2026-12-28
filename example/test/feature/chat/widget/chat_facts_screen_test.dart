/// An open chat over a server slow to say what the chat is: it shows with
/// what the device kept, and takes the server's facts (the member count, the
/// user's rights, a document a message names) as they come.
///
/// **Seam:** the real chat screen on a generated source, over the in-process
/// server's `chatFacts`.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_facts_codec.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const _chat = ChatId('chat');
const _said = ChatFacts(
  rights: ChatRights(writes: false),
  memberCount: 12,
  documents: {
    'plan': ChatDocument(key: ContentKey.document('p'), name: 'plan.txt'),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late ChatServer$Fake server;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The group's screen, over a server that takes ten seconds to answer.
  Future<void> open(WidgetTester tester, {ChatFacts? kept}) async {
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final storage = FakeKeyValueStore();
    if (kept != null) {
      await storage.write(
        AccountChatFacts.namespace,
        _chat,
        StoredValue(
          const ChatFactsCodec().encode(kept),
          version: ChatFactsCodec.version,
        ),
      );
    }
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true, storage: storage),
    ))!;
    addTearDown(dependencies.dispose);
    server = LabBackend(dependencies.account).server!
      ..changeChatFacts(_chat, _said)
      ..requests.latency = const Duration(seconds: 10);
    final at = DateTime(2026, 12, 26);
    final source = GeneratedChatDataSource(messageCount: 1)
      ..upsertMessages([
        ChatMessage$User(
          id: 0,
          sender: 'Ada',
          createdAt: at,
          updatedAt: at,
          content: '![the plan](file:plan)',
        ),
      ]);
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
            chatId: _chat,
            kind: ChatDeliveryKind.group,
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => source,
            ),
            softKeyboard: keyboard,
            title: 'Team',
          ),
        ),
      ),
    );
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  Finder members(int count) => find.text(TestL10n.en.presenceMembers(count));

  // The panel in place of the input row.
  final readOnly = find.text(
    ChatDenialStrings.of(TestL10n.en).text(
      CapabilityAction.sendText,
      const DenialReason.noWriteAccess(WriteAccess.readOnly()),
      now: DateTime(2026),
    ),
  );

  testWidgets('opens at once without them, and takes each as the server '
      'answers', (tester) async {
    await open(tester);
    expect(members(12), findsNothing);
    expect(readOnly, findsNothing);
    expect(find.text('the plan'), findsOneWidget);

    await tester.pump(const Duration(seconds: 10));
    await settle(tester);

    expect(members(12), findsOneWidget);
    expect(readOnly, findsOneWidget);
    expect(find.text('the plan'), findsNothing, reason: 'the row is there');
    await leave(tester);
  });

  testWidgets('opens with what the device kept; a server that fails leaves '
      'it', (tester) async {
    await open(tester, kept: _said);
    expect(members(12), findsOneWidget);
    expect(readOnly, findsOneWidget);
    expect(find.text('the plan'), findsNothing);

    server.requests.refusals[ChatServerRequest.chatFacts] = 'no';
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);

    expect(members(12), findsOneWidget);
    expect(readOnly, findsOneWidget);
    await leave(tester);
  });
}
