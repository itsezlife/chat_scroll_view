import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

/// A send of media picked from the device library, as the app composes it:
/// the attach preparation over the library's leased originals, the demo
/// outbox, and the real transfer engine uploading to the in-process
/// transport.
void main() {
  const chat = ChatId('c1');

  late Directory directory;
  late FakeMediaLibrary library;
  late Transfers transfers;
  late AppOutbox demo;
  late ChatServer$Fake server;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('media_send_');
    library = FakeMediaLibrary(assets: 2);
    transfers = await Transfers.open(
      cache: const TransferBytesCache(keyOf: MpxStack.cacheKeyOf),
      directory: '${directory.path}/transfers',
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [
        UploadTransport$Fake(
          ChatServerRequests(),
          latency: Duration.zero,
          partBytes: 4,
        ),
      ],
      online: true,
    );
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    demo = TestOutbox.over(
      OutboxTransfers.of(transfers),
      server: server,
      latency: TestOutbox.editLatency,
    );
  });

  tearDown(() async {
    await demo.dispose();
    await transfers.dispose();
    await library.dispose();
    directory.deleteSync(recursive: true);
  });

  // What the platform preparer answers: a photo is encoded into the output
  // folder, a video goes as it is (its prepared file is the input itself).
  Future<PreparedMedia> prepare(
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    final size = File(input.path).lengthSync();
    return switch (intent) {
      PreparationIntent$Photo() => PreparedMedia(
        kind: PreparedKind.photo,
        path: (File(
          '${directory.path}/out-${input.path.hashCode}.jpg',
        )..writeAsBytesSync(File(input.path).readAsBytesSync())).path,
        isOriginal: false,
        byteSize: size,
      ),
      _ => PreparedMedia(
        kind: PreparedKind.video,
        path: input.path,
        isOriginal: true,
        byteSize: size,
      ),
    };
  }

  Future<OutgoingStatus> settled(ClientMessageId id) async {
    for (var i = 0; i < 200; i++) {
      final status = demo.outbox.byClientMessageId(chat, id)!.status;
      if (status case OutgoingStatus$Sent() || OutgoingStatus$Failed()) {
        return status;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the send did not settle');
  }

  test('a picked photo and video, prepared and sent, upload from files that '
      'outlive the library leases', () async {
    final bound = demo.chat(chat);
    await bound.bind(GeneratedChatDataSource(messageCount: 5)).restore();
    final request = SendRequest(
      items: [
        AttachItems.photo(FakeMediaLibrary.assetAt(0).id.value),
        AttachItems.video(FakeMediaLibrary.assetAt(1).id.value),
      ],
      caption: RichText.empty,
    );
    final preparation = AttachPreparation(
      prepare: prepare,
      library: library,
      outputDirectory: directory.path,
    );

    final prepared = await preparation.prepareAll(request);
    expect(library.openLeases, 0, reason: 'every lease given back');
    for (final media in prepared.values) {
      expect(File(media.path).existsSync(), isTrue, reason: '$media');
    }

    final message = bound
        .sendPlanned(
          [PlannedSend.group(request.items, form: SendForm.media)],
          bodies: [''],
          prepared: prepared,
        )
        .single!;

    expect(await settled(message.clientMessageId), const OutgoingStatus.sent());
  });

  test("an item's upload reads as sending with the bytes sent so far, then "
      'sent, under the key its cell watches', () async {
    final bound = demo.chat(chat);
    await bound.bind(GeneratedChatDataSource(messageCount: 5)).restore();
    final file = File('${directory.path}/clip.mp4')
      ..writeAsStringSync('0123456789ab');

    final message = bound
        .sendPlanned(
          [PlannedSend.single(AttachItems.video('v'), form: SendForm.media)],
          bodies: [''],
          prepared: {
            const AttachItemId('v'): PreparedMedia(
              kind: PreparedKind.video,
              path: file.path,
              isOriginal: false,
              byteSize: 12,
            ),
          },
        )
        .single!;
    final key = message.items.single.localKey.mediaKey;
    final seen = <AssetTransfer>[];
    final watch = transfers.tracked.watch(key);
    void listener() => seen.add(watch.value);
    watch.addListener(listener);
    addTearDown(() => watch.removeListener(listener));

    expect(await settled(message.clientMessageId), const OutgoingStatus.sent());
    expect(
      seen.whereType<AssetTransfer$Sending>().map((s) => s.sent),
      containsAll([4, 8]),
      reason: '$seen',
    );
  });

  test('a photo to be seen once and a video that stays 10 seconds go out so, '
      'each in a message of its own, and the server keeps it', () async {
    final bound = demo.chat(chat);
    await bound.bind(GeneratedChatDataSource(messageCount: 5)).restore();
    final items = [
      AttachItems.photo('p').copyWith(timer: const AttachTimer.once()),
      AttachItems.video(
        'v',
      ).copyWith(timer: const AttachTimer.after(Duration(seconds: 10))),
      AttachItems.photo('stays'),
    ];
    final plan =
        planSend(
              SendRequest(items: items, caption: RichText.empty),
              const AttachPolicy$Android(),
              const AttachLimits(),
            )
            as SendPlan$Ready;
    expect(plan.sends, hasLength(3));
    final files = {
      for (final (index, item) in items.indexed)
        item.id: PreparedMedia(
          kind: PreparedKind.photo,
          path: (File(
            '${directory.path}/$index.jpg',
          )..writeAsStringSync('0123')).path,
          isOriginal: false,
          byteSize: 4,
        ),
    };

    final messages = bound.sendPlanned(
      plan.sends,
      bodies: ['', '', ''],
      prepared: files,
    );

    const lifetimes = [
      MediaLifetime.once,
      MediaLifetime.seconds(10),
      MediaLifetime.none,
    ];
    for (final message in messages) {
      expect(
        await settled(message!.clientMessageId),
        const OutgoingStatus.sent(),
      );
    }
    final stored = [
      for (final message in server.history(chat))
        for (final item in message.media.values)
          ChatServerRows.storedItem(item)!.lifetime,
    ];
    expect(stored, lifetimes);
  });
}
