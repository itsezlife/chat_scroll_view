import 'dart:convert';

import 'dart:ui' show Rect;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../support/sends.dart';

/// A recorded take sent as one job, its row drawn from a media item of the
/// same types as a received one.
void main() {
  const chat = ChatId('c1');
  final now = DateTime.utc(2026, 12, 26, 12);
  final waveform = Waveform.fromPeaks(const [0, 12, 31, 4]);

  late FakeOutboxTransfers transfers;
  late FakeOutgoingTail tail;
  late FakeChatCapabilitiesSource capabilities;
  late RecordingCapabilityFeedback feedback;
  late RecordingOutgoingSender<MediaItem> sender;
  late List<MediaItem> rows;
  late ChatOutbox<MediaItem> outbox;

  ChatOutbox<MediaItem> newOutbox() {
    final outbox = ChatOutbox<MediaItem>(
      transfers: transfers,
      codec: const _ItemPayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: (chatId) => SequentialServerIds(chatId: chatId, tail: tail),
      onSent: (_) {},
      rowOf: (message, item) {
        rows.add(item);
        return FakeTailMessage(message.position, message.clientMessageId);
      },
      capabilitiesOf: (_) => capabilities,
      feedbackOf: (_) => feedback,
      localKeyOf: (key) => ContentKey.document('local:$key'),
      clientMessageIds: clientMessageIdsFrom(),
      now: () => now,
    );
    addTearDown(outbox.dispose);
    return outbox;
  }

  setUp(() {
    transfers = FakeOutboxTransfers();
    tail = FakeOutgoingTail();
    capabilities = FakeChatCapabilitiesSource(const ChatCapabilities());
    feedback = RecordingCapabilityFeedback();
    sender = RecordingOutgoingSender();
    rows = [];
    outbox = newOutbox();
  });

  final voice = OutgoingTake.voice(
    file: const OutgoingTakeFile.finished('/takes/v.ogg', byteSize: 4000),
    duration: const Duration(seconds: 7),
    waveform: waveform,
    lifetime: MediaLifetime.once,
    mimeType: 'audio/ogg',
  );
  const round = OutgoingTake.round(
    file: OutgoingTakeFile.finished('/takes/r.mp4', byteSize: 90000),
    duration: Duration(seconds: 9),
    size: ContentSize(400, 400),
    mimeType: 'video/mp4',
  );

  PublishSource sourceOf(OutgoingTake take) => PublishSource.prepared(
    PreparedMedia(
      kind: PreparedKind.file,
      path: take.file.path,
      isOriginal: true,
      byteSize: take.file.byteSize ?? 0,
      duration: take.duration,
    ),
  );

  OutgoingMessage? send(
    OutgoingTake take, {
    MediaItemId? itemId,
    Rect? origin,
  }) => outbox.sendTake(
    chat,
    take,
    payload: (item) => item,
    itemOf: (take) => OutgoingSendItem(
      localKey: localKeyOf('take'),
      mediaKey: mediaKeyOf('take'),
      source: sourceOf(take),
    ),
    itemId: itemId,
    origin: origin,
  );

  test('its send origin is handed out once, to its one item', () {
    const circle = Rect.fromLTWH(300, 700, 82, 82);
    final id = send(voice, origin: circle)!.items.single.id;
    expect(outbox.takeSendOrigin(id), circle);
    expect(outbox.takeSendOrigin(id), isNull);
    expect(outbox.takeSendOrigin(send(round)!.items.single.id), isNull);
  });

  group('one job and one provisional row', () {
    for (final (name, take, item) in [
      (
        'a voice take',
        voice,
        MediaItem(
          id: const MediaItemId('cm1:0'),
          kind: MediaItemKind.voice,
          audio: AudioDetails.voice(waveform),
          lifetime: MediaLifetime.once,
          descriptor: ContentDescriptor(
            key: localKeyOf('take'),
            byteSize: 4000,
            duration: const Duration(seconds: 7),
            mimeType: 'audio/ogg',
          ),
        ),
      ),
      (
        'a round take',
        round,
        MediaItem(
          id: const MediaItemId('cm1:0'),
          kind: MediaItemKind.round,
          descriptor: ContentDescriptor(
            key: localKeyOf('take'),
            mediaForm: MediaForm.video,
            size: const ContentSize(400, 400),
            byteSize: 90000,
            duration: const Duration(seconds: 9),
            mimeType: 'video/mp4',
          ),
        ),
      ),
    ]) {
      test(name, () {
        final message = send(take)!;

        final request = transfers.requests.single;
        expect(request.tag, 'chat:c1:cm1');
        expect(request.idempotencyKey, 'cm1');
        expect(request.items, [
          PublishItem(
            itemId: '${const MediaItemId('cm1:0')}',
            key: mediaKeyOf('take'),
            source: sourceOf(take),
          ),
        ]);
        expect(rows, [item], reason: 'the row draws the item as sent');
        expect(tail.provisional, ['cm1']);
        expect(message.items, [
          OutgoingItem(
            id: const MediaItemId('cm1:0'),
            localKey: localKeyOf('take'),
          ),
        ]);
        expect(message.status, const OutgoingStatus.uploading());
        expect(outbox.isFreshOutgoing(chat, message.clientMessageId), isTrue);
      });
    }

    test("the host's own item id", () {
      send(voice, itemId: const MediaItemId('mine'));

      expect(rows.single.id, const MediaItemId('mine'));
      expect(
        transfers.requests.single.items.single.itemId,
        '${const MediaItemId('mine')}',
      );
    });

    test('a voice without a waveform is still a voice', () {
      send(
        const OutgoingTake.voice(
          file: OutgoingTakeFile.finished('/takes/v.ogg', byteSize: 1),
          duration: Duration(seconds: 1),
        ),
      );

      expect(rows.single.kind, MediaItemKind.voice);
      expect(rows.single.audio, isNull);
    });
  });

  group('refused before the job', () {
    test('slow mode reaches onDenied and makes no job', () {
      capabilities.set(
        ChatCapabilities(
          slowMode: SlowMode.active(
            interval: const Duration(seconds: 30),
            nextSendAt: now.add(const Duration(seconds: 12)),
          ),
        ),
      );

      expect(send(voice), isNull);

      expect(transfers.requests, isEmpty);
      expect(tail.provisional, isEmpty);
      expect(feedback.denials.single.action, CapabilityAction.sendNow);
    });

    for (final (take, action) in [
      (voice, CapabilityAction.sendVoice),
      (round, CapabilityAction.sendRoundVideo),
    ]) {
      test('a ${take.kind.value} over the file size, as ${action.name}', () {
        capabilities.set(
          const ChatCapabilities(limits: ChatLimits(fileSize: 100)),
        );

        expect(send(take), isNull);

        expect(transfers.requests, isEmpty);
        expect(feedback.denials.single, (
          action: action,
          reason: const DenialReason.other('fileSize'),
        ));
      });
    }
  });

  test('a restart finds the job of a take and its row again', () async {
    send(voice);
    final before = rows.single;
    await outbox.dispose();
    rows.clear();
    tail = FakeOutgoingTail();
    outbox = newOutbox();

    final pending = await outbox.pendingFor(chat);

    expect(pending.single.clientMessageId, 'cm1');
    expect(pending.single.status, const OutgoingStatus.uploading());
    expect(rows, [before]);
    expect(tail.provisional, ['cm1']);
  });

  group('a file that still grows', () {
    late ValueNotifier<OutgoingFileGrowth> growth;
    late OutgoingTake take;

    setUp(() {
      growth = ValueNotifier(const OutgoingFileGrowth.written(100));
      addTearDown(growth.dispose);
      take = OutgoingTake.round(
        file: OutgoingTakeFile.growing('/takes/r.mp4', growth),
        duration: const Duration(seconds: 9),
      );
    });

    test('is one job with nothing to upload: the sender reads the file as it '
        'grows and answers when it is whole', () async {
      outbox.registerSender(sender);
      final id = send(take)!.clientMessageId;
      await pumpEventQueue();

      expect(
        transfers.requests.single.items.single.source,
        const PublishSource.remote(),
      );
      expect(sender.requests.single.growing.keys, [const MediaItemId('cm1:0')]);
      growth.value = const OutgoingFileGrowth.written(250);
      await pumpEventQueue();
      expect(
        outbox.byClientMessageId(chat, id)!.status,
        const OutgoingStatus.publishing(),
      );

      growth.value = const OutgoingFileGrowth.finished(300);
      await pumpEventQueue();

      expect(sender.received, {
        const MediaItemId('cm1:0'): [100, 250, 300],
      });
      expect(
        outbox.byClientMessageId(chat, id)!.status,
        const OutgoingStatus.sent(),
      );
    });

    test('a retry gets the file again', () async {
      growth.value = const OutgoingFileGrowth.finished(300);
      sender.answerWith(
        const OutgoingSendAnswer.rejected('busy', retryable: true),
      );
      outbox.registerSender(sender);
      final id = send(take)!.clientMessageId;
      await pumpEventQueue();
      expect(
        outbox.byClientMessageId(chat, id)!.status,
        isA<OutgoingStatus$Failed>(),
      );

      outbox.retry(chat, id);
      await pumpEventQueue();

      expect([for (final r in sender.requests) r.growing.length], [1, 1]);
      expect(
        outbox.byClientMessageId(chat, id)!.status,
        const OutgoingStatus.sent(),
      );
    });

    test('a finished file is not among the growing ones', () async {
      outbox.registerSender(sender);
      send(voice);
      transfers.setState(
        transfers.jobs.single.id,
        const PublishJobState.publishing(),
      );
      await pumpEventQueue();

      expect(sender.requests.single.growing, isEmpty);
    });
  });
}

/// A model that is the media item itself, in its stored form.
final class _ItemPayloadCodec extends OutgoingPayloadCodec<MediaItem> {
  const _ItemPayloadCodec();

  @override
  Converter<MediaItem, Uint8List> get encoder => const _ItemEncoder();

  @override
  Converter<Uint8List, MediaItem> get decoder => const _ItemDecoder();
}

final class _ItemEncoder extends Converter<MediaItem, Uint8List> {
  const _ItemEncoder();

  @override
  Uint8List convert(MediaItem input) =>
      utf8.encode(jsonEncode(const MediaItemCodec().encode(input)));
}

final class _ItemDecoder extends Converter<Uint8List, MediaItem> {
  const _ItemDecoder();

  @override
  MediaItem convert(Uint8List input) => const MediaItemCodec().decode(
    jsonDecode(utf8.decode(input)) as Map<String, Object?>,
  );
}
