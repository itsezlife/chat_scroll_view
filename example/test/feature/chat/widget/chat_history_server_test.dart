/// The chat screen over a server whose history is slow or refused.
///
/// **Seam:** the app over the in-process server's requests
/// (`ChatServerRequest.historyEnds`, `ChatServerRequest.history`).
library;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_open_failed_card.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart' show ChatOpeningArea;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late ChatServerRequests requests;
  late SoftKeyboardPort$Fake keyboard;

  setUp(() => keyboard = SoftKeyboardPort$Fake());
  tearDown(() async => keyboard.dispose());

  Future<void> prepare(WidgetTester tester) async {
    dependencies = (await tester.runAsync(
      () => createTestDependencies(
        config: const AppConfig(
          bundledMessages: BundledMessages.sizes,
          lab: LabConfig(debugTools: false),
        ),
        outboxTransfers: FakeOutboxTransfers(),
      ),
    ))!;
    addTearDown(dependencies.dispose);
    requests = LabBackend(dependencies.account).server!.requests;
  }

  Future<void> show(WidgetTester tester) =>
      tester.pumpWidget(dependencies.inject(App(softKeyboard: keyboard)));

  Future<void> pass(WidgetTester tester, Duration time) async {
    const step = Duration(milliseconds: 50);
    for (var at = Duration.zero; at < time; at += step) {
      await tester.pump(step);
    }
  }

  // The chat opens over the device's stores, which take real time: how many
  // frames that is differs from run to run.
  Future<void> until(WidgetTester tester, Finder shown) async {
    const step = Duration(milliseconds: 50);
    for (var left = 200; left > 0 && shown.evaluate().isEmpty; left--) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(step);
    }
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await pass(tester, const Duration(seconds: 1));
  }

  testWidgets('slow: the chat waits with a progress ring, then shows', (
    tester,
  ) async {
    await prepare(tester);
    requests.latencies[ChatServerRequest.historyEnds] = const Duration(
      seconds: 5,
    );
    await show(tester);
    await pass(tester, const Duration(seconds: 2));
    expect(find.byKey(ChatOpeningArea.spinnerKey), findsOneWidget);
    expect(find.byType(ChatOpenFailedCard), findsNothing);

    await pass(tester, const Duration(seconds: 5));
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(find.byType(MessageBubble), findsWidgets);
    await leave(tester);
  });

  testWidgets('refused: the chat says it did not open, in the app\'s words, '
      'and a retry opens it', (tester) async {
    await prepare(tester);
    requests.refusals[ChatServerRequest.historyEnds] = 'not_a_member';
    await show(tester);
    await pass(tester, const Duration(seconds: 1));
    expect(find.text(TestL10n.en.chatOpenFailed), findsOneWidget);
    expect(find.textContaining('not_a_member'), findsNothing);

    requests.refusals.clear();
    await tester.tap(find.text(TestL10n.en.actionRetry));
    await pass(tester, const Duration(seconds: 1));
    expect(find.byType(MessageBubble), findsWidgets);
    await leave(tester);
  });

  testWidgets('messages that are slow leave the chat open and arrive in '
      'place', (tester) async {
    await prepare(tester);
    requests.latencies[ChatServerRequest.history] = const Duration(seconds: 5);
    await show(tester);
    await pass(tester, const Duration(seconds: 2));
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(find.byType(MessageBubble), findsNothing);
    expect(find.byType(ChunkErrorTile), findsNothing);

    await pass(tester, const Duration(seconds: 5));
    expect(find.byType(MessageBubble), findsWidgets);
    await leave(tester);
  });

  testWidgets('messages that are refused show a tile in their place, and its '
      'retry brings them', (tester) async {
    await prepare(tester);
    requests.refusals[ChatServerRequest.history] = 'not_now';
    await show(tester);
    await until(tester, find.byType(ChunkErrorTile));
    expect(find.byType(ChatOpenFailedCard), findsNothing);
    expect(find.byType(ChunkErrorTile), findsWidgets);
    expect(find.textContaining('not_now'), findsNothing);

    requests.refusals.clear();
    await tester.tap(
      find.descendant(
        of: find.byType(ChunkErrorTile).last,
        matching: find.text(TestL10n.en.actionRetry),
      ),
    );
    await pass(tester, const Duration(seconds: 1));
    expect(find.byType(MessageBubble), findsWidgets);
    await leave(tester);
  });
}
