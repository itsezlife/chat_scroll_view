/// An outgoing item's picture, from the send to a decoded image: the cell
/// attaches the item's key while its upload runs, and the app's asset
/// pipeline (the outgoing route over the source's fetcher) must draw it.
///
/// **Seam:** `AppOutbox.chat(...).sendPlanned` with the app's
/// `OutgoingMedia`, an `AssetPipeline` over its route and the real
/// image codec, and a `ContentAssetScope` with tracked transfers that read
/// the item's upload, attached as a cell's status control attaches.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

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
  const chat = ChatId('c1');

  late OutgoingMedia media;
  late AssetPipeline pipeline;
  late FakeTrackedTransfers tracked;
  late ContentAssetScope scope;
  late AppOutbox demo;

  setUp(() {
    final png = File('assets/static_stickers/sun.png').readAsBytesSync();
    late final AssetPipeline known;
    media = OutgoingMedia(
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
    demo = TestOutbox.over(
      FakeOutboxTransfers(),
      server: ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero),
      media: media,
      latency: AccountMessages$Fake.defaultLatency,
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
      () => bound.bind(GeneratedChatDataSource(messageCount: 3)).restore(),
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
      () => bound.bind(GeneratedChatDataSource(messageCount: 3)).restore(),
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
      () => bound.bind(GeneratedChatDataSource(messageCount: 3)).restore(),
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
      final outgoing = const OutgoingPayloadCodec$Json()
          .decode(message.payload)
          .items
          .single;
      final stored = const OutgoingMediaItemCodec().decode(
        const OutgoingMediaItemCodec().encode(outgoing),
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

  // A document picked from the file system, as the files page and the file
  // picker hand it: a file of its own type, named and typed by the picker.
  AttachItem document(String path, {required String name, String? mime}) =>
      AttachItem(
        id: AttachItemId('file:$path'),
        source: AttachSource.file(path),
        kind: AttachKind.file,
        facts: AttachFacts(name: name, mimeType: mime, byteSize: 1000),
      );

  // The item as its row describes it once the server keeps the message.
  OutgoingMediaItem stored(OutgoingMessage message) {
    final outgoing = const OutgoingPayloadCodec$Json()
        .decode(message.payload)
        .items
        .single;
    return const OutgoingMediaItemCodec().decode(
      const OutgoingMediaItemCodec().encode(outgoing),
    );
  }

  ContentDescriptor describedIn(OutgoingMessage message) => stored(message)
      .toMediaItem(
        id: message.items.single.id,
        localKey: message.items.single.localKey,
      )
      .descriptor;

  testWidgets('a picture picked from the file system as a document, or sent '
      "as a file from the confirm box, draws in its row's square while it "
      'uploads', (tester) async {
    final path = File('assets/static_stickers/sun.png').absolute.path;
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.bind(GeneratedChatDataSource(messageCount: 3)).restore(),
    );
    for (final item in [
      // The files page and the file picker: a file the picker typed.
      document(path, name: 'sun.png', mime: 'image/png'),
      // A picker that gives no type: the name says it.
      document(path, name: 'sun.png'),
      // The confirm box's "as files": a photo from disk sent as a file.
      AttachItem(
        id: AttachItemId('file:$path'),
        source: AttachSource.file(path),
        kind: AttachKind.photo,
        facts: const AttachFacts(name: 'sun.png', mimeType: 'image/png'),
      ),
    ]) {
      final message = bound
          .sendPlanned(
            [PlannedSend.single(item, form: SendForm.file)],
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
        reason:
            '${item.kind.name} ${item.facts.mimeType}: '
            '${binding.lastError}',
      );
      binding.detach();
    }
    await dispose(tester);
  });

  testWidgets('a picture or video document keeps its picture in the copy the '
      'server keeps; any other document names no thumbnail, so its row keeps '
      'its icon', (tester) async {
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.bind(GeneratedChatDataSource(messageCount: 3)).restore(),
    );
    for (final (item, form) in [
      (
        document('/p/a.jpg', name: 'a.jpg', mime: 'image/jpeg'),
        MediaForm.still,
      ),
      (document('/p/b.mp4', name: 'b.mp4', mime: 'video/mp4'), MediaForm.video),
      (document('/p/c.mov', name: 'c.mov'), MediaForm.video),
      (
        document('/p/d.gif', name: 'd.gif', mime: 'image/gif'),
        MediaForm.animatedImage,
      ),
      (
        document('/p/e.pdf', name: 'e.pdf', mime: 'application/pdf'),
        MediaForm.unknown,
      ),
    ]) {
      final message = bound
          .sendPlanned(
            [PlannedSend.single(item, form: SendForm.file)],
            bodies: [''],
          )
          .single!;
      final name = item.facts.name;
      expect(stored(message).kind, MediaItemKind.file, reason: name);
      final descriptor = describedIn(message);
      expect(descriptor.mediaForm, form, reason: name);
      expect(
        descriptor.thumbnail != null,
        form != MediaForm.unknown,
        reason: '$name: a thumbnail only for a picture',
      );
    }
    await dispose(tester);
  });

  testWidgets("a picked photo's message keeps a small preview of its "
      'thumbnail: its row describes the item with it, as a restart '
      'restores it', (tester) async {
    final bound = demo.chat(chat);
    final source = GeneratedChatDataSource(messageCount: 3);
    await tester.runAsync(() => bound.bind(source).restore());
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
    final message = messages.single!;

    final kept = media.keptPreviewOf(message.items.single.localKey.mediaKey);
    final row = source.getMessage(message.position)!;
    final preview = row.media.single.descriptor.preview;

    expect(kept, isNotNull);
    expect(preview, ContentPreview.raster(kept!));
    final size = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(kept);
      final image = (await codec.getNextFrame()).image;
      final size = (image.width, image.height);
      image.dispose();
      codec.dispose();
      return size;
    }))!;
    expect(size.$1 <= 40 && size.$2 <= 40, isTrue, reason: '$size');
    await dispose(tester);
  });

  testWidgets("a picked photo's row goes in with its picture: the cell's "
      'first frame draws its preview, never a flat fill', (tester) async {
    final bound = demo.chat(chat);
    await tester.runAsync(
      () => bound.bind(GeneratedChatDataSource(messageCount: 3)).restore(),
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
