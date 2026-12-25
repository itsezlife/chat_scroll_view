import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

/// The time an outgoing row shows, over the in-process server.
///
/// | The row | Shows |
/// | --- | --- |
/// | sending, the clock unsynced | the device's time |
/// | sending, after an answer of a server 5 min ahead | the server's time |
/// | sending, the chat's newest message dated after the clock | that message's date |
/// | sent | the date the server stored it at |
/// | sent past midnight, stamped before it | the next day |
/// | still sending below a row confirmed later than its stamp | raised to that row's date |
/// | put back after a restart | the time it was stamped with |
void main() {
  const chat = ChatId('c1');
  const history = 20;
  const ahead = Duration(minutes: 5);

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late AppOutbox demo;
  late GeneratedChatDataSource source;
  late DateTime device;
  late Duration elapsed;
  late ValueNotifier<bool> cut;

  OutgoingClock clock() =>
      OutgoingClock(deviceNow: () => device, elapsed: () => elapsed);

  void run(Duration by) {
    device = device.add(by);
    elapsed += by;
  }

  AppOutbox outboxOver(FakeOutboxTransfers transfers, {OutgoingClock? of}) =>
      TestOutbox.over(
        transfers,
        server: server,
        clock: of ?? clock(),
        networkCut: cut,
        latency: AccountMessages$Fake.defaultLatency,
      );

  Future<OutboxChat> openChat() async {
    final bound = demo.chat(chat);
    await bound.bind(source).restore();
    return bound;
  }

  void setUpAt(DateTime at, {Duration serverAhead = ahead}) {
    device = at;
    elapsed = Duration.zero;
    cut = ValueNotifier(true);
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(
      seed: TestAccount.seed,
      peerDelay: Duration.zero,
      now: () => device.add(serverAhead),
    );
    demo = outboxOver(transfers);
    source = GeneratedChatDataSource(messageCount: history);
  }

  tearDown(() async {
    await demo.dispose();
  });

  DateTime createdAt(int id) => source.getMessage(id)!.createdAt;

  /// The network comes back for the [index]th send's job alone: it
  /// publishes, the others stay held.
  Future<void> publish(int index) async {
    cut.value = false;
    transfers.setState(
      transfers.jobs[index].id,
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
    cut.value = true;
  }

  test('sending, a row shows the device\'s time until a server answer '
      'teaches the clock; then the server\'s time', () async {
    setUpAt(DateTime.utc(2026, 12, 1, 12));
    final bound = await openChat();

    bound.sendText('one');
    await pumpEventQueue();
    expect(createdAt(history), DateTime.utc(2026, 12, 1, 12).toLocal());

    await publish(0);
    expect(demo.clock.isSynced, isTrue);
    expect(
      createdAt(history),
      DateTime.utc(2026, 12, 1, 12, 5).toLocal(),
      reason: 'the confirmed row takes the server date',
    );

    run(const Duration(seconds: 30));
    bound.sendText('two');
    expect(
      createdAt(history + 1),
      DateTime.utc(2026, 12, 1, 12, 5, 30).toLocal(),
    );
  });

  test('the server clock offset (debug) moves the dates the server answers '
      'with: a server 5 min behind the device pulls the clock back on the '
      'first answer', () async {
    setUpAt(DateTime.utc(2026, 12, 1, 12), serverAhead: Duration.zero);
    server.clockOffset.value = const Duration(minutes: -5);
    final bound = await openChat();

    bound.sendText('one');
    await pumpEventQueue();
    expect(createdAt(history), DateTime.utc(2026, 12, 1, 12).toLocal());

    await publish(0);
    expect(createdAt(history), DateTime.utc(2026, 12, 1, 11, 55).toLocal());

    expect(demo.clock.now(), DateTime.utc(2026, 12, 1, 11, 55));

    run(const Duration(minutes: 6));
    bound.sendText('two');
    expect(
      createdAt(history + 1),
      DateTime.utc(2026, 12, 1, 12, 1).toLocal(),
      reason: 'stamped by the server clock, not the device (12:06)',
    );
  });

  test('a row is never dated before the chat\'s newest message', () async {
    setUpAt(DateTime.utc(2025, 12, 30));
    final bound = await openChat();
    source.upsertMessages(
      await source.fetchRange(fromId: history - 1, toId: history - 1),
    );
    final newest = createdAt(history - 1);
    expect(newest.isAfter(device), isTrue, reason: 'the history is later');

    bound.sendText('hello');
    expect(createdAt(history), newest);
  });

  test('a row stamped before midnight and stored after it moves under the '
      'next day, and the row still sending below it is raised', () async {
    final evening = DateTime(2026, 12, 1, 23, 59, 59, 900);
    setUpAt(evening, serverAhead: const Duration(milliseconds: 500));
    final bound = await openChat();

    bound
      ..sendText('one')
      ..sendText('two');
    await pumpEventQueue();
    expect(createdAt(history).day, 1);
    expect(createdAt(history + 1).day, 1);

    await publish(0);

    expect(createdAt(history), DateTime(2026, 12, 2, 0, 0, 0, 400));
    expect(createdAt(history).day, 2);
    expect(
      createdAt(history + 1),
      DateTime(2026, 12, 2, 0, 0, 0, 400),
      reason: 'still sending, never older than the row above it',
    );
  });

  test('a row put back after a restart shows the time it was stamped '
      'with', () async {
    setUpAt(DateTime.utc(2026, 12, 1, 12));
    await openChat();
    demo.chat(chat).sendText('hello');
    await pumpEventQueue();
    await demo.dispose();

    run(const Duration(hours: 1));
    source = GeneratedChatDataSource(messageCount: history);
    demo = outboxOver(transfers);
    await openChat();

    expect(createdAt(history), DateTime.utc(2026, 12, 1, 12).toLocal());
  });
}
