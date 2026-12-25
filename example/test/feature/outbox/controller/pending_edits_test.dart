/// The demo's pending edits, through its outbox and its in-process server:
/// an edit shows at once with the clock and the edited mark, waits out a
/// network cut, outlives a restart, is reverted on a refusal (the chat
/// hears of it) or by Cancel editing, and an edit of a message the server
/// has not heard of yet goes with its send.
///
/// **Seam:** `AppOutbox.chat(...)` bound to a generated chat, over
/// `FakeOutboxTransfers` (the engine's jobs, which outlive a run) and one
/// `ChatServer$Fake`; `networkCut` is the debug panel's switch.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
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
  late int rejections;

  AppOutbox outboxOver() =>
      TestOutbox.over(transfers, server: server, networkCut: cut);

  Future<OutboxChat> open(AppOutbox demo, GeneratedChatDataSource on) {
    final bound = demo.chat(chat);
    final binding = bound.bind(on)
      ..addEditSettledListener((settlement) {
        if (settlement case EditSettlement$Rejected()) rejections++;
      });
    return binding.restore().then((_) => bound);
  }

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    cut = ValueNotifier(false);
    source = GeneratedChatDataSource(messageCount: history);
    rejections = 0;
  });

  ChatMessage$User rowAt(GeneratedChatDataSource of, int id) =>
      of.getMessage(id)! as ChatMessage$User;

  String storedBody(int id) =>
      server.history(chat).singleWhere((message) => message.id == id).body;

  // A sent text at local id history, server id [history].
  Future<OutboxChat> sentText(AppOutbox demo) async {
    final bound = await open(demo, source);
    bound.sendText('before');
    await pumpEventQueue();
    expect(bound.binding.deliveryOf(history), isNot(DeliveryMark.clock));
    return bound;
  }

  group('MessageEditCodec', () {
    const codec = MessageEditCodec();

    test('round-trips, edited or not', () {
      for (final edit in [
        const MessageEdit(body: 'a *b*'),
        MessageEdit(body: '', editedAt: DateTime.utc(2026, 12, 1, 9)),
      ]) {
        expect(codec.decode(codec.encode(edit)), edit);
      }
    });

    test('a missing or mistyped field throws a FormatException naming '
        'it', () {
      for (final (json, field) in [
        ('{}', 'body'),
        ('{"body": 1}', 'body'),
        ('{"body": "", "editedAt": "x"}', 'editedAt'),
      ]) {
        expect(
          () => codec.decode(Uint8List.fromList(utf8.encode(json))),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains(field),
            ),
          ),
        );
      }
      expect(
        () => codec.decode(Uint8List.fromList(utf8.encode('[]'))),
        throwsFormatException,
      );
    });
  });

  test('an edit shows at once, edited, with the clock until the server '
      'applies it', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);

    bound.edit(history, 'after');
    final row = rowAt(source, history);
    expect(row.content, 'after');
    expect(row.updatedAt, isNot(row.createdAt));
    expect(bound.binding.isEditPendingAt(history), isTrue);
    expect(bound.binding.deliveryOf(history), DeliveryMark.clock);

    await pumpEventQueue();
    expect(bound.binding.isEditPendingAt(history), isFalse);
    expect(bound.binding.deliveryOf(history), isNot(DeliveryMark.clock));
    expect(storedBody(bound.binding.serverIdOf(history)), 'after');
    expect(rowAt(source, history).content, 'after');
  });

  test('with the network cut the edit keeps its clock, survives a restart, '
      'and is applied once the network is back', () async {
    final demo = outboxOver();
    final bound = await sentText(demo);
    final serverId = bound.binding.serverIdOf(history);
    cut.value = true;

    bound.edit(history, 'after');
    await pumpEventQueue();
    expect(bound.binding.isEditPendingAt(history), isTrue);
    expect(storedBody(serverId), 'before');
    await demo.dispose();

    // The next run, still cut off: the edit is read back and shown again.
    final again = GeneratedChatDataSource(messageCount: history);
    final restarted = outboxOver();
    addTearDown(restarted.dispose);
    final reopened = await open(restarted, again);
    await pumpEventQueue();
    expect(reopened.binding.isEditPendingAt(history), isTrue);
    expect(rowAt(again, history).content, 'after');

    cut.value = false;
    final job = transfers.jobs.singleWhere(
      (job) => job.publisher == ChatEdits.publisherId,
    );
    transfers.setState(job.id, const PublishJobState.publishing());
    await pumpEventQueue();
    expect(storedBody(serverId), 'after');
    expect(reopened.binding.isEditPendingAt(history), isFalse);
  });

  test('a refused edit takes the row back and tells the chat', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    server.script(chat, ChatServerScript.rejectEdit);

    bound.edit(history, 'after');
    await pumpEventQueue();

    final row = rowAt(source, history);
    expect(row.content, 'before');
    expect(row.updatedAt, row.createdAt, reason: 'no longer edited');
    expect(rejections, 1);
    expect(bound.binding.isEditPendingAt(history), isFalse);
    expect(storedBody(bound.binding.serverIdOf(history)), 'before');
  });

  test('Cancel editing takes the row back, and nothing reaches the '
      'server', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    cut.value = true;
    bound.edit(history, 'after');
    await pumpEventQueue();

    expect(
      bound.binding.cancelEditAt(history),
      PendingEditCancelOutcome.cancelled,
    );
    expect(bound.binding.cancelEditAt(history), PendingEditCancelOutcome.none);
    expect(rowAt(source, history).content, 'before');
    expect(bound.binding.isEditPendingAt(history), isFalse);

    cut.value = false;
    await pumpEventQueue();
    expect(storedBody(bound.binding.serverIdOf(history)), 'before');
    expect(rejections, 0);
  });

  test('offline, a message under a pending edit shows the clock but is not '
      'on its way: its menu cancels the edit, and the row takes its text '
      'back at once', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    cut.value = true;
    bound.edit(history, 'after');
    await pumpEventQueue();

    expect(
      bound.binding.deliveryOf(history),
      DeliveryMark.clock,
      reason: 'clock',
    );
    // The menu reads these: a message on its way offers Cancel sending
    // (a delete of an unsent message), never Cancel editing.
    expect(bound.binding.isSendingAt(history), isFalse);
    expect(bound.binding.isFailedAt(history), isFalse);
    expect(bound.binding.isEditPendingAt(history), isTrue);

    expect(
      bound.binding.cancelEditAt(history),
      PendingEditCancelOutcome.cancelled,
    );
    expect(rowAt(source, history).content, 'before');
    expect(bound.binding.deliveryOf(history), isNot(DeliveryMark.clock));
  });

  test('a message under a pending edit is edited again: the newest edit '
      'shows, and a cancel goes back to the text before both', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await sentText(demo);
    cut.value = true;
    bound
      ..edit(history, 'first')
      ..edit(history, 'second');
    await pumpEventQueue();
    expect(rowAt(source, history).content, 'second');

    expect(
      bound.binding.cancelEditAt(history),
      PendingEditCancelOutcome.cancelled,
    );
    expect(rowAt(source, history).content, 'before');
  });

  test('a message whose items still upload is not edited: nothing is '
      'rewritten, no edit is queued', () async {
    final demo = outboxOver();
    addTearDown(demo.dispose);
    final bound = await open(demo, source);
    bound.sendPlanned(
      [PlannedSend.single(AttachItems.photo('p0'), form: SendForm.media)],
      bodies: ['caption'],
      prepared: {
        const AttachItemId('p0'): const PreparedMedia(
          kind: PreparedKind.photo,
          path: '/p0.jpg',
          isOriginal: false,
          byteSize: 100,
        ),
      },
    );
    await pumpEventQueue();
    expect(bound.binding.isSendingAt(history), isTrue);

    bound.edit(history, 'new caption');
    expect(bound.binding.isEditPendingAt(history), isFalse);
    final row = rowAt(source, history);
    expect(row.content, 'caption');
    expect(row.updatedAt, row.createdAt);
    expect(
      transfers.jobs.where((job) => job.publisher == ChatEdits.publisherId),
      isEmpty,
    );
  });
}
