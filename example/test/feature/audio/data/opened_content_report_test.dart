/// What the user opened, on its way to the server: kept on the device first,
/// sent in batches, asked again when the server is back.
///
/// | The server | The ids |
/// | --- | --- |
/// | takes them | forgotten |
/// | not reached | kept, over a restart too, and sent as it is back |
/// | refuses them | forgotten: asking again would be refused again |
///
/// **Seam:** `OpenedContentReport` over a key-value store and an
/// `OpenedContentServer`.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/opened_content_report.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = CachedChatId('ada');

  late _Server server;
  late FakeKeyValueStore storage;

  setUp(() {
    server = _Server();
    storage = FakeKeyValueStore();
  });
  tearDown(() => server.reachable.dispose());

  OpenedContentReport make({String account = 'demo'}) => OpenedContentReport(
    server: server,
    reachable: server.reachable,
    storage: storage,
    account: account,
  );

  ContentOpenedReportContract.run(() {
    final server = _Server();
    final report = OpenedContentReport(
      server: server,
      reachable: server.reachable,
      storage: FakeKeyValueStore(),
      account: 'demo',
    );
    unawaited(report.load());
    return ContentOpenedReportHarness(
      report: report,
      delivered: (chat) async {
        await pumpEventQueue();
        return server.opened[chat] ?? const {};
      },
      link: ({required up}) => server.reachable.value = up,
      close: () {
        report.dispose();
        server.reachable.dispose();
      },
    );
  });

  test('what was opened offline is sent by the next run', () async {
    server.reachable.value = false;
    final first = make();
    await first.load();
    await first.opened(chat, const {3, 1});
    await pumpEventQueue();
    first.dispose();
    expect(server.opened, isEmpty);

    server.reachable.value = true;
    final next = make();
    addTearDown(next.dispose);
    await next.load();
    await pumpEventQueue();

    expect(server.opened, {
      chat: {1, 3},
    });
    final calls = server.calls;
    final last = make();
    addTearDown(last.dispose);
    await last.load();
    await pumpEventQueue();
    expect(server.calls, calls, reason: 'nothing is left to send');
  });

  test('a message waits from the play that opened it until the server '
      'answered', () async {
    server.reachable.value = false;
    final report = make();
    addTearDown(report.dispose);
    expect(report.waits(chat, 1), isTrue, reason: 'not read yet');
    await report.load();
    expect(report.waits(chat, 1), isFalse);

    final opened = report.opened(chat, const {1});
    expect(report.waits(chat, 1), isTrue, reason: 'on its way to be kept');
    await opened;
    expect(report.waits(chat, 1), isTrue);
    expect(report.waits(chat, 2), isFalse);

    server.reachable.value = true;
    await pumpEventQueue();
    expect(report.waits(chat, 1), isFalse);
  });

  test('one opened before the kept ones are read goes with them', () async {
    server.reachable.value = false;
    final first = make();
    await first.load();
    await first.opened(chat, const {1});
    first.dispose();
    server.reachable.value = true;

    final next = make();
    addTearDown(next.dispose);
    final opened = next.opened(chat, const {2});
    await next.load();
    await opened;
    await pumpEventQueue();

    expect(server.opened, {
      chat: {1, 2},
    });
  });

  test(
    'those opened while a call is out go in the next one, together',
    () async {
      final report = make();
      addTearDown(report.dispose);
      await report.load();
      server.hold = Completer();
      await report.opened(chat, const {1});
      await pumpEventQueue();
      await report.opened(chat, const {2});
      await report.opened(chat, const {3});
      server.hold!.complete();
      server.hold = null;
      await pumpEventQueue();

      expect(server.calls, 2);
      expect(server.opened[chat], {1, 2, 3});
    },
  );

  test('many go in calls of at most a hundred', () async {
    final report = make();
    addTearDown(report.dispose);
    await report.load();
    await report.opened(chat, {for (var id = 0; id < 250; id++) id});
    await pumpEventQueue();

    expect(server.calls, 3);
    expect(server.opened[chat], hasLength(250));
  });

  test('a refusal is not asked again, and holds back no other chat', () async {
    const other = CachedChatId('grace');
    server.refused.add(chat);
    final report = make();
    addTearDown(report.dispose);
    await report.load();
    await report.opened(chat, const {1});
    await report.opened(other, const {2});
    await pumpEventQueue();
    expect(server.opened, {
      other: {2},
    });

    final calls = server.calls;
    server.reachable
      ..value = false
      ..value = true;
    await pumpEventQueue();
    expect(server.calls, calls);
  });

  test('another account is not told', () async {
    server.reachable.value = false;
    final report = make();
    await report.load();
    await report.opened(chat, const {1});
    report.dispose();
    server.reachable.value = true;

    final other = make(account: 'other');
    addTearDown(other.dispose);
    await other.load();
    await pumpEventQueue();
    expect(server.opened, isEmpty);
  });

  test('ids that could not be kept fail, and are not sent', () async {
    final report = make();
    addTearDown(report.dispose);
    await report.load();
    storage.failure = Exception('full');
    await expectLater(report.opened(chat, const {1}), throwsException);
    await pumpEventQueue();
    expect(server.calls, 0);

    storage.failure = null;
    await report.opened(chat, const {1});
    await pumpEventQueue();
    expect(server.opened[chat], {1});
  });

  for (final kept in [
    '{',
    '{"chats":{}}',
    '{"account":"demo","chats":{"ada":1}}',
    '{"account":"demo","chats":{"ada":["1"]}}',
  ]) {
    test('a kept record that does not read is as none: $kept', () async {
      await storage.write(
        'opened_content',
        'messages',
        StoredValue(kept, version: 1),
      );
      final report = make();
      addTearDown(report.dispose);
      await report.load();
      await report.opened(chat, const {1});
      await pumpEventQueue();
      expect(server.opened, {
        chat: {1},
      });
    });
  }

  test('a link back while a call fails is not missed', () async {
    final report = make();
    addTearDown(report.dispose);
    await report.load();
    server
      ..drops = true
      ..hold = Completer();
    await report.opened(chat, const {1});
    await pumpEventQueue();
    server.reachable
      ..value = false
      ..value = true;
    server
      ..drops = false
      ..hold!.complete();
    await pumpEventQueue();
    expect(server.opened[chat], {1});
  });

  test(
    'a chat whose rows have ids of their own is told by the server\'s',
    () async {
      final report = OpenedContentReport(
        server: server,
        reachable: server.reachable,
        storage: storage,
        account: 'demo',
        serverIdsOf: (_, rows) => {for (final row in rows) row + 100},
      );
      addTearDown(report.dispose);
      await report.load();
      await report.opened(chat, const {1});
      await pumpEventQueue();
      expect(server.opened[chat], {101});
    },
  );
}

/// A server that keeps what it is told while [reachable].
final class _Server implements OpenedContentServer {
  final ValueNotifier<bool> reachable = ValueNotifier(true);
  final Map<CachedChatId, Set<int>> opened = {};
  final Set<CachedChatId> refused = {};
  Completer<void>? hold;

  /// The call that is out is lost.
  bool drops = false;
  int calls = 0;

  @override
  Future<void> open(CachedChatId chat, Set<int> messages) async {
    calls++;
    if (!reachable.value) throw const OpenedContentUnreachable();
    if (refused.contains(chat)) throw Exception('refused');
    final ids = {...messages};
    final lost = drops;
    await hold?.future;
    if (lost) throw const OpenedContentUnreachable();
    (opened[chat] ??= {}).addAll(ids);
  }
}
