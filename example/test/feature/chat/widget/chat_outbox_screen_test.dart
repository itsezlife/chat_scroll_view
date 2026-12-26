/// The demo chat sends through the outbox against the fake server, as the
/// app runs it: the chat screen over a generated history, the outbox over
/// a fake transfer engine whose jobs a test moves.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/debug_tools_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/outbox_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeMenuRow;
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_account.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const chat = ChatId('chat');
  const history = 200;

  late SoftKeyboardPort$Fake keyboard;
  late FakeOutboxTransfers transfers;
  // The rows of the chat on screen.
  late ChatDataSource source;

  // The history is the server's, not the screen's: whoever opens the chat (its
  // screen, or the unsent messages of an earlier run) reads the same one.
  final seed = AccountSeed(
    self: TestAccount.me,
    histories: TestHistories.all(
      ChatSeed$Generated(GeneratedMessages(count: history)),
    ),
  );

  setUp(() {
    keyboard = SoftKeyboardPort$Fake();
    transfers = FakeOutboxTransfers();
  });

  tearDown(() async {
    await keyboard.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Dependencies> pumpApp(WidgetTester tester) async {
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        outboxTransfers: transfers,
        seed: seed,
        // No plugin channel: a test lets real time pass.
        mediaLibrary: () => null,
      ),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(dependencies.inject(App(softKeyboard: keyboard)));
    await settle(tester);
    source = dependencies.account.outbox.chat(chat).source!;
    return dependencies;
  }

  Future<void> sendFromComposer(WidgetTester tester, String text) async {
    // The composer's field is a leaf package's type, which a host does not
    // name.
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'ComposerField',
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    tester.testTextInput.enterText(text);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>(ChatComposerActions.primary)),
    );
    await settle(tester);
  }

  OutgoingMessage outgoing(Dependencies dependencies) {
    final id = transfers.requests.last.idempotencyKey!;
    return dependencies.account.outbox.outbox.byClientMessageId(
      chat,
      ClientMessageId(id),
    )!;
  }

  // A message's body is painted, not a text widget: its bubble is found by
  // the message it draws.
  Finder bubbleOf(String text) => find.byWidgetPredicate(
    (widget) => switch (widget) {
      MessageBubble(message: ChatMessage$User(:final content)) =>
        content.contains(text),
      _ => false,
    },
  );

  PlannedSend photo(String id) =>
      PlannedSend.single(AttachItems.photo(id), form: SendForm.media);

  const prepared = PreparedMedia(
    kind: PreparedKind.photo,
    path: '/p1.jpg',
    isOriginal: false,
    byteSize: 100,
  );

  testWidgets('a text sent at the tail shows its row and reaches sent', (
    tester,
  ) async {
    final dependencies = await pumpApp(tester);

    await sendFromComposer(tester, 'hello outbox');

    expect(bubbleOf('hello outbox'), findsOneWidget);
    expect(outgoing(dependencies).status, const OutgoingStatus.sent());
    expect(outgoing(dependencies).position, history);
    expect(source.newestKnownId, history, reason: 'no twin from the echo');
    expect(source.identityOf!(source.getMessage(history)!), isNull);
  });

  testWidgets('a peer posting during an upload rebases the row with no twin '
      'and no jump', (tester) async {
    final dependencies = await pumpApp(tester);
    LabBackend(
      dependencies.account,
    ).server!.script(chat, ChatServerScript.peer);

    dependencies.account.outbox
        .chat(chat)
        .sendPlanned(
          [photo('p1')],
          bodies: ['an outgoing photo'],
          prepared: {const AttachItemId('p1'): prepared},
        );
    await settle(tester);
    final bubble = bubbleOf('an outgoing photo');
    final before = tester.getRect(bubble);
    expect(outgoing(dependencies).status, const OutgoingStatus.uploading());

    // The armed peer posts a moment after the upload starts.
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);

    expect(bubbleOf('A peer replies'), findsOneWidget);
    expect(outgoing(dependencies).position, history + 1);
    expect(
      tester.getRect(bubble).bottom,
      moreOrLessEquals(before.bottom, epsilon: 0.5),
      reason: 'at the tail the outgoing bubble keeps its place',
    );

    transfers.setState(
      transfers.jobs.single.id,
      const PublishJobState.publishing(),
    );
    await settle(tester);

    expect(outgoing(dependencies).status, const OutgoingStatus.sent());
    expect(bubbleOf('an outgoing photo'), findsOneWidget);
    expect(source.newestKnownId, history + 1);
  });

  testWidgets('a peer the server stored first is delivered below the sent '
      'message, which stays where it was sent', (tester) async {
    final dependencies = await pumpApp(tester);
    LabBackend(
      dependencies.account,
    ).server!.script(chat, ChatServerScript.conflict);

    await sendFromComposer(tester, 'after a conflict');

    expect(outgoing(dependencies).status, const OutgoingStatus.sent());
    expect(outgoing(dependencies).position, history);
    expect(bubbleOf('A peer was first'), findsOneWidget);
    expect(bubbleOf('after a conflict'), findsOneWidget);
  });

  testWidgets('a rejection shows the message failed', (tester) async {
    final dependencies = await pumpApp(tester);
    LabBackend(
      dependencies.account,
    ).server!.script(chat, ChatServerScript.reject);

    await sendFromComposer(tester, 'rejected one');

    expect(
      outgoing(dependencies).status,
      const OutgoingStatus.failed(OutgoingFailure.rejected('demo.rejected')),
    );
    expect(bubbleOf('rejected one'), findsOneWidget);
  });

  testWidgets("the chat's debug tools open the outbox debug panel on the "
      'chat', (tester) async {
    final dependencies = await pumpApp(tester);
    LabBackend(
      dependencies.account,
    ).server!.script(chat, ChatServerScript.reject);
    await sendFromComposer(tester, 'kept in the tail');

    await tester.tap(find.byKey(ChatHeader.menuKey));
    await settle(tester);
    await tester.tap(find.byKey(ChromeMenuRow.keyOf('debug')));
    await settle(tester);
    await tester.tap(
      find.byKey(ChatDebugSheet.toolKey(ChatDebugToolId.outbox)),
    );
    await settle(tester);

    final panel = tester.widget<OutboxDebugPanel>(
      find.byType(OutboxDebugPanel),
    );
    expect(panel.chatId, chat);
    expect(
      panel.actions,
      same((dependencies.lab.debugTools! as DebugTools$Lab).outboxActions),
    );
    // The tail's rows are below the actions.
    final row = find.byKey(
      OutboxDebugPanel.rowKey(outgoing(dependencies).clientMessageId),
    );
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find
          .descendant(
            of: find.byType(OutboxDebugPanel),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(row, findsOneWidget);
    expect(find.textContaining('kept in the tail'), findsNothing);
    expectChromeText(tester, within: find.byType(OutboxDebugPanel));
  });

  testWidgets('after a restart pendingFor restores the rows', (tester) async {
    final first = await pumpApp(tester);
    first.account.outbox
        .chat(chat)
        .sendPlanned(
          [photo('p1')],
          bodies: ['sent before the restart'],
          prepared: {const AttachItemId('p1'): prepared},
        );
    await settle(tester);
    final clientMessageId = transfers.requests.single.idempotencyKey!;
    await tester.pumpWidget(const SizedBox());
    first.dispose();
    await tester.pump();

    // The next run: the engine's journal, the history as the server has it.
    // The unsent message opens its chat as the app starts, in real time, and
    // the screen shows what that open bound.
    final dependencies = await pumpApp(tester);
    await SyncedChatList.until(
      tester,
      'the message of the run before',
      () => tester.any(bubbleOf('sent before the restart')),
    );

    final restored = dependencies.account.outbox.outbox.byClientMessageId(
      chat,
      ClientMessageId(clientMessageId),
    )!;
    expect(restored.status, const OutgoingStatus.uploading());
    expect(restored.position, history);
    expect(bubbleOf('sent before the restart'), findsOneWidget);
    expect(find.byType(ChatScrollView), findsOneWidget);
  });
}
