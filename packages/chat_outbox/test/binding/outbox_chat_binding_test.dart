import 'dart:async';
import 'dart:ui' show Rect;

import 'package:attach_model/attach_model.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatMutation;
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../support/binding_host.dart';
import '../support/note_payload_codec.dart';
import '../support/sends.dart';

/// One chat's binding in one run: sends, retries, deletes and edits over the
/// rows, under local ids (history at rows 0–2, so the first send is row 3).
void main() {
  late BindingHost host;

  setUp(() {
    host = BindingHost();
    addTearDown(host.close);
  });

  group('sending', () {
    test('a send shows its row at once, tells its phases and becomes the '
        'confirmed row at the server id it maps', () async {
      await host.open();
      final phases = <OutboxSendPhase>[];
      host.binding.addSendPhaseListener((_, phase) => phases.add(phase));
      host.sender.answerWith(
        const OutgoingSendAnswer.sent(serverMessageId: 90),
      );

      final id = host.send('hi');

      expect(host.rows, {3: 'hi'});
      expect(host.binding.isSendingAt(3), isTrue);
      expect(host.binding.deliveryOf(3), DeliveryMark.clock);
      await pumpEventQueue();
      expect(phases, [OutboxSendPhase.started, OutboxSendPhase.sent]);
      expect(host.binding.isSendingAt(3), isFalse);
      expect(host.binding.deliveryOf(3), DeliveryMark.sent);
      expect(host.binding.serverIdOf(3), 90);
      expect(host.binding.rowOfReadMark(90), 3);
      expect(host.binding.clientMessageIdAt(3), id);
      expect(host.source.identityOf!(host.source.getMessage(3)!), isNull);
    });

    test(
      'a take shows its row at once, dated and phased as any send',
      () async {
        await host.open();
        final phases = <OutboxSendPhase>[];
        host.binding.addSendPhaseListener((_, phase) => phases.add(phase));
        DateTime? stamped;

        final message = host.binding.sendTake(
          const OutgoingTake.voice(
            file: OutgoingTakeFile.finished('/takes/v.ogg', byteSize: 1),
            duration: Duration(seconds: 1),
          ),
          payload: (item, sentAt) {
            stamped = sentAt;
            return Note(text: '${item.kind.value} ${item.id}');
          },
          itemOf: (take) => OutgoingSendItem(
            localKey: localKeyOf('take'),
            mediaKey: mediaKeyOf('take'),
            source: const PublishSource.remote(),
          ),
          atBottom: true,
          origin: const Rect.fromLTWH(1, 2, 3, 3),
        )!;

        expect(
          host.outbox.takeSendOrigin(message.items.single.id),
          const Rect.fromLTWH(1, 2, 3, 3),
        );
        expect(host.rows, {3: 'voice ${message.items.single.id}'});
        expect(stamped, host.now);
        expect(host.binding.deliveryOf(3), DeliveryMark.clock);
        await pumpEventQueue();
        expect(phases, [OutboxSendPhase.started, OutboxSendPhase.sent]);
      },
    );

    test('a status change ticks deliveryChanges, and so does the others\' '
        'read point, by the server id', () async {
      await host.open();
      await host.sendStored('hi', 90);
      var ticks = 0;
      host.binding.deliveryChanges.addListener(() => ticks++);

      host.receipts.moveReadPoint(chat, 89);
      expect(host.binding.deliveryOf(3), DeliveryMark.sent);
      host.receipts.moveReadPoint(chat, 90);

      expect(ticks, 2);
      expect(host.binding.deliveryOf(3), DeliveryMark.read);
    });

    test('the marks follow the kind of chat the host sets later, and tell '
        'of it', () async {
      await host.open();
      await host.sendStored('hi', 90);
      var ticks = 0;
      host.binding.deliveryChanges.addListener(() => ticks++);

      host.binding.delivery = DeliveryChat.self;
      host.binding.delivery = DeliveryChat.self;

      expect(ticks, 1);
      expect(host.binding.deliveryOf(3), DeliveryMark.read);
    });

    test('the confirmed row takes the date the server stored it at, and a '
        'row still waiting below it is raised to it', () async {
      await host.open();
      final answer = Completer<OutgoingSendAnswer<Note>>();
      final stored = DateTime.utc(2026, 1, 3);
      host.sender
        ..answerBy((_) => answer.future)
        ..answerWith(const OutgoingSendAnswer.unreachable());
      host
        ..send('first')
        ..send('second');
      await pumpEventQueue();
      expect(host.source.getMessage(4)!.createdAt, host.now);

      answer.complete(
        OutgoingSendAnswer.sent(serverMessageId: 90, serverDate: stored),
      );
      await pumpEventQueue();

      expect(host.source.getMessage(3)!.createdAt, stored);
      expect(host.source.getMessage(4)!.createdAt, stored);
      expect(host.binding.isSendingAt(4), isTrue);
    });

    test(
      'a send is never stamped before the newest confirmed message',
      () async {
        host.now = DateTime.utc(2025);
        await host.open();
        DateTime? stamped;
        host.binding.send(
          const PlannedSend.text(RichText.plain('hi')),
          payload: (sentAt) {
            stamped = sentAt;
            return const Note(text: 'hi');
          },
        );
        expect(stamped, DateTime.utc(2026));
      },
    );

    test(
      'a refused send makes no row and the denied listeners hear it',
      () async {
        await host.open();
        final denied = <CapabilityAction>[];
        host.binding.addDeniedListener((action, _) => denied.add(action));
        host.sender.answerWith(
          const OutgoingSendAnswer.denied(
            CapabilityAction.sendText,
            DenialReason.everyone(),
          ),
        );
        host.send('no');
        await pumpEventQueue();

        expect(denied, [CapabilityAction.sendText]);
        expect(host.binding.isFailedAt(3), isTrue);
      },
    );

    test(
      'where the list was at the send decides how its row appears, once',
      () async {
        await host.open();
        host.send('hi', atBottom: true);

        OutgoingAppearance? ask() =>
            host.binding.appearanceAt(3, atBottom: false, reduceMotion: false);

        expect(ask()?.form, OutgoingAppearanceForm.slideUp);
        expect(ask(), isNull);
        expect(
          host.binding.appearanceAt(0, atBottom: true, reduceMotion: false),
          isNull,
        );
      },
    );

    test('an item dropped from an album leaves its row', () async {
      await host.open();
      host.binding.send(
        PlannedSend.group([photo('a'), photo('b')], form: SendForm.media),
        payload: (_) => const Note(text: 'album'),
      );
      final row = host.source.getMessage(3)! as NoteRow;
      expect(row.items, hasLength(2));

      expect(
        host.binding.cancelItemAt(3, row.items.first),
        OutgoingCancelOutcome.itemDropped,
      );

      expect((host.source.getMessage(3)! as NoteRow).items, [row.items.last]);
      expect(host.binding.isSendingAt(3), isTrue);
    });
  });

  group('sends in turn', () {
    OutboxStagedSend<Note> staged(
      String text, [
      Future<void> Function()? ready,
    ]) => OutboxStagedSend(
      PlannedSend.text(RichText.plain(text)),
      payload: (_) => Note(text: text),
      ready: ready,
    );

    test('each goes once its work is done, one after another', () async {
      await host.open();
      final first = Completer<void>();
      final accepted = <OutgoingMessage>[];
      final done = host.binding.sendInTurn([
        staged('a', () => first.future),
        staged('b'),
      ], onAccepted: (message, _) => accepted.add(message));
      await pumpEventQueue();
      expect(host.rows, isEmpty);

      first.complete();
      expect(await done, accepted);
      expect(host.rows, {3: 'a', 4: 'b'});
    });

    test('work that fails or takes too long holds nothing back', () async {
      await host.open();
      await host.binding.sendInTurn([
        staged('failed', () => Future.error(StateError('no preview'))),
        staged('late', () => Completer<void>().future),
      ], wait: const Duration(milliseconds: 5));
      expect(host.rows, {3: 'failed', 4: 'late'});
    });

    test('a message sent with no list open appears by the list that '
        'builds it', () async {
      await host.open();
      await host.binding.sendInTurn([staged('a')], atBottom: () => null);

      expect(
        host.binding.appearanceAt(3, atBottom: true, reduceMotion: false)?.form,
        OutgoingAppearanceForm.slideUp,
      );
    });

    test('a message whose turn comes after the end is not sent', () async {
      await host.open();
      final gate = Completer<void>();
      final done = host.binding.sendInTurn([staged('a', () => gate.future)]);
      host.binding.dispose();
      gate.complete();
      expect(await done, [null]);
      expect(host.transfers.requests, isEmpty);
    });
  });

  group('capabilities', () {
    test('a screen closing after another opened takes only its own away', () {
      final first = FakeChatCapabilitiesSource(const ChatCapabilities());
      final second = FakeChatCapabilitiesSource(const ChatCapabilities());
      return host.open().then((_) {
        final leaveFirst = host.binding.followCapabilities(first);
        final leaveSecond = host.binding.followCapabilities(second);
        leaveFirst();
        leaveFirst();
        expect(host.binding.capabilities, same(second));
        leaveSecond();
        expect(host.binding.capabilities, isNull);
      });
    });
  });

  group('failed, retry, delete', () {
    test('a failed message stays, a retry goes to the end, a delete shifts '
        'nothing', () async {
      await host.open();
      await host.sendFailed('a');
      await host.sendStored('b', 90);
      await host.sendFailed('c');
      await host.sendStored('d', 91);
      expect(host.rows, {3: 'a', 4: 'b', 5: 'c', 6: 'd'});

      expect(host.binding.deleteOutgoingAt(5), OutgoingCancelOutcome.cancelled);
      expect(host.rows, {3: 'a', 4: 'b', 6: 'd'});

      host.sender.answerWith(
        const OutgoingSendAnswer.sent(serverMessageId: 92),
      );
      expect(await host.binding.retryAt(3), OutgoingRetryOutcome.retried);
      await pumpEventQueue();
      expect(host.rows, {4: 'b', 6: 'd', 7: 'a'});
      expect(host.binding.serverIdOf(7), 92);
    });

    test('a retry tells the send start again', () async {
      await host.open();
      final id = await host.sendFailed('a');
      final phases = <OutboxSendPhase>[];
      host.binding.addSendPhaseListener((_, phase) => phases.add(phase));
      await host.binding.retry(id);
      await pumpEventQueue();
      expect(phases, [OutboxSendPhase.started, OutboxSendPhase.sent]);
    });

    test('while a lost source is asked for, a burst of retries is dropped; '
        'none given retries nothing', () async {
      await host.open();
      final message = host.binding.send(
        PlannedSend.single(photo('a'), form: SendForm.media),
        payload: (_) => const Note(text: 'photo'),
      )!;
      host.transfers.setState(
        host.transfers.jobs.single.id,
        const PublishJobState.failed(
          stage: PublishStage.upload,
          reason: PublishFailureReason('sourceLost'),
          retryable: false,
        ),
      );
      await pumpEventQueue();
      expect(
        host.outbox.byClientMessageId(chat, message.clientMessageId)?.status,
        const OutgoingStatus.failed(OutgoingFailure.sourceLost()),
      );
      var asked = 0;
      final answer = Completer<Map<MediaItemId, SourceBytes>?>();
      Future<Map<MediaItemId, SourceBytes>?> ask(OutgoingMessage failed) {
        expect(failed.clientMessageId, message.clientMessageId);
        asked++;
        return answer.future;
      }

      final first = host.binding.retryAt(3, sourcesFor: ask);
      await pumpEventQueue();
      expect(
        await host.binding.retryAt(3, sourcesFor: ask),
        OutgoingRetryOutcome.dropped,
      );
      answer.complete(null);
      expect(await first, isNull);
      expect(asked, 1);
      expect(host.binding.isFailedAt(3), isTrue);
    });

    test(
      'another row is neither retried nor deleted as an outgoing one',
      () async {
        await host.open();
        expect(await host.binding.retryAt(1), isNull);
        expect(host.binding.deleteOutgoingAt(1), isNull);
      },
    );
  });

  group('deletes', () {
    test(
      'a sent message leaves now and its delete waits for the server',
      () async {
        await host.open();
        await host.sendStored('a', 90);
        host.binding.deleteMessages([1, 3]);

        expect(host.rows, isEmpty);
        expect(host.source.getMessage(1), isNull);
        await pumpEventQueue();
        expect(host.actionSender.actions, [
          const ChatAction.delete(EditTarget.sent(1), forEveryone: true),
          const ChatAction.delete(
            EditTarget.outgoing(ClientMessageId('cm1')),
            forEveryone: true,
          ),
        ]);
      },
    );

    test('a message on its way is cancelled, with no action', () async {
      await host.open();
      host.sender.answerWith(const OutgoingSendAnswer.unreachable());
      host.send('a');
      await pumpEventQueue();
      host.binding.deleteMessages([3]);
      expect(host.rows, isEmpty);
      expect(host.actions.pendingIn(chat), isEmpty);
    });

    test('a pending edit is cancelled first', () async {
      await host.open();
      host.binding
        ..edit(1, const Note(text: 'edited'))
        ..deleteMessages([1]);
      expect(host.edits.pendingIn(chat), isEmpty);
      expect(host.source.getMessage(1), isNull);
    });

    test('a refetch that brings the row back hides it again', () async {
      await host.open();
      host.binding.deleteMessages([1]);
      host.source
        ..finalizeRemoval(1)
        ..upsertMessages([NoteRow(1, 'h1')]);
      await pumpEventQueue();
      expect(host.source.getMessage(1), isNull);
    });

    test('a cancelled message the server stored all the same is deleted, and '
        'its delivery shows no row', () async {
      await host.open();
      final answer = Completer<OutgoingSendAnswer<Note>>();
      host.sender.answerBy((_) => answer.future);
      final id = host.send('a');
      await pumpEventQueue();
      host.binding.deleteMessages([3]);
      answer.complete(const OutgoingSendAnswer.sent(serverMessageId: 90));
      await pumpEventQueue();
      final mutations = <ChatMutation>[];
      host.source.addMutationListener(mutations.add);
      await host.arrive(90, 'a', clientMessageId: id);

      expect(mutations, isEmpty);

      expect(host.rows, isEmpty);
      expect(host.actionSender.actions, [
        const ChatAction.delete(EditTarget.sent(90), forEveryone: true),
      ]);
    });

    test('that delete never takes the row of another message whose local id '
        'is the server id', () async {
      await host.open();
      final answer = Completer<OutgoingSendAnswer<Note>>();
      host.sender.answerBy((_) => answer.future);
      host.send('cancelled');
      await pumpEventQueue();
      host.binding.deleteMessages([3]);
      host.sender.answerWith(const OutgoingSendAnswer.unreachable());
      host.send('kept');
      expect(host.rows, {3: 'kept'});

      // The server's id of the cancelled one is the kept one's local id.
      answer.complete(const OutgoingSendAnswer.sent(serverMessageId: 3));
      await pumpEventQueue();

      expect(host.actions.pendingIn(chat), hasLength(1));
      expect(host.rows, {3: 'kept'});
    });
  });

  group('edits', () {
    test(
      'an edit shows at once with the clock, until the server applies it',
      () async {
        await host.open();
        final settled = <EditSettlement<Note>>[];
        host.binding.addEditSettledListener(settled.add);
        final answer = Completer<OutgoingEditAnswer>();
        host.editSender.script.add(answer.future);

        expect(
          host.binding.edit(1, const Note(text: 'new')),
          PendingEditOutcome.queued,
        );
        expect(host.textAt(1), 'new');
        expect(host.binding.isEditPendingAt(1), isTrue);
        expect(host.binding.deliveryOf(1), DeliveryMark.clock);

        await pumpEventQueue();
        answer.complete(const OutgoingEditAnswer.applied());
        await pumpEventQueue();
        expect(host.binding.isEditPendingAt(1), isFalse);
        expect(host.textAt(1), 'new');
        expect(settled.single, isA<EditSettlement$Applied<Note>>());
      },
    );

    test(
      'a refused edit takes the row back and the listeners hear it',
      () async {
        await host.open();
        final settled = <(EditSettlement<Note>, String?)>[];
        host.binding.addEditSettledListener(
          (settlement) => settled.add((settlement, host.textAt(1))),
        );
        host.editSender.script.add(const OutgoingEditAnswer.rejected('late'));
        host.binding.edit(1, const Note(text: 'new'));
        await pumpEventQueue();
        expect(settled.single.$1, isA<EditSettlement$Rejected<Note>>());
        expect(settled.single.$2, 'h1');
      },
    );

    test(
      'the newest edit wins, and a cancel goes back to the first text',
      () async {
        await host.open();
        host.binding
          ..edit(1, const Note(text: 'one'))
          ..edit(1, const Note(text: 'two'));
        expect(host.textAt(1), 'two');
        await pumpEventQueue();
        expect(
          host.binding.cancelEditAt(1),
          PendingEditCancelOutcome.cancelled,
        );
        expect(host.textAt(1), 'h1');
      },
    );

    test(
      'a refetch with the server text shows the pending edit again',
      () async {
        await host.open();
        host.binding.edit(1, const Note(text: 'new'));
        host.source.upsertMessages([NoteRow(1, 'h1')]);
        await pumpEventQueue();
        expect(host.textAt(1), 'new');
      },
    );

    test(
      'a cached history keeps the server text until the edit is applied',
      () async {
        await host.open();
        final answer = Completer<OutgoingEditAnswer>();
        host.editSender.script.add(answer.future);
        host.binding.edit(1, const Note(text: 'new'));
        await pumpEventQueue();
        final row = host.source.getMessage(1)!;
        expect(host.source.showsUnconfirmed!(row), isTrue);

        answer.complete(const OutgoingEditAnswer.applied());
        await pumpEventQueue();
        expect(host.source.showsUnconfirmed!(row), isFalse);
        expect(host.source.remembered, ['new']);
      },
    );

    test('an edit that brings media hands it to the server with the text, '
        'and is what is pending of the row until then', () async {
      await host.open();
      expect(
        host.binding.edit(
          1,
          const Note(text: 'new'),
          items: {
            const MediaItemId('m1'): sendItemOf(
              photo('remote-b'),
              SendForm.media,
            ),
          },
        ),
        PendingEditOutcome.queued,
      );
      final pending = host.binding.pendingEditAt(1);
      expect(pending?.edit, const Note(text: 'new'));
      expect(pending?.base, const Note(text: 'h1'));
      expect(host.binding.pendingEditAt(2), isNull);
      expect(host.binding.pendingEditAt(99), isNull);

      await pumpEventQueue();
      expect(host.editSender.requests.single.items.keys, [
        const MediaItemId('m1'),
      ]);
    });

    test('an item over the chat\'s file size is not taken, and the denied '
        'listeners hear it', () async {
      await host.open();
      final denied = <CapabilityAction>[];
      host.binding
        ..followCapabilities(
          FakeChatCapabilitiesSource(
            const ChatCapabilities(limits: ChatLimits(fileSize: 100)),
          ),
        )
        ..addDeniedListener((action, _) => denied.add(action));
      expect(host.binding.acceptsEditItem(photo('a', byteSize: 100)), isTrue);
      expect(denied, isEmpty);
      expect(host.binding.acceptsEditItem(photo('a', byteSize: 101)), isFalse);
      expect(denied, [CapabilityAction.sendPhoto]);
      host.binding.dispose();
      expect(host.binding.acceptsEditItem(photo('a', byteSize: 100)), isFalse);
    });

    test('a file is let go once: when neither a send of the chat nor the '
        'edit of its message is on its way', () async {
      await host.open();
      var idle = 0;
      host.binding.whenSettled(() => idle++);
      expect(idle, 1, reason: 'nothing is on its way');

      final edited = Completer<OutgoingEditAnswer>();
      host.editSender.script.add(edited.future);
      host.binding.edit(1, const Note(text: 'new'));
      var afterEdit = 0;
      var other = 0;
      host.binding
        ..whenSettled(() => afterEdit++, edited: 1)
        ..whenSettled(() => other++, edited: 2);
      await pumpEventQueue();
      expect(afterEdit, 0);
      expect(other, 1, reason: "another message's edit does not hold it");
      edited.complete(const OutgoingEditAnswer.applied());
      await pumpEventQueue();
      expect(afterEdit, 1);

      final sent = Completer<OutgoingSendAnswer<Note>>();
      host.sender.answerBy((_) => sent.future);
      host.send('a');
      var afterSend = 0;
      host.binding.whenSettled(() => afterSend++);
      await pumpEventQueue();
      expect(afterSend, 0);
      sent.complete(const OutgoingSendAnswer.sent(serverMessageId: 9));
      await pumpEventQueue();
      expect(afterSend, 1);
    });

    test('an unsent message and one with no content are not edited', () async {
      await host.open();
      await host.sendFailed('a');
      host.source.upsertMessages([NoteRow(1, 'locked')]);
      expect(host.binding.edit(3, const Note(text: 'x')), isNull);
      expect(host.binding.edit(1, const Note(text: 'x')), isNull);
      expect(host.edits.pendingIn(chat), isEmpty);
      expect(host.rows, {3: 'a'});
    });
  });

  group('read marks', () {
    test(
      'a mark at an unsent row names the newest stored one above it',
      () async {
        await host.open();
        await host.sendStored('a', 90);
        await host.sendFailed('b');
        expect(host.binding.serverReadMarkAt(4), 90);
        expect(host.binding.serverReadMarkAt(2), 2);
      },
    );

    test('a mark is pending until the server confirms it', () async {
      await host.open();
      host.binding
        ..markRead(2)
        ..flushActions();
      expect(host.binding.pendingReadMark, 2);
      await pumpEventQueue();
      expect(host.actionSender.actions, [const ChatAction.readMark(2)]);
    });
  });

  test('a disposed binding does nothing and tells nobody', () async {
    await host.open();
    final heard = <Object>[];
    host.binding
      ..addSendPhaseListener((_, phase) => heard.add(phase))
      ..addEditSettledListener(heard.add)
      ..addReadElsewhereListener(heard.add)
      ..addHistoryStaleListener(() => heard.add('stale'));
    host.sender.answerWith(const OutgoingSendAnswer.unreachable());
    host.send('a');
    heard.clear();

    host.binding
      ..dispose()
      ..dispose();

    expect(
      host.binding.send(
        const PlannedSend.text(RichText.plain('b')),
        payload: (_) => const Note(text: 'b'),
      ),
      isNull,
    );
    expect(host.binding.edit(1, const Note(text: 'x')), isNull);
    expect(host.binding.deleteOutgoingAt(3), isNull);
    host.binding
      ..deleteMessages([1])
      ..markRead(2)
      ..flushActions();
    await host.binding.restore();
    await host.arrive(95, 'late');
    expect(host.rows, {3: 'a'});
    expect(host.textAt(1), 'h1');
    expect(heard, isEmpty);
    expect(host.source.isDisposed, isFalse);
  });
}
