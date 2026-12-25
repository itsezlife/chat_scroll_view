/// The chat screen over its open: what lands while the chat loads shows once
/// the chat does, and a failed open can be asked for again.
library;

import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show ChatHistoryUnreachable;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_open_failed_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const ChatId _chat = ChatId('chat');

/// Chats of [inner], each open held until [gate] completes, and failed with
/// [failure] where one is set.
final class _GatedChats implements ChatRepository {
  _GatedChats(this.inner);

  final ChatRepository inner;
  Completer<void> gate = Completer<void>()..complete();
  Exception? failure;
  int asked = 0;

  @override
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) async {
    asked++;
    final opened = await inner.open(chatId, kind: kind);
    await gate.future;
    if (failure case final failure?) throw failure;
    return opened;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late FakeSoftKeyboard keyboard;
  late _GatedChats chats;

  setUp(() => keyboard = FakeSoftKeyboard());
  tearDown(() async => keyboard.dispose());

  Future<void> prepare(
    WidgetTester tester, {
    LabConfig lab = const LabConfig(debugTools: false),
  }) async {
    dependencies = (await tester.runAsync(
      () => createTestDependencies(
        config: AppConfig(bundledMessages: BundledMessages.comments, lab: lab),
        outboxTransfers: FakeOutboxTransfers(),
      ),
    ))!;
    addTearDown(dependencies.dispose);
    final source = GeneratedChatDataSource(messageCount: 50);
    chats = _GatedChats(
      ChatRepository$Lab(dependencies, source: () async => source),
    );
  }

  Future<void> show(WidgetTester tester) => tester.pumpWidget(
    dependencies.inject(ChatDemoApp(softKeyboard: keyboard, chats: chats)),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('an edit refused while the chat loads is told once the chat '
      'shows', (tester) async {
    await prepare(tester);
    await show(tester);
    await settle(tester);
    // Left, and opened again: this open takes a while.
    await tester.pumpWidget(const SizedBox());
    chats.gate = Completer<void>();
    LabBackend(dependencies).server!.script(_chat, DemoServerScript.rejectEdit);
    await show(tester);
    await tester.pump(const Duration(milliseconds: 50));

    dependencies.outbox.chat(_chat).edit(3, 'another text');
    await settle(tester);
    expect(find.byType(ChatScrollView), findsNothing);
    expect(find.text(TestL10n.en.bulletinEditFailed), findsNothing);

    chats.gate.complete();
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(find.text(TestL10n.en.bulletinEditFailed), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('a send denied while the chat loads is told once the chat '
      'shows', (tester) async {
    await prepare(tester);
    await show(tester);
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    chats.gate = Completer<void>();
    LabBackend(dependencies).server!.script(_chat, DemoServerScript.deny);
    await show(tester);
    await tester.pump(const Duration(milliseconds: 50));

    dependencies.outbox.chat(_chat).sendText('not allowed');
    await settle(tester);
    expect(find.byType(BulletinMessage), findsNothing);

    chats.gate.complete();
    await settle(tester);
    expect(find.byType(BulletinMessage), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('a chat that cannot be read says so in the app\'s words, and a '
      'burst of retries opens it once', (tester) async {
    await prepare(tester);
    chats.failure = const ChatHistoryUnreachable('socket closed');
    await show(tester);
    await settle(tester);
    expect(find.byType(ChatOpenFailedPage), findsOneWidget);
    expect(find.text(TestL10n.en.backendUnavailable), findsOneWidget);
    // A build without the lab: the error as it is stays out.
    expect(find.textContaining('socket closed'), findsNothing);

    chats
      ..failure = null
      ..gate = Completer<void>();
    final retry = find.text(TestL10n.en.actionRetry);
    for (var i = 0; i < 4; i++) {
      await tester.tap(retry);
    }
    await tester.pump();
    expect(find.byType(ChatOpenFailedPage), findsNothing);
    expect(chats.asked, 2);

    chats.gate.complete();
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('the lab adds the error as it is to the page', (tester) async {
    await prepare(tester, lab: const LabConfig(debugTools: true));
    chats.failure = const ChatHistoryUnreachable('socket closed');
    await show(tester);
    await settle(tester);
    expect(find.text('socket closed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('a chat left while it loads opens the next time', (tester) async {
    await prepare(tester);
    final left = chats.gate = Completer<void>();
    await show(tester);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    left.complete();
    await settle(tester);

    chats.gate = Completer<void>()..complete();
    await show(tester);
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
