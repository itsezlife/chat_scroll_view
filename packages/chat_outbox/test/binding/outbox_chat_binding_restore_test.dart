import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../support/binding_host.dart';
import '../support/note_payload_codec.dart';

/// One chat's binding across restarts and beside account sync: which row
/// shows which server message, and that none shows twice.
void main() {
  late BindingHost host;

  setUp(() {
    host = BindingHost();
    addTearDown(host.close);
  });

  group('a restart under local ids', () {
    test(
      'stored messages come back at their rows, a failed one between them',
      () async {
        await host.open();
        await host.sendStored('a', 90);
        await host.sendFailed('b');
        await host.sendStored('c', 91);
        await host.arrive(95, 'peer');
        expect(host.rows, {3: 'a', 4: 'b', 5: 'c', 6: 'peer'});

        await host.restart();

        expect(host.rows, {3: 'a', 4: 'b', 5: 'c', 6: 'peer'});
        expect(host.binding.isFailedAt(4), isTrue);
        expect(host.binding.serverIdOf(5), 91);
        expect(host.binding.clientMessageIdAt(3), 'cm1');
        expect(host.binding.clientMessageIdAt(6), isNull);
      },
    );

    test('a stored message with no kept row goes to the end', () async {
      await host.open();
      await host.sendStored('a', 90);
      host.store(95, 'while away');
      await host.restart();
      expect(host.rows, {3: 'a', 4: 'while away'});
      await host.restart();
      expect(host.rows, {3: 'a', 4: 'while away'});
    });

    test(
      'a send the server stored but never answered shows once, sent',
      () async {
        await host.open();
        host.sender.answerWith(const OutgoingSendAnswer.unreachable());
        final id = host.send('a');
        await pumpEventQueue();
        host.store(90, 'a', clientMessageId: id);

        await host.restart();

        expect(host.rows, {3: 'a'});
        expect(host.binding.isSendingAt(3), isFalse);
        expect(host.binding.serverIdOf(3), 90);
      },
    );

    test(
      'a pending edit shows again, and a pending delete stays hidden',
      () async {
        await host.open();
        await host.sendStored('a', 90);
        await host.sendStored('b', 91);
        host.binding
          ..edit(3, const Note(text: 'edited'))
          ..deleteMessages([4, 1]);
        await pumpEventQueue();

        await host.restart();

        expect(host.rows, {3: 'edited'});
        expect(host.binding.isEditPendingAt(3), isTrue);
        expect(host.source.getMessage(1), isNull);
      },
    );

    test('an applied delete forgets the row it had', () async {
      await host.open();
      await host.sendStored('a', 90);
      host.actionSender.script.add(const ChatActionAnswer.applied());
      host.binding.deleteMessages([3]);
      await pumpEventQueue();
      expect(host.ids.kept[chat], isEmpty);
    });

    test('a restore runs once, however many opens ask', () async {
      await host.open();
      await (host.binding.restore(), host.binding.restore()).wait;
      expect(host.history.reads, [null]);
    });

    test('ids that cannot be read are never written over', () async {
      await host.open();
      await host.sendStored('a', 90);
      await host.sendFailed('b');
      await host.sendStored('c', 91);
      await host.close();
      final diagnostics = RecordingDiagnostics.install();
      host.ids.readFailure = Exception('disk');

      await host.open();
      await host.arrive(95, 'peer');

      expect(host.rows.values, unorderedEquals(['a', 'b', 'c', 'peer']));
      expect(host.ids.kept[chat], {90: 3, 91: 5});
      expect(diagnostics.whereOp(OutboxOp.idsReadFailed), hasLength(1));
    });

    test('a write that failed is made good by the next change', () async {
      await host.open();
      host.ids.writeFailure = Exception('disk');
      await host.sendStored('a', 90);
      expect(host.ids.kept, isEmpty);
      host.ids.writeFailure = null;
      await host.sendStored('b', 91);
      expect(host.ids.kept[chat], {90: 3, 91: 4});
    });

    test('a history that cannot be read keeps the ids, and the next restore '
        'reads it again', () async {
      await host.open();
      await host.sendStored('a', 90);
      await host.sendStored('b', 91);
      await host.close();
      host.history.failure = Exception('no cache');
      await host.open();
      expect(host.rows, isEmpty);
      await host.sendStored('c', 92);
      expect(host.ids.kept[chat], {91: 4, 92: 3});

      host.history.failure = null;
      await host.binding.restore();
      await pumpEventQueue();
      expect(host.rows, {3: 'c', 4: 'b', 5: 'a'});
      expect(host.ids.kept[chat], {90: 5, 91: 4, 92: 3});
    });

    test('a change heard during the restore waits for it', () async {
      await host.open();
      await host.sendStored('a', 90);
      await host.close();
      await host.open(restore: false);
      final gate = Completer<void>();
      host.history.gate = gate.future;
      final restored = host.binding.restore();
      await pumpEventQueue();
      host.history.gate = null;
      await host.arrive(95, 'peer');
      expect(host.rows, isEmpty);
      gate.complete();
      await restored;
      await pumpEventQueue();
      expect(host.rows, {3: 'a', 4: 'peer'});
    });

    test('a send stored before the ids were read is kept after all', () async {
      await host.open(restore: false);
      final gate = Completer<void>();
      host.ids.gate = gate.future;
      final restored = host.binding.restore();
      await host.sendStored('a', 90);
      expect(host.ids.kept, isEmpty);
      gate.complete();
      await restored;
      await pumpEventQueue();
      expect(host.ids.kept[chat], {90: 3});
    });

    test(
      'an answer after the history settled the message moves nothing',
      () async {
        await host.open();
        host.sender.answerWith(const OutgoingSendAnswer.unreachable());
        final id = host.send('a');
        await pumpEventQueue();
        host.store(90, 'a', clientMessageId: id);
        await host.restart();

        host.sender.answerWith(
          const OutgoingSendAnswer.sent(serverMessageId: 90),
        );
        host.transfers.setState(
          host.transfers.jobs.single.id,
          const PublishJobState.publishing(),
        );
        await pumpEventQueue();

        expect(host.rows, {3: 'a'});
        expect(host.binding.serverIdOf(3), 90);
        expect(host.ids.kept[chat], {90: 3});
      },
    );

    test('the end during a restore leaves the source alone', () async {
      await host.open();
      await host.sendStored('a', 90);
      await host.close();
      await host.open(restore: false);
      final gate = Completer<void>();
      host.history.gate = gate.future;
      final restored = host.binding.restore();
      await pumpEventQueue();
      host.binding.dispose();
      gate.complete();
      await restored;
      expect(host.rows, isEmpty);
    });
  });

  group('account sync under local ids', () {
    test("a peer's message goes above the rows still sending", () async {
      await host.open();
      host.sender.answerWith(const OutgoingSendAnswer.unreachable());
      host.send('mine');
      await host.arrive(95, 'peer');
      expect(host.rows, {3: 'peer', 4: 'mine'});
      expect(host.binding.isSendingAt(4), isTrue);
      expect(host.history.reads.last, {95});
    });

    test('the echo of a sent or sending message adds no row', () async {
      await host.open();
      final sent = await host.sendStored('a', 90);
      await host.arrive(90, 'a', clientMessageId: sent);
      host.sender.answerWith(const OutgoingSendAnswer.unreachable());
      final sending = host.send('b');
      await host.arrive(91, 'b', clientMessageId: sending);
      expect(host.rows, {3: 'a', 4: 'b'});
    });

    test(
      'a failed message the server stored is settled by its echo, once',
      () async {
        await host.open();
        final id = await host.sendFailed('a');
        await host.arrive(90, 'a', clientMessageId: id);
        expect(host.rows.values, ['a']);
        final row = host.rows.keys.single;
        expect(host.binding.isFailedAt(row), isFalse);
        expect(host.binding.serverIdOf(row), 90);
        expect(host.binding.clientMessageIdAt(row), id);
      },
    );

    test("another device's send is placed, and edited under one name across "
        'a restart', () async {
      await host.open();
      await host.arrive(
        90,
        'elsewhere',
        clientMessageId: const ClientMessageId('other'),
      );
      expect(host.rows, {3: 'elsewhere'});
      host.binding.edit(3, const Note(text: 'edited'));
      await pumpEventQueue();
      await host.restart();
      expect(host.rows, {3: 'edited'});
      expect(host.binding.isEditPendingAt(3), isTrue);
    });

    test('a delete takes the mapped row', () async {
      await host.open();
      await host.arrive(95, 'peer');
      host.server.append([
        const SyncUpdate.deleteMessages(CachedChatId('c1'), [95]),
      ]);
      await pumpEventQueue();
      expect(host.rows, isEmpty);
    });

    test('a history too long places what is stored and tells its listeners '
        'after', () async {
      host.server.putChat(
        ChatSummary(chat: const CachedChatId('c1'), title: 't'),
      );
      await host.open();
      final rowsWhenStale = <Map<int, String>>[];
      host.binding.addHistoryStaleListener(() => rowsWhenStale.add(host.rows));
      host
        ..store(95, 'x')
        ..store(96, 'y')
        ..append(95, 'x', live: false)
        ..append(96, 'y', live: false);
      host.server
        ..tooLongPast = 1
        ..resubscribe();
      await pumpEventQueue();
      expect(rowsWhenStale, [
        {3: 'x', 4: 'y'},
      ]);
    });

    test('reactions the server changed are told by server id, their rows '
        'there; a row the host changes keeps its message', () async {
      await host.open();
      host
        ..store(95, 'x')
        ..append(95, 'x');
      await pumpEventQueue();
      final heard = <(int, int?)>[];
      host.binding.addReactedListener((messages) {
        for (final id in messages) {
          heard.add((id, host.binding.rowOfServer(id)));
        }
      });
      host.server.append([
        for (final id in [95, 3])
          SyncUpdate.messageReactions(const CachedChatId('c1'), id, null),
      ]);
      await pumpEventQueue();
      expect(heard, unorderedEquals([(95, 3), (3, null)]));

      host.binding.replaceRow(NoteRow(3, 'reacted'), reason: 'reactions');
      expect(host.rows, {3: 'reacted'});
      expect(host.binding.rowOfServer(95), 3);

      host.binding.replaceRow(NoteRow(50, 'nowhere'), reason: 'reactions');
      expect(host.rows, {3: 'reacted'});
    });

    test('messages opened, here or on another device, are told by server id, '
        'their rows there', () async {
      await host.open();
      host
        ..store(95, 'x')
        ..append(95, 'x');
      await pumpEventQueue();
      final at = DateTime.utc(2026, 1, 1, 12);
      final heard = <(int, int?, DateTime?)>[];
      void listener(Map<int, DateTime?> messages) {
        for (final MapEntry(key: id, value: at) in messages.entries) {
          heard.add((id, host.binding.rowOfServer(id), at));
        }
      }

      host.binding.addOpenedListener(listener);
      host.server.append([
        SyncUpdate.contentOpened(const CachedChatId('c1'), const [
          95,
          3,
        ], at: at),
      ]);
      await pumpEventQueue();
      expect(heard, unorderedEquals([(95, 3, at), (3, null, at)]));

      heard.clear();
      host.binding.removeOpenedListener(listener);
      host.server.append([
        const SyncUpdate.contentOpened(CachedChatId('c1'), [96]),
      ]);
      await pumpEventQueue();
      expect(heard, isEmpty);
    });

    test('a read further elsewhere is told; this device\'s own mark is not, '
        'after a restart too', () async {
      host.server.putChat(
        ChatSummary(chat: const CachedChatId('c1'), title: 't'),
      );
      await host.open();
      final heard = <int>[];
      host.binding
        ..addReadElsewhereListener(heard.add)
        ..markRead(5)
        ..flushActions();
      void read(int maxId) => host.server.append([
        SyncUpdate.readInbox(
          const CachedChatId('c1'),
          maxId: maxId,
          stillUnread: 0,
        ),
      ]);
      read(5);
      await pumpEventQueue();
      expect(heard, isEmpty);
      read(6);
      await pumpEventQueue();
      expect(heard, [6]);

      host.binding
        ..markRead(8)
        ..flushActions();
      await pumpEventQueue();
      await host.restart();
      host.binding.addReadElsewhereListener(heard.add);
      read(8);
      await pumpEventQueue();
      expect(heard, [6]);
    });
  });

  test('without account sync a delivered message is placed once', () async {
    await host.open(followSync: false);
    final peer = OutboxStoredMessage(NoteRow(95, 'peer'));
    await (host.binding.deliver(peer), host.binding.deliver(peer)).wait;
    expect(host.rows, {3: 'peer'});
  });

  group("under the server's ids", () {
    setUp(() {
      host = BindingHost(serverIds: true);
      addTearDown(host.close);
    });

    test(
      'rows sit at the ids the server gives, the source loads the rest',
      () async {
        await host.open();
        host.send('a');
        await pumpEventQueue();
        expect(host.sender.requests.single.proposedId, 3);
        expect(host.rows, {3: 'a'});
        expect(host.binding.serverIdOf(3), 3);
        expect(host.binding.rowOfReadMark(2), 2);
        await host.arrive(4, 'peer');
        expect(host.rows, {3: 'a'});
        expect(host.history.reads, isEmpty);
        expect(host.ids.kept, isEmpty);
      },
    );

    test('a pending edit of an own message shows again once the source holds '
        'its row after a restart', () async {
      await host.open();
      host.send('a');
      await pumpEventQueue();
      host.binding.edit(3, const Note(text: 'edited'));
      await pumpEventQueue();
      await host.restart();
      host.source.insertMessage(NoteRow(3, 'a', sender: 'me'));
      await pumpEventQueue();
      expect(host.textAt(3), 'edited');
      expect(host.binding.isEditPendingAt(3), isTrue);
    });

    test('the echo of a send its answer confirmed first makes no row, and '
        'is reported matched', () async {
      await host.open();
      host.sender.answerWith(const OutgoingSendAnswer.sent(serverMessageId: 3));
      final id = host.send('a');
      await pumpEventQueue();
      final diagnostics = RecordingDiagnostics.install();

      await host.binding.deliver(
        OutboxStoredMessage(NoteRow(3, 'a'), clientMessageId: id),
      );

      expect(host.rows, {3: 'a'});
      expect([
        for (final event in diagnostics.events) event.op,
      ], contains(OutboxOp.echoMatched));
    });

    test('a delivery is placed as it comes with nothing under way, and '
        'after a restore that is', () async {
      await host.open(restore: false);
      final restored = host.binding.restore();
      final early = host.binding.deliver(
        OutboxStoredMessage(NoteRow(4, 'early')),
      );
      expect(host.source.getMessage(4), isNull);
      await (restored, early).wait;
      expect(host.source.getMessage(4), isNotNull);

      final late = host.binding.deliver(
        OutboxStoredMessage(NoteRow(5, 'late')),
      );
      expect(host.source.getMessage(5), isNotNull);
      await late;
    });

    test('a message the tail passed while its call was out takes the slot '
        'it left', () async {
      await host.open();
      final answer = Completer<OutgoingSendAnswer<Note>>();
      host.sender.answerBy((_) => answer.future);
      host.send('mine');
      await pumpEventQueue();
      await host.binding.deliver(OutboxStoredMessage(NoteRow(4, 'peer')));
      answer.complete(const OutgoingSendAnswer.sent(serverMessageId: 3));
      await pumpEventQueue();
      expect(host.rows, {3: 'mine', 4: 'peer'});
    });
  });
}
