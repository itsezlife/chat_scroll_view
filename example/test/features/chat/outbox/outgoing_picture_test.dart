/// An outgoing item's picture, from the send to a decoded image: the cell
/// attaches the item's key while its upload runs, and the app's asset
/// pipeline (the outgoing route over the source's fetcher) must draw it.
///
/// **Seam:** `DemoOutbox.chat(...).sendPlanned` with the app's
/// `DemoOutgoingMedia`, an `AssetPipeline` over its route and the real
/// image codec, and a `ContentAssetScope` with tracked transfers that read
/// the item's upload, attached as a cell's status control attaches.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

/// The device's library as a fetcher: every key's picture is one PNG.
final class _Library implements ContentFetcher {
  _Library(this.png);

  final Uint8List png;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async =>
      FetchedContent.bytes(png);

  @override
  bool needsDownload(MediaKey key) => false;
}

void main() {
  const chat = 'c1';

  late DemoOutgoingMedia media;
  late AssetPipeline pipeline;
  late FakeTrackedTransfers tracked;
  late ContentAssetScope scope;
  late DemoOutbox demo;

  setUp(() {
    final png = File('assets/static_stickers/sun.png').readAsBytesSync();
    late final AssetPipeline known;
    media = DemoOutgoingMedia(
      know: (descriptor) => known.know(descriptor),
      warmPreview: (descriptor) => known.warmPreview(descriptor),
    );
    known = pipeline = AssetPipeline(
      fetcher: media.route(_Library(png)),
      decoders: DecoderRegistry()
        ..register(MediaKind.still, const ImageCodecDecoder()),
    );
    tracked = FakeTrackedTransfers();
    scope = ContentAssetScope.withMedia(producer: pipeline, tracked: tracked);
    demo = DemoOutbox(
      transfers: FakeOutboxTransfers(),
      server: DemoChatServer(peerDelay: Duration.zero),
      media: media,
    );
  });

  // Inside the test body: the scope's and the outbox's timers go before
  // the binding checks that none is left.
  Future<void> dispose(WidgetTester tester) async {
    scope.dispose();
    pipeline.dispose();
    await tester.runAsync(demo.dispose);
    await tester.pump(const Duration(minutes: 1));
  }

  // Lets the fetch and the real decode run, frame by frame, until the
  // binding draws the content or two seconds pass.
  Future<AssetStage> drawn(WidgetTester tester, AssetBinding binding) async {
    for (var i = 0; i < 200; i++) {
      if (binding.readiness.stage == AssetStage.full) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    return binding.readiness.stage;
  }

  testWidgets("a picked photo's cell draws it while it uploads", (
    tester,
  ) async {
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.attach(GeneratedChatDataSource(messageCount: 3)),
    );
    final message = bound
        .sendPlanned(
          [
            PlannedSend.single(
              AttachItems.photo('p1', width: 400, height: 300),
              form: SendForm.media,
            ),
          ],
          bodies: [''],
        )
        .single!;
    final key = message.items.single.localKey.mediaKey;
    tracked.drive(key, const AssetTransfer.sending(0, 100));

    final binding = scope.media.attach(
      key,
      const AssetSpec(pixelWidth: 400, pixelHeight: 300),
      const AssetProfile(),
      tracksTransfer: true,
    );

    expect(
      await drawn(tester, binding),
      AssetStage.full,
      reason: '${binding.lastError}',
    );
    binding.detach();
    await dispose(tester);
  });

  testWidgets("a picked photo sent as a file draws its picture in its row's "
      'square while it uploads', (tester) async {
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.attach(GeneratedChatDataSource(messageCount: 3)),
    );
    final message = bound
        .sendPlanned(
          [
            PlannedSend.single(
              AttachItems.photo('p1', width: 400, height: 300),
              form: SendForm.file,
            ),
          ],
          bodies: [''],
        )
        .single!;
    final key = message.items.single.localKey.mediaKey;
    tracked.drive(key, const AssetTransfer.sending(0, 100));

    // Attached as a file row's square is (`MediaRowCell.presetOf`).
    final binding = scope.media.attach(
      key,
      const AssetSpec(pixelWidth: 132, pixelHeight: 132),
      const AssetProfile(fit: AssetFit.cover),
      tracksTransfer: true,
    );

    expect(
      await drawn(tester, binding),
      AssetStage.full,
      reason: '${binding.lastError}',
    );
    binding.detach();
    await dispose(tester);
  });

  testWidgets('a picked photo or video sent as a file is still described as '
      'its picture in the copy the server keeps, so the row keeps it after '
      'the send', (tester) async {
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.attach(GeneratedChatDataSource(messageCount: 3)),
    );
    for (final (item, form) in [
      (AttachItems.photo('p1', width: 400, height: 300), MediaForm.still),
      (AttachItems.video('v1'), MediaForm.video),
    ]) {
      final message = bound
          .sendPlanned(
            [PlannedSend.single(item, form: SendForm.file)],
            bodies: [''],
          )
          .single!;
      final outgoing = const DemoOutgoingPayloadCodec()
          .decode(message.payload)
          .items
          .single;
      final stored = const DemoOutgoingItemCodec().decode(
        const DemoOutgoingItemCodec().encode(outgoing),
      );
      expect(stored.kind, MediaItemKind.file, reason: item.kind.name);
      expect(
        stored
            .toMediaItem(
              id: message.items.single.id,
              localKey: message.items.single.localKey,
            )
            .descriptor
            .mediaForm,
        form,
        reason: item.kind.name,
      );
    }
    await dispose(tester);
  });

  testWidgets("a picked photo's row goes in with its picture: the cell's "
      'first frame draws its preview, never a flat fill', (tester) async {
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.attach(GeneratedChatDataSource(messageCount: 3)),
    );
    final messages = (await tester.runAsync(
      () => bound.sendPlannedInTurn(
        [
          PlannedSend.single(
            AttachItems.photo('p1', width: 400, height: 300),
            form: SendForm.media,
          ),
        ],
        bodies: [''],
      ),
    ))!;
    final key = messages.single!.items.single.localKey.mediaKey;

    // Attached as the row's cell is, in the frame the row goes in.
    final binding = scope.media.attach(
      key,
      const AssetSpec(pixelWidth: 400, pixelHeight: 300),
      const AssetProfile(),
      tracksTransfer: true,
    );

    expect(
      binding.readiness.stage.index,
      greaterThanOrEqualTo(AssetStage.preview.index),
      reason: 'the first frame has a picture',
    );
    binding.detach();
    await dispose(tester);
  });
}
