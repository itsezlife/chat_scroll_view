import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

/// A library item sent again is not uploaded again: the host names it by
/// the library's asset and its modification date, which hold across picks
/// and restarts, so the transfer engine finds the first upload and reuses
/// it. Sent as the app sends it: the item as the picker makes it, sent at
/// once and prepared in its publish job from the library's leased
/// original (a fresh copy on every lease).
void main() {
  const chat = ChatId('c1');

  late Directory directory;
  late FakeMediaLibrary library;
  late RecordingDiagnostics diagnostics;
  late _CountingTransport transport;
  Transfers? transfers;
  AppOutbox? demo;

  // What the platform preparer answers: a photo encoded into the output
  // folder, a new file each time.
  var outputs = 0;
  Future<PreparedMedia> prepare(
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    final output = File('${directory.path}/out-${outputs++}.jpg')
      ..writeAsBytesSync(File(input.path).readAsBytesSync());
    return PreparedMedia(
      kind: PreparedKind.photo,
      path: output.path,
      isOriginal: false,
      byteSize: output.lengthSync(),
    );
  }

  late AttachPreparation preparation;

  Future<AppOutbox> open() async {
    final opened = transfers = await Transfers.open(
      cache: const TransferBytesCache(keyOf: MpxStack.cacheKeyOf),
      directory: '${directory.path}/transfers',
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [transport],
      preparation: AttachMediaPreparation(() => preparation),
      online: true,
    );
    final made = demo = TestOutbox.over(
      OutboxTransfers.of(opened),
      server: ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero),
      latency: TestOutbox.editLatency,
    );
    await made
        .chat(chat)
        .bind(GeneratedChatDataSource(messageCount: 3))
        .restore();
    return made;
  }

  Future<void> close() async {
    await demo?.dispose();
    await transfers?.dispose();
    demo = null;
    transfers = null;
  }

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('library_upload_reuse_');
    library = FakeMediaLibrary(assets: 1);
    diagnostics = RecordingDiagnostics.install();
    transport = _CountingTransport(
      UploadTransport$Fake(
        ChatServerRequests(),
        latency: Duration.zero,
        partBytes: 1 << 20,
      ),
    );
    preparation = AttachPreparation(
      prepare: prepare,
      library: library,
      outputDirectory: directory.path,
    );
  });

  tearDown(() async {
    await close();
    await library.dispose();
    directory.deleteSync(recursive: true);
  });

  Future<OutgoingStatus> settled(AppOutbox demo, ClientMessageId id) async {
    for (var i = 0; i < 300; i++) {
      final status = demo.outbox.byClientMessageId(chat, id)!.status;
      if (status case OutgoingStatus$Sent() || OutgoingStatus$Failed()) {
        return status;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the send did not settle');
  }

  // [asset] picked in the sheet and sent at once, as the chat sends a
  // pick: the item named by its library key, prepared in its job.
  Future<void> send(AppOutbox demo, LibraryAsset asset) async {
    final item = AttachPickerSelection.itemOf(asset);
    final message = demo
        .chat(chat)
        .sendPlanned(
          [PlannedSend.single(item, form: SendForm.media)],
          bodies: [''],
          sources: {
            item.id: PublishSource.prepare(
              preparation.inputOf(item)!,
              AttachPreparation.intentOf(item, const SendOptions()),
            ),
          },
        )
        .single!;
    expect(
      await settled(demo, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
  }

  List<String?> lookups() => [
    for (final event in diagnostics.whereOp(ReuseOp.lookup))
      event.fields['result'] as String?,
  ];

  test('the same library item sent twice uploads once: the second lookup '
      'hits and the item is reused', () async {
    final sent = await open();
    final asset = FakeMediaLibrary.assetAt(0);

    await send(sent, asset);
    await send(sent, asset);

    expect(transport.opens, 1, reason: 'one upload for both sends');
    expect(lookups(), ['miss', 'hit']);
    expect(diagnostics.whereOp(ReuseOp.hit), hasLength(1));
  });

  test('the item sent again after a restart is reused', () async {
    final asset = FakeMediaLibrary.assetAt(0);
    await send(await open(), asset);
    await close();

    await send(await open(), asset);

    expect(transport.opens, 1);
    expect(lookups(), ['miss', 'hit']);
  });

  test('an album item sent before shows its check while its album waits for '
      'the rest and for the server, as an item whose own upload finished '
      'does, then clears', () async {
    library = FakeMediaLibrary(assets: 2);
    preparation = AttachPreparation(
      prepare: prepare,
      library: library,
      outputDirectory: directory.path,
    );
    final sent = await open();
    await send(sent, FakeMediaLibrary.assetAt(0));

    final items = [
      for (final index in [0, 1])
        AttachPickerSelection.itemOf(FakeMediaLibrary.assetAt(index)),
    ];
    final message = sent
        .chat(chat)
        .sendPlanned(
          [PlannedSend.group(items, form: SendForm.media)],
          bodies: [''],
          sources: {
            for (final item in items)
              item.id: PublishSource.prepare(
                preparation.inputOf(item)!,
                AttachPreparation.intentOf(item, const SendOptions()),
              ),
          },
        )
        .single!;
    // The cell of the item sent before reads its upload by its local key.
    final watched = transfers!.tracked.watch(
      message.items.first.localKey.mediaKey,
    );
    final seen = [watched.value];
    void heard() => seen.add(watched.value);
    watched.addListener(heard);
    addTearDown(() => watched.removeListener(heard));

    expect(
      await settled(sent, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
    expect(lookups(), ['miss', 'hit', 'miss']);
    expect(seen, contains(AssetTransfer.sent), reason: '$seen');
    expect(
      seen.whereType<AssetTransfer$Sending>(),
      isEmpty,
      reason: 'it uploads nothing',
    );
    expect(watched.value, AssetTransfer.none);
  });

  test('a single item sent before shows the upload cross over a full ring '
      'until the server answers, then clears', () async {
    final sent = await open();
    final asset = FakeMediaLibrary.assetAt(0);
    await send(sent, asset);

    final item = AttachPickerSelection.itemOf(asset);
    final message = sent
        .chat(chat)
        .sendPlanned(
          [PlannedSend.single(item, form: SendForm.media)],
          bodies: [''],
          sources: {
            item.id: PublishSource.prepare(
              preparation.inputOf(item)!,
              AttachPreparation.intentOf(item, const SendOptions()),
            ),
          },
        )
        .single!;
    final watched = transfers!.tracked.watch(
      message.items.single.localKey.mediaKey,
    );
    // What the cell's status control shows for each value it reads, over
    // the picture (the reused item's local picture is there at once).
    MediaStatus shown(AssetTransfer transfer) =>
        AssetLoadState(stage: AssetStage.full, transfer: transfer).status();
    final seen = [shown(watched.value)];
    void heard() => seen.add(shown(watched.value));
    watched.addListener(heard);
    addTearDown(() => watched.removeListener(heard));

    expect(
      await settled(sent, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
    expect(lookups(), ['miss', 'hit']);
    expect(
      seen,
      contains(const MediaStatus.progress(1, upload: true)),
      reason: '$seen',
    );
    expect(seen.last, MediaStatus.none, reason: 'published');
    expect(
      seen.sublist(0, seen.length - 1),
      everyElement(
        isA<MediaStatus>()
            .having((s) => s.icon, 'icon', MediaStatusIcon.cancel)
            .having((s) => s.upload, 'upload', isTrue),
      ),
      reason: 'the cross shows from the send to the server answer: $seen',
    );
  });

  test(
    'an item whose content changed since it was sent uploads again',
    () async {
      final sent = await open();
      final asset = FakeMediaLibrary.assetAt(0);
      await send(sent, asset);

      final edited = LibraryAsset(
        id: asset.id,
        kind: asset.kind,
        dimensions: asset.dimensions,
        created: asset.created,
        modified: asset.modified!.add(const Duration(minutes: 5)),
        mimeType: asset.mimeType,
        byteSize: asset.byteSize,
      );
      await send(sent, edited);

      expect(transport.opens, 2);
      expect(lookups(), ['miss', 'miss']);
    },
  );
}

// The demo transport, counting the uploads opened on it.
final class _CountingTransport implements UploadTransport {
  _CountingTransport(this._inner);

  final UploadTransport _inner;

  int opens = 0;

  @override
  String get id => _inner.id;

  @override
  UploadCapabilities get capabilities => _inner.capabilities;

  @override
  Future<UploadSession> open(UploadInfo info, {String? resumeToken}) {
    opens++;
    return _inner.open(info, resumeToken: resumeToken);
  }
}
