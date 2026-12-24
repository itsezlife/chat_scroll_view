import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:attach_model/attach_model.dart' show SendForm;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

import '../support/note_payload_codec.dart';
import '../support/outgoing_messages.dart';
import '../support/sends.dart';

/// Edits that bring media, over the real transfer engine: the step × event
/// table of `ChatEdits` (ADR 048 amendment "edits that carry media"), one
/// test per cell that can happen, then restarts, bursts and the versions let
/// go.
///
/// A [Note]'s text names the version of the message, its media included:
/// `photo-a` is the message with photo a.
void main() {
  const chat = ChatId('c1');
  const sent = EditTarget.sent(42);
  const before = Note(text: 'before');
  const photoA = Note(text: 'photo-a');
  const photoB = Note(text: 'photo-b');
  const caption = Note(text: 'photo-a, a new caption');
  const item = MediaItemId('m1');

  late UploadsHarness harness;
  late FakeMediaPreparation preparation;
  late FakeUploadTransport uploads;
  late _Edits server;
  late List<EditSettlement<Note>> settled;
  late List<EditLetGo<Note>> letGo;
  late ChatEdits<Note> edits;

  ChatEdits<Note> over(Transfers transfers) {
    final outbox = ChatOutbox<Note>(
      transfers: OutboxTransfers.of(transfers),
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: fakeIdStrategyOf,
      onSent: (_) {},
      rowOf: fakeRowOf,
      clientMessageIds: clientMessageIdsFrom(),
    );
    final edits = outbox.edits<Note>(
      codec: const NotePayloadCodec(),
      fold: (payload, edit) => edit,
      onSettled: settled.add,
      onLetGo: letGo.add,
    )..registerSender(server);
    addTearDown(edits.dispose);
    addTearDown(outbox.dispose);
    return edits;
  }

  setUp(() async {
    server = _Edits()..hold = true;
    settled = [];
    letGo = [];
    preparation = FakeMediaPreparation();
    uploads = FakeUploadTransport(holdParts: true);
    final files = FakeUploadSourceFiles();
    for (var i = 0; i < 20; i++) {
      files.put('/prepared/$i', size: 100);
    }
    harness = await UploadsHarness.open(
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [uploads],
      preparation: preparation,
      files: files,
      wait: (_) async {},
    );
    addTearDown(() => harness.transfers.dispose());
    edits = over(harness.transfers);
  });

  OutgoingSendItem photoItem(String id) =>
      sendItemOf(photo(id), SendForm.media);

  PendingEditOutcome editMedia(Note edit, String id) => edits.edit(
    chat,
    sent,
    edit: edit,
    base: before,
    items: {item: photoItem(id)},
  );

  PendingEditOutcome editText(Note edit) =>
      edits.edit(chat, sent, edit: edit, base: before);

  var prepared = 0;
  Future<void> finishPreparing() async {
    preparation.pending.single.complete(
      PreparedMedia(
        kind: PreparedKind.photo,
        path: '/prepared/${prepared++ % 20}',
        isOriginal: false,
        byteSize: 100,
      ),
    );
    await pumpEventQueue();
  }

  Future<void> finishUploading() async {
    uploads.ack(0);
    await pumpEventQueue();
  }

  Future<List<PublishJobSnapshot>> jobs() async => [
    for (final job in await harness.transfers.watchJobs().first)
      if (job.state is! PublishJobState$Completed) job,
  ];

  Future<List<TransferJob>> transferring() async => [
    for (final job in await harness.transfers.watch().first)
      if (job.state
          case TransferState$Queued() ||
              TransferState$Running() ||
              TransferState$Paused())
        job,
  ];

  /// Nothing of an edit is left behind: no job, no preparation running, no
  /// upload.
  Future<void> expectNothingLeft() async {
    await pumpEventQueue();
    expect(await jobs(), isEmpty);
    expect(preparation.pending, isEmpty);
    expect(await transferring(), isEmpty);
    expect(edits.isPending(chat, sent), isFalse);
  }

  void expectBack(TypeMatcher<EditSettlement<Note>> how) {
    expect(settled.single, how);
    expect(settled.single.pending.base, before);
    expect(server.applied, isEmpty);
  }

  /// Brings an edit with photo a to [step].
  Future<void> reach(_Step step) async {
    expect(editMedia(photoA, 'a'), PendingEditOutcome.queued);
    await pumpEventQueue();
    if (step == _Step.preparing) return;
    await finishPreparing();
    if (step == _Step.uploading) return;
    await finishUploading();
    expect(server.waiting, hasLength(1));
    if (step == _Step.inCall) return;
    server
      ..hold = false
      ..reachable = false
      ..answer(const OutgoingEditAnswer.unreachable());
    harness.transfers.connectivityChanged(online: false);
    await pumpEventQueue();
    expect(edits.isPending(chat, sent), isTrue);
  }

  Future<void> comeOnline() async {
    server
      ..hold = false
      ..reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
  }

  /// Lets every step left go through.
  Future<void> finish() async {
    for (var i = 0; i < 4; i++) {
      if (preparation.pending.isNotEmpty) await finishPreparing();
      if (uploads.held.isNotEmpty) await finishUploading();
    }
    if (server.waiting.isNotEmpty) {
      server.answer(const OutgoingEditAnswer.applied());
    }
    await comeOnline();
    for (var i = 0; i < 4; i++) {
      if (preparation.pending.isNotEmpty) await finishPreparing();
      if (uploads.held.isNotEmpty) await finishUploading();
    }
    await pumpEventQueue();
  }

  test('prepared, uploaded and applied as one: the text and the uploaded '
      'media are in one call', () async {
    await reach(_Step.preparing);
    expect(edits.pendingOf(chat, sent)!.edit, photoA);
    expect(server.requests, isEmpty);
    await finishPreparing();
    expect(server.requests, isEmpty);
    await finishUploading();

    final request = server.requests.single;
    expect(request.edit, photoA);
    expect(request.items.keys, [item]);
    expect(request.items[item]!.key, mediaKeyOf('a'));
    expect(request.items[item]!.file, isNotNull);
    expect(settled, isEmpty);

    server.answer(const OutgoingEditAnswer.applied());
    await pumpEventQueue();
    expect(settled.single, isA<EditSettlement$Applied<Note>>());
    expect(server.applied, ['photo-a']);
    await expectNothingLeft();
  });

  group('the preparation or the upload fails:', () {
    test('preparing: back to the base, told once', () async {
      await reach(_Step.preparing);
      preparation.last.fail();
      await pumpEventQueue();
      expectBack(isA<EditSettlement$Rejected<Note>>());
      await expectNothingLeft();
    });

    test('uploading: a failed upload brings back the version before, told '
        'once', () async {
      await reach(_Step.uploading);
      uploads.reject(0, const UploadTransportException('refused'));
      await pumpEventQueue();
      expectBack(isA<EditSettlement$Rejected<Note>>());
      await expectNothingLeft();
    });
  });

  group('the server answers the call:', () {
    test('refused: back to the base, told once', () async {
      await reach(_Step.inCall);
      server.answer(const OutgoingEditAnswer.rejected('too_old'));
      await pumpEventQueue();
      expectBack(
        isA<EditSettlement$Rejected<Note>>().having(
          (settled) => settled.code,
          'code',
          'too_old',
        ),
      );
      await expectNothingLeft();
    });

    test('its uploads are lost: they go up again once, a second time is a '
        'refusal', () async {
      await reach(_Step.inCall);
      server.answer(OutgoingEditAnswer.reuploadItems({item}));
      await pumpEventQueue();
      expect(settled, isEmpty);
      expect(edits.isPending(chat, sent), isTrue);
      await finishUploading();
      expect(server.requests, hasLength(2));
      expect({for (final request in server.requests) request.id}, hasLength(1));

      server.answer(OutgoingEditAnswer.reuploadItems({item}));
      await pumpEventQueue();
      expectBack(isA<EditSettlement$Rejected<Note>>());
      await expectNothingLeft();
    });
  });

  group('Cancel editing:', () {
    for (final step in [_Step.preparing, _Step.uploading, _Step.waiting]) {
      test('${step.name}: back to the base at once', () async {
        await reach(step);
        expect(edits.cancel(chat, sent), PendingEditCancelOutcome.cancelled);
        expect(edits.cancel(chat, sent), PendingEditCancelOutcome.none);
        await comeOnline();
        expectBack(isA<EditSettlement$Cancelled<Note>>());
        await expectNothingLeft();
      });
    }

    for (final applied in [true, false]) {
      test('in its call, the server ${applied ? 'applied' : 'refused'} it: '
          '${applied ? 'too late' : 'cancelled'}', () async {
        await reach(_Step.inCall);
        expect(edits.cancel(chat, sent), PendingEditCancelOutcome.pending);
        server.answer(
          applied
              ? const OutgoingEditAnswer.applied()
              : const OutgoingEditAnswer.rejected('no'),
        );
        await pumpEventQueue();
        expect(
          settled.single,
          applied
              ? isA<EditSettlement$Applied<Note>>()
              : isA<EditSettlement$Cancelled<Note>>(),
        );
        await expectNothingLeft();
      });
    }

    for (final step in [_Step.preparing, _Step.uploading]) {
      test('${step.name}, on the cell: the same as Cancel editing', () async {
        await reach(step);
        final job = (await jobs()).single;
        harness.transfers.publishJob(job.id)!.removeItem('$item');
        await pumpEventQueue();
        expectBack(isA<EditSettlement$Cancelled<Note>>());
        await expectNothingLeft();
      });
    }
  });

  group('another edit with media:', () {
    for (final step in [_Step.preparing, _Step.uploading, _Step.waiting]) {
      test('${step.name}: takes its place, and nothing of the first is '
          'left', () async {
        await reach(step);
        expect(editMedia(photoB, 'b'), PendingEditOutcome.replaced);
        await pumpEventQueue();
        expect(await jobs(), hasLength(1));
        expect(edits.pendingOf(chat, sent)!.base, before);
        await finish();
        expect(server.applied, ['photo-b']);
        expect(settled.single, isA<EditSettlement$Applied<Note>>());
        await expectNothingLeft();
      });
    }

    test('in its call: queued behind it, and refused goes back to it once it '
        'is applied', () async {
      await reach(_Step.inCall);
      expect(editMedia(photoB, 'b'), PendingEditOutcome.queued);
      await pumpEventQueue();
      await finishPreparing();
      await finishUploading();
      expect(server.requests, hasLength(1), reason: 'one line per message');

      server.answer(const OutgoingEditAnswer.applied());
      await pumpEventQueue();
      expect(settled, isEmpty);
      server.answer(const OutgoingEditAnswer.rejected('no'));
      await pumpEventQueue();
      expect(settled.single, isA<EditSettlement$Rejected<Note>>());
      expect(settled.single.pending.base, photoA);
      await expectNothingLeft();
    });

    test('in its call, which is refused: the later one stands alone', () async {
      await reach(_Step.inCall);
      editMedia(photoB, 'b');
      await pumpEventQueue();
      server.answer(const OutgoingEditAnswer.rejected('no'));
      await finish();
      expect(server.applied, ['photo-b']);
      expect(settled.single, isA<EditSettlement$Applied<Note>>());
    });
  });

  group('a text edit:', () {
    for (final step in [_Step.preparing, _Step.uploading]) {
      test('${step.name}: the same upload goes on with the new text', () async {
        await reach(step);
        expect(editText(caption), PendingEditOutcome.replaced);
        expect(edits.pendingOf(chat, sent)!.edit, caption);
        expect(await jobs(), hasLength(1));
        await finish();
        expect(preparation.handles, hasLength(1));
        expect(uploads.opens, hasLength(1));
        expect(server.applied, ['photo-a, a new caption']);
        expect(server.requests.last.items.keys, [item]);
        expect(settled.single, isA<EditSettlement$Applied<Note>>());
      });
    }

    for (final step in [_Step.inCall, _Step.waiting]) {
      test('${step.name}: goes behind it, both applied in order', () async {
        await reach(step);
        expect(editText(caption), PendingEditOutcome.queued);
        await finish();
        expect(server.applied, ['photo-a', 'photo-a, a new caption']);
        expect(server.requests.last.items, isEmpty);
        expect(settled.single, isA<EditSettlement$Applied<Note>>());
        await expectNothingLeft();
      });
    }

    test('in its call, which is refused: both go, told once', () async {
      await reach(_Step.inCall);
      editText(const Note(text: 'photo-a, a typo'));
      expect(editText(caption), PendingEditOutcome.replaced);
      server.answer(const OutgoingEditAnswer.rejected('no'));
      await pumpEventQueue();
      expect(server.requests, hasLength(1));
      expectBack(isA<EditSettlement$Rejected<Note>>());
      expect(settled.single.pending.edit, caption);
      await expectNothingLeft();
    });

    test('behind one that waits for the server, then Cancel editing: both '
        'go', () async {
      await reach(_Step.waiting);
      editText(caption);
      expect(edits.cancel(chat, sent), PendingEditCancelOutcome.cancelled);
      await comeOnline();
      expectBack(isA<EditSettlement$Cancelled<Note>>());
      await expectNothingLeft();
    });
  });

  group('restart:', () {
    for (final killed in [true, false]) {
      for (final step in _Step.values) {
        test('${step.name}, ${killed ? 'killed' : 'closed'}: the edit is read '
            'back with its base and applied once', () async {
          await reach(step);
          await harness.settle();
          server.waiting.clear();
          final id = edits.pendingOf(chat, sent)!.id;
          if (killed) {
            await harness.kill();
          } else {
            await edits.dispose();
            await harness.restart();
          }
          uploads.dropHeld();
          edits = over(harness.transfers);
          final restored = (await edits.pendingFor(chat)).single;
          expect(restored.id, id);
          expect(restored.edit, photoA);
          expect(restored.base, before);

          await finish();
          expect(server.applied, ['photo-a']);
          expect(server.requests.last.items.keys, [item]);
          expect(settled.single, isA<EditSettlement$Applied<Note>>());
          await expectNothingLeft();
        });
      }
    }

    test('refused after a restart: back to the base', () async {
      await reach(_Step.uploading);
      await harness.settle();
      await harness.kill();
      uploads.dropHeld();
      edits = over(harness.transfers);
      await edits.pendingFor(chat);
      await pumpEventQueue();
      await finishUploading();
      server.answer(const OutgoingEditAnswer.rejected('no'));
      await pumpEventQueue();
      expectBack(isA<EditSettlement$Rejected<Note>>());
    });

    test('the upload failed while the chat was closed: told once when it '
        'opens', () async {
      await reach(_Step.uploading);
      await harness.settle();
      await harness.kill();
      uploads.dropHeld();
      await pumpEventQueue();
      uploads.reject(0, const UploadTransportException('refused'));
      await pumpEventQueue();
      edits = over(harness.transfers);
      expect(await edits.pendingFor(chat), isEmpty);
      expectBack(isA<EditSettlement$Rejected<Note>>());
      await expectNothingLeft();
    });

    test('a text edit still depends on the media edit before it', () async {
      await reach(_Step.waiting);
      editText(caption);
      await harness.settle();
      await harness.kill(online: false);
      edits = over(harness.transfers);
      expect((await edits.pendingFor(chat)).single.edit, caption);
      server
        ..reachable = true
        ..rejectNext = true;
      harness.transfers.connectivityChanged(online: true);
      await pumpEventQueue();
      expectBack(isA<EditSettlement$Rejected<Note>>());
      await expectNothingLeft();
    });

    test('the base an applied edit left is kept over a restart', () async {
      await reach(_Step.inCall);
      editMedia(photoB, 'b');
      await pumpEventQueue();
      server.answer(const OutgoingEditAnswer.applied());
      await pumpEventQueue();
      await harness.settle();
      await harness.kill();
      edits = over(harness.transfers);
      expect((await edits.pendingFor(chat)).single.base, photoA);
    });
  });

  test(
    'a burst of edits leaves one job, one upload, the last one applied',
    () async {
      for (var i = 0; i < 8; i++) {
        editMedia(Note(text: 'photo-$i'), '$i');
        if (i.isOdd) await pumpEventQueue();
        if (i == 3) await finishPreparing();
      }
      await pumpEventQueue();
      expect(await jobs(), hasLength(1));
      expect(preparation.pending, hasLength(1));
      expect(await transferring(), isEmpty);
      await finish();
      expect(server.applied, ['photo-7']);
      expect(settled.single, isA<EditSettlement$Applied<Note>>());
      expect(settled.single.pending.base, before);
      await expectNothingLeft();
    },
  );

  group('versions let go:', () {
    test('told once no job on its way names them', () async {
      await reach(_Step.inCall);
      server.answer(const OutgoingEditAnswer.rejected('no'));
      while (letGo.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(await jobs(), isEmpty);
      expect(settled, hasLength(1));
    });

    /// Each as `<let go>, kept <still in use>`.
    List<String> versions() => [
      for (final one in letGo)
        '${one.content.text}, kept '
            '${({for (final used in one.inUse) used.text}.toList()..sort()).join(' ')}',
    ];

    test('nothing while an edit is on its way; the old version once it is '
        'applied', () async {
      await reach(_Step.inCall);
      expect(letGo, isEmpty);
      server.answer(const OutgoingEditAnswer.applied());
      await pumpEventQueue();
      expect(versions(), ['before, kept photo-a']);
    });

    test('a replaced edit, the base and the new one still in use', () async {
      await reach(_Step.uploading);
      editMedia(photoB, 'b');
      expect(versions(), ['photo-a, kept before photo-b']);
    });

    test('a refused edit, after the message went back', () async {
      await reach(_Step.uploading);
      uploads.reject(0, const UploadTransportException('refused'));
      await pumpEventQueue();
      expect(versions(), ['photo-a, kept before']);
    });

    test('a cancelled edit', () async {
      await reach(_Step.preparing);
      edits.cancel(chat, sent);
      expect(versions(), ['photo-a, kept before']);
    });
  });

  test('an edit back to media the server has uploads nothing', () async {
    edits.edit(
      chat,
      sent,
      edit: photoB,
      base: before,
      items: {item: photoItem('remote-b')},
    );
    await pumpEventQueue();
    expect(uploads.opens, isEmpty);
    expect(server.requests.single.items[item]!.isRemote, isTrue);
  });
}

/// The steps of an edit with media.
enum _Step { preparing, uploading, inCall, waiting }

extension on FakeUploadTransport {
  /// Forgets the parts a dead run left waiting.
  void dropHeld() {
    [...held].forEach(reject);
  }
}

/// An edit server: applies each edit once per edit id; [hold] keeps each
/// call waiting until [answer].
final class _Edits implements OutgoingEditSender<Note> {
  bool reachable = true;
  bool rejectNext = false;
  bool hold = false;

  final List<OutgoingEditRequest<Note>> requests = [];
  final List<String> applied = [];
  final Set<EditId> _seen = {};
  final List<(OutgoingEditRequest<Note>, Completer<OutgoingEditAnswer>)>
  waiting = [];

  void answer(OutgoingEditAnswer answer) {
    final (request, completer) = waiting.removeAt(0);
    if (answer case OutgoingEditAnswer$Applied()) _apply(request);
    completer.complete(answer);
  }

  void _apply(OutgoingEditRequest<Note> request) {
    if (_seen.add(request.id)) applied.add(request.edit.text);
  }

  @override
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<Note> request) async {
    requests.add(request);
    if (hold) {
      final completer = Completer<OutgoingEditAnswer>();
      waiting.add((request, completer));
      return completer.future;
    }
    if (rejectNext) {
      rejectNext = false;
      return const OutgoingEditAnswer.rejected('too_old');
    }
    if (!reachable) return const OutgoingEditAnswer.unreachable();
    _apply(request);
    return const OutgoingEditAnswer.applied();
  }
}
