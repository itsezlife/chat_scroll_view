/// Media of the rows the viewport builds ahead of the screen is asked for
/// before the rows show: a built row attaches its picture, so the rows of
/// the cache extent and of the lead in the direction of travel are the
/// media prefetch.
///
/// **Seam:** `ChatScrollView` rows holding an `AssetView` on an
/// `AssetCacheScope` whose producer is a `FakeAssetProducer`.
library;

import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../chat_message.dart';

const _count = 400;
const _rowHeight = 120.0;
const _viewHeight = 600.0;

class _LoadedSource extends ChatDataSource {
  _LoadedSource() {
    upsertMessages([
      for (var i = 0; i < _count; i++)
        ChatMessage$User(
          id: i,
          sender: 'User',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: 'photo $i',
        ),
    ]);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: _count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

MediaKey _photo(int id) => MediaKey.remote('photo-$id');

int _idOf(AssetRequest request) => int.parse(
  request.key.encoded.substring(request.key.encoded.lastIndexOf('-') + 1),
);

void main() {
  late FakeAssetProducer producer;
  late AssetCacheScope scope;

  setUp(() {
    producer = FakeAssetProducer();
    scope = AssetCacheScope(
      producer: producer,
      clock: PlaybackClock(ticks: ManualPlaybackTickSource()),
    );
  });
  tearDown(() => scope.dispose());

  Future<ChatScrollController> pump(WidgetTester tester) async {
    final controller = ChatScrollController()..jumpTo(_count - 1);
    addTearDown(controller.dispose);
    final preset = AssetPresets.square(
      extent: 100,
      devicePixelRatio: 1,
      profile: const AssetProfile(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: _viewHeight,
              child: ChatScrollView(
                dataSource: _LoadedSource(),
                controller: controller,
                messageBuilder: (context, id, message, status, runLayout) =>
                    SizedBox(
                      height: _rowHeight,
                      child: AssetView(
                        content: _photo(id),
                        preset: preset,
                        scope: scope,
                      ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  // The ids of the rows on screen now.
  Set<int> visible(WidgetTester tester) {
    final view = tester.getRect(find.byType(ChatScrollView));
    return {
      for (final element in find.byType(AssetView).evaluate())
        if (tester.getRect(find.byWidget(element.widget)).overlaps(view))
          int.parse(
            (element.widget as AssetView).content.encoded.split('-').last,
          ),
    };
  }

  testWidgets('at rest, the media of the rows past each edge is asked for '
      'before they show', (tester) async {
    await pump(tester);

    final asked = {
      for (final attempt in producer.attempts) _idOf(attempt.request),
    };
    final shown = visible(tester);
    expect(asked.difference(shown), isNotEmpty);
    expect(asked.containsAll(shown), isTrue);
  });

  testWidgets('a fling asks for the media of the next screen in the '
      'direction of travel before it shows', (tester) async {
    await pump(tester);
    producer.attempts.clear();

    // Toward older history: the rows above the screen come next.
    await tester.fling(find.byType(ChatScrollView), const Offset(0, 300), 8000);
    var mostAhead = 0;
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 8));
      final shown = visible(tester);
      if (shown.isEmpty) continue;
      final top = shown.reduce((a, b) => a < b ? a : b);
      // Rows above the topmost one on screen whose media is already asked
      // for.
      final ahead = {
        for (final attempt in producer.attempts)
          if (_idOf(attempt.request) < top) _idOf(attempt.request),
      };
      if (ahead.length > mostAhead) mostAhead = ahead.length;
    }

    // A screen is five rows; the lead reaches a screen at a fast fling.
    expect(mostAhead, greaterThanOrEqualTo(_viewHeight ~/ _rowHeight));
  });
}
