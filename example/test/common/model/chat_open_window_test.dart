/// The window a chat opens at, made ready before it shows: its messages read
/// as from the device, its media's previews decoded under a deadline, and
/// the open's time and preview count journaled.
///
/// **Seam:** `ChatOpenWindow.prepare` over a recording window source and a
/// warm callback; `CommentsDataSource`'s open read and first fetch.
library;

import 'dart:async';
import 'dart:io';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_open_window.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart'
    show FakeFetcher, FakePreviewStore, FakeTrackedTransfers;

final class _Window implements ChatOpenWindowSource {
  _Window(this.messages);

  final List<IChatMessage> messages;
  final List<(int, int)> reads = [];

  @override
  Future<List<IChatMessage>> openWindow(int fromId, int toId) async {
    reads.add((fromId, toId));
    return [
      for (final message in messages)
        if (message.id >= fromId && message.id <= toId) message,
    ];
  }
}

ChatMessage$User _photoMessage(int id, List<BundledPhoto> photos) =>
    ChatMessage$User(
      id: id,
      sender: 'a',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      content: '',
      media: [
        for (final (index, photo) in photos.indexed)
          MediaItem(
            id: MediaItemId('$id-$index'),
            kind: MediaItemKind.photo,
            descriptor: photo.descriptor,
          ),
      ],
    );

MediaKey _keyOf(BundledPhoto photo) => photo.descriptor.mediaDescriptor!.key;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const correlation = ChatCorrelation(chatId: 'c1');

  group('ChatOpenWindow.prepare', () {
    test('reads the rows around the anchor and warms their media\'s '
        'previews, then journals the open', () async {
      final diagnostics = RecordingDiagnostics.install();
      final window = _Window([
        _photoMessage(10, [BundledPhotos.harbour]),
        _photoMessage(100, [BundledPhotos.cliff, BundledPhotos.meadow]),
        _photoMessage(200, [BundledPhotos.tower]),
      ]);
      final warmed = <MediaKey>[];

      await ChatOpenWindow.prepare(
        source: window,
        anchor: 100,
        warmPreviews: (keys) async {
          warmed.addAll(keys);
          return 1;
        },
        sinceOpen: Stopwatch()..start(),
        correlation: correlation,
      );

      expect(window.reads, [
        (100 - ChatOpenWindow.rowsAround, 100 + ChatOpenWindow.rowsAround),
      ]);
      expect(warmed, [
        _keyOf(BundledPhotos.cliff),
        _keyOf(BundledPhotos.meadow),
      ]);
      expect(diagnostics.whereOp(ChatOpenOp.firstWindow), [
        isChatEvent(
          category: ChatEventCategory.navigation,
          correlation: correlation,
          fields: allOf(
            containsPair('ms', isA<int>()),
            containsPair('media', 2),
            containsPair('previews', 1),
            containsPair('late', false),
          ),
        ),
      ]);
    });

    test('a warm slower than the deadline does not hold the open', () async {
      final diagnostics = RecordingDiagnostics.install();
      final never = Completer<int>();
      final clock = Stopwatch()..start();

      await ChatOpenWindow.prepare(
        source: _Window([
          _photoMessage(5, [BundledPhotos.dunes]),
        ]),
        anchor: 5,
        warmPreviews: (_) => never.future,
        sinceOpen: Stopwatch()..start(),
        correlation: correlation,
        deadline: const Duration(milliseconds: 30),
      );

      expect(clock.elapsed, lessThan(const Duration(seconds: 1)));
      expect(diagnostics.whereOp(ChatOpenOp.firstWindow), [
        isChatEvent(
          fields: allOf(
            containsPair('media', 1),
            containsPair('previews', 0),
            containsPair('late', true),
          ),
        ),
      ]);
    });

    test('a source with no open read warms nothing and still journals the '
        'open', () async {
      final diagnostics = RecordingDiagnostics.install();
      var asked = false;

      await ChatOpenWindow.prepare(
        source: ChatOpenWindowSource.none,
        anchor: 5,
        warmPreviews: (_) async {
          asked = true;
          return 0;
        },
        sinceOpen: Stopwatch()..start(),
        correlation: correlation,
      );

      expect(asked, isFalse);
      expect(diagnostics.whereOp(ChatOpenOp.firstWindow), [
        isChatEvent(
          fields: allOf(containsPair('media', 0), containsPair('late', false)),
        ),
      ]);
    });
  });

  group('after a cold start, a cell laid out once the window is ready '
      'draws its preview in its first frame', () {
    const spec = AssetSpec(pixelWidth: 300, pixelHeight: 200);
    const profile = AssetProfile();

    // A pipeline and scope with nothing decoded, over [previews], knowing
    // [known]; its fetches never answer, as a slow network's.
    (AssetPipeline, ContentAssetScope) coldStack(
      PreviewStore previews,
      List<MediaDescriptor> known,
    ) {
      final pipeline = AssetPipeline(
        fetcher: FakeFetcher(autoRespond: false),
        decoders: DecoderRegistry()
          ..register(MediaKind.still, const ImageCodecDecoder()),
        previews: previews,
      );
      known.forEach(pipeline.know);
      final scope = ContentAssetScope.withMedia(
        producer: pipeline,
        tracked: FakeTrackedTransfers(),
      );
      return (pipeline, scope);
    }

    testWidgets('a photo whose message carries its preview', (tester) async {
      final (pipeline, scope) = coldStack(FakePreviewStore(), [
        BundledPhotos.lagoon.descriptor.mediaDescriptor!,
      ]);

      await tester.runAsync(
        () => ChatOpenWindow.prepare(
          source: _Window([
            _photoMessage(7, [BundledPhotos.lagoon]),
          ]),
          anchor: 7,
          warmPreviews: pipeline.warmPreviews,
          sinceOpen: Stopwatch()..start(),
        ),
      );
      // Attached as the cell is, in the frame its row is first laid out.
      final binding = scope.media.attach(
        _keyOf(BundledPhotos.lagoon),
        spec,
        profile,
      );

      expect(binding.readiness.stage, AssetStage.preview);
      binding.detach();
      scope.dispose();
      pipeline.dispose();
    });

    testWidgets('content whose preview the pipeline derived and stored in an '
        'earlier run', (tester) async {
      final png = (await tester.runAsync(
        () => MiniThumbnail.encode(
          File('assets/media_photos/dunes.jpg').readAsBytesSync(),
        ),
      ))!;
      final key = _keyOf(BundledPhotos.dunes);
      final store = FakePreviewStore()
        ..write(key, png)
        // A new process: only the disk kept it.
        ..reopen();
      final (pipeline, scope) = coldStack(store, [
        MediaDescriptor(key: key, kind: MediaKind.still),
      ]);

      await tester.runAsync(
        () => ChatOpenWindow.prepare(
          source: _Window([
            _photoMessage(3, [BundledPhotos.dunes]),
          ]),
          anchor: 3,
          warmPreviews: pipeline.warmPreviews,
          sinceOpen: Stopwatch()..start(),
        ),
      );
      final binding = scope.media.attach(key, spec, profile);

      expect(binding.readiness.stage, AssetStage.preview);
      binding.detach();
      scope.dispose();
      pipeline.dispose();
    });
  });

  group("the demo chat's open window", () {
    testWidgets('a read left pending in fake time holds up no later read', (
      tester,
    ) async {
      addTearDown(rootBundle.clear);
      // Started in the widget test's fake async: the manifest is decoded on
      // another isolate, and that answer is never delivered here.
      unawaited(CommentsAssets.readManifest());

      final manifest = await tester.runAsync(
        () => CommentsAssets.readManifest().timeout(const Duration(seconds: 5)),
      );

      expect(manifest?.totalMessages, greaterThan(0));
    });

    test('is read at once, and the first fetch after it is answered '
        'without the simulated latency; a later one waits for it', () async {
      final source = await CommentsDataSource.load(
        tailMedia: SeedMediaMessages.all,
        fetchDelay: const Duration(milliseconds: 400),
      );
      addTearDown(source.dispose);
      final newest = source.newestKnownId!;
      final clock = Stopwatch()..start();

      // The engine fetches whole chunks of 64 ids.
      const chunk = 64;
      final window = await source.openWindow(newest - 30, newest);
      final first = await source.fetchRange(
        fromId: newest - newest % chunk,
        toId: newest - newest % chunk + chunk - 1,
      );
      final quick = clock.elapsed;
      clock.reset();
      await source.fetchRange(fromId: 0, toId: chunk - 1);

      expect(window.map((message) => message.id), contains(newest));
      expect(window.where((message) => message.media.isNotEmpty), isNotEmpty);
      expect(first, isNotEmpty);
      expect(quick, lessThan(const Duration(milliseconds: 400)));
      expect(
        clock.elapsed,
        greaterThanOrEqualTo(const Duration(milliseconds: 400)),
      );
    });
  });
}
