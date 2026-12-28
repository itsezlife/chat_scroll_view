/// The demo's deletes through the action log, its outbox and its in-process
/// server: a delete takes the row out at once, waits out a network cut,
/// outlives a restart (the row stays hidden), is dropped silently on a
/// refusal; a message still sending is cancelled instead, and a pending
/// edit of a deleted message never goes.
///
/// **Seam:** `AppOutbox.chat(...)` bound to a generated chat, over
/// `FakeOutboxTransfers` (the engine's jobs, which outlive a run) and one
/// `ChatServer$Fake`; `networkCut` is the debug panel's switch.
library;

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');
  const history = 20;

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late ValueNotifier<bool> cut;
  late GeneratedChatDataSource source;

  AppOutbox outboxOver() =>
      TestOutbox.over(transfers, server: server, networkCut: cut);

  Future<OutboxChat> open(AppOutbox demo, GeneratedChatDataSource on) {
    final bound = demo.chat(chat);
    return bound.bind(on).restore().then((_) => bound);
  }

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    cut = ValueNotifier(false);
    source = GeneratedChatDataSource(messageCount: history);
  });

  bool stored(int serverId) =>
      server.history(chat).any((message) => message.id == serverId);

  // The action jobs still on their way.
  List<PublishJobSnapshot> actionJobs() => [
    for (final job in transfers.jobs)
      if (job.publisher == ChatActions.publisherId &&
          switch (job.state) {
            PublishJobState$Completed() => false,
            _ => true,
          })
        job,
  ];

  // Lets the held action jobs go once the network is back, as the engine
  // does when its hold ends.
  void networkBack() {
    cut.value = false;
    for (final job in actionJobs()) {
      transfers.setState(job.id, const PublishJobState.publishing());
    }
  }

  // A sent text at local id [history].
  Future<OutboxChat> sentText(AppOutbox demo) async {
    final bound = await open(demo, source);
    bound.sendText('before');
    await pumpEventQueue();
    expect(bound.binding.deliveryOf(history), isNot(DeliveryMark.clock));
    return bound;
  }

  test('a sent message deleted leaves the chat at once and the server '
      'deletes it', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    final serverId = bound.binding.serverIdOf(history);

    bound.binding.deleteMessages([history]);
    expect(source.getMessage(history), isNull);
    await pumpEventQueue();
    expect(stored(serverId), isFalse);
    expect(actionJobs(), isEmpty);
  });

  test('with the network cut the delete waits, survives a restart with the '
      'row hidden, and is applied once the network is back', () async {
    final demo = outboxOver();
    final bound = await sentText(demo);
    final serverId = bound.binding.serverIdOf(history);
    cut.value = true;

    bound.binding.deleteMessages([history]);
    await pumpEventQueue();
    expect(source.getMessage(history), isNull);
    expect(stored(serverId), isTrue);
    await demo.dispose();

    // The next run, still cut off: the server's copy comes back with the
    // history, and the pending delete hides it again.
    final again = GeneratedChatDataSource(messageCount: history);
    final restarted = outboxOver();
    addTearDown(restarted.dispose);
    await open(restarted, again);
    await pumpEventQueue();
    expect(stored(serverId), isTrue);
    expect([
      for (var id = history; id <= history + 2; id++)
        if (again.getMessage(id) != null) id,
    ], isEmpty);

    networkBack();
    await pumpEventQueue();
    expect(stored(serverId), isFalse);
    expect(actionJobs(), isEmpty);
  });

  test('a refused delete is dropped silently: the row stays gone here, the '
      'server keeps the message', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    final serverId = bound.binding.serverIdOf(history);
    server.script(chat, ChatServerScript.rejectDelete);

    bound.binding.deleteMessages([history]);
    await pumpEventQueue();
    expect(source.getMessage(history), isNull);
    expect(stored(serverId), isTrue);
    expect(demo.actions.pendingIn(chat), isEmpty);
  });

  test('a message of the shipped history deleted offline is kept deleted by '
      'the server once the network is back', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await open(demo, source);
    cut.value = true;

    bound.binding.deleteMessages([3]);
    await pumpEventQueue();
    expect(server.historyChanges(chat).isDeleted(3), isFalse);

    networkBack();
    await pumpEventQueue();
    expect(server.historyChanges(chat).isDeleted(3), isTrue);
  });

  test('a message still sending deleted: its send is cancelled and no '
      'delete reaches the server', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await open(demo, source);
    cut.value = true;
    bound.sendText('unsent');
    await pumpEventQueue();
    expect(bound.binding.isSendingAt(history), isTrue);

    bound.binding.deleteMessages([history]);
    await pumpEventQueue();
    expect(source.getMessage(history), isNull);
    expect(actionJobs(), isEmpty);
    expect(demo.actions.pendingIn(chat), isEmpty);
  });

  test('a message under a pending edit deleted: the edit never goes, the '
      'delete does', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    final serverId = bound.binding.serverIdOf(history);
    cut.value = true;
    bound.edit(history, 'after');
    await pumpEventQueue();
    expect(bound.binding.isEditPendingAt(history), isTrue);

    bound.binding.deleteMessages([history]);
    expect(
      demo.edits.pendingIn(chat),
      isEmpty,
      reason: 'the edit is cancelled',
    );

    networkBack();
    await pumpEventQueue();
    expect(stored(serverId), isFalse);
    expect(
      server.history(chat).map((message) => message.body),
      isNot(contains('after')),
    );
  });
}
