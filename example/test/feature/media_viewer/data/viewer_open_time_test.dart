/// The chat-wide viewer over the demo's long chat (10k comments, then the
/// media messages) opens on the frame of the tap: nothing of the chat is
/// scanned first, and the time from the open to the viewer's first frame is
/// measured. The history then reads the chat in the background; that read,
/// what the open used to wait for, is timed too.
///
/// **Seam:** `ChatMediaViewer.open` with `ChatMediaViewerContext.forSource`
/// over the demo's `CommentsDataSource` and a `ScanningChatMediaHistory`
/// whose archive records each read, under an `AssetCacheProvider` with a
/// `FakeAssetProducer`.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/media_viewer/data/chat_media_entries.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_ui/mpx_ui.dart';

// The source's archive, with each read it was asked for.
final class _RecordingArchive implements ChatMessageArchive {
  _RecordingArchive(this._source);

  final CommentsDataSource _source;
  final List<(int, int)> read = [];

  @override
  int? get oldestKnownId => _source.oldestKnownId;

  @override
  int? get newestKnownId => _source.newestKnownId;

  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) {
    read.add((fromId, toId));
    return _source.messagesBetween(fromId, toId);
  }
}

void main() {
  test('the whole chat indexed in the background, timed: what the open '
      'used to wait for; after it the counts are known', () async {
    final source = await CommentsDataSource.load(
      tailMedia: SeedMediaMessages.all,
      fetchDelay: Duration.zero,
    );
    addTearDown(source.dispose);
    final history = ScanningChatMediaHistory(
      source: source,
      entriesOf: ChatMediaEntries.of,
    );
    addTearDown(history.dispose);
    final album = source.manifest.totalMessages + 8;

    final watch = Stopwatch()..start();
    final first = await history.around(
      album,
      MediaItemId('$album.0'),
      filter: ChatMediaFilter.pictures,
    );
    final answered = watch.elapsedMilliseconds;
    await history.whenIndexed();
    watch.stop();
    // ignore: avoid_print
    print(
      'N6 first answer: $answered ms (counted: ${first!.counted}); '
      'whole-chat index: ${watch.elapsedMilliseconds} ms',
    );

    final counted = await history.around(
      album,
      MediaItemId('$album.0'),
      filter: ChatMediaFilter.pictures,
      before: 0,
    );
    expect(counted!.skippedBefore, 13);
    expect(counted.fullCount, 29);
  });

  testWidgets('the viewer is up on the frame the open is asked on, with no '
      'scan of the chat first; the count arrives once the chat is '
      'indexed', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final source = (await tester.runAsync(
      () => CommentsDataSource.load(
        tailMedia: SeedMediaMessages.all,
        fetchDelay: Duration.zero,
      ),
    ))!;
    addTearDown(source.dispose);
    // An asset read this test starts runs on its fake clock, and the bundle
    // keeps the read: a later test would wait on it forever.
    addTearDown(rootBundle.clear);
    final archive = _RecordingArchive(source);
    final history = ScanningChatMediaHistory(
      source: source,
      entriesOf: ChatMediaEntries.of,
      archive: archive,
    );
    final cache = AssetCacheScope(producer: FakeAssetProducer());
    addTearDown(cache.dispose);

    // The album of ten, the ninth media message: thirteen pictures are
    // before it in the chat's list.
    final album = source.manifest.totalMessages + 8;
    final message =
        (await tester.runAsync(
              () => source.messagesBetween(album, album),
            ))!.single
            as ChatMessage$User;
    final items = message.media;

    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: child!,
        ),
        home: AssetCacheProvider(
          scope: cache,
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );

    void open(ChatMediaHistory history) => unawaited(
      ChatMediaViewer.open(
        context,
        MediaViewerRequest(
          messageId: album,
          items: [for (final item in items) item.id],
          index: 0,
          originRect: const Rect.fromLTWH(10, 500, 120, 90),
          rectOf: (_) => null,
        ),
        items,
        chat: ChatMediaViewerContext.forSource(
          source,
          chatId: 'comments',
          entriesOf: ChatMediaEntries.of,
          history: history,
        ),
      ),
    );

    Future<void> closeViewer() async {
      unawaited(
        tester.state<MediaViewerState>(find.byType(MediaViewer)).close(),
      );
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // A first open over a history of its own warms the viewer's code, so
    // the time below is the open's, not the test's first compile of it.
    final warmUp = ScanningChatMediaHistory(
      source: source,
      entriesOf: ChatMediaEntries.of,
    );
    open(warmUp);
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await closeViewer();
    expect(find.byType(MediaViewer), findsNothing);

    final watch = Stopwatch()..start();
    open(history);
    await tester.pump();
    watch.stop();

    expect(find.byType(MediaViewer), findsOneWidget);
    // At most the album's chunk and the two beside it were asked for, of
    // the chat's 157.
    expect(archive.read.length, lessThanOrEqualTo(3));
    // ignore: avoid_print
    print(
      'N6 open to first frame: ${watch.elapsedMicroseconds / 1000} ms '
      '(${archive.read.length} chunk reads asked)',
    );
    final counter = find.byKey(const ValueKey('mpx-viewer-counter'));
    expect(counter, findsNothing);

    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await closeViewer();
    expect(find.byType(MediaViewer), findsNothing);
    // The background reads stop with their histories.
    history.dispose();
    warmUp.dispose();
    await tester.pump();
  });
}
