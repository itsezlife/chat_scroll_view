/// What the spoilers' covers of a chat cost: the images they make and the
/// frames they ask for.
///
/// **Seam:** `MediaSpoilerCover` over a `ContentAssetScope` of a
/// `FakeAssetProducer`; the images, the layers and the scheduled frames.
library;

import 'dart:ui' as ui;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show MediaItemFixtures;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AssetStage, PlaybackPauseLayer;
import 'package:mpx_core/testing.dart' show FakeAssetProducer;

import '../support/media_scopes.dart';

void main() {
  group('the covers of a chat', () {
    late FakeAssetProducer producer;
    late ContentAssetScope scope;
    late MessageMediaState state;

    setUp(() {
      producer = FakeAssetProducer();
      scope = ContentAssetScope.withMedia(producer: producer);
      state = MessageMediaState();
      addTearDown(scope.dispose);
      addTearDown(state.dispose);
    });

    List<MediaItem> photos({bool once = false}) => [
      for (var i = 0; i < 4; i++)
        MediaItemFixtures.photo(
          id: 'p$i',
          spoiler: !once,
          lifetime: once ? MediaLifetime.once : MediaLifetime.none,
        ),
    ];

    Future<void> show(
      WidgetTester tester, {
      List<MediaItem>? items,
      MessageMediaPolicy policy = const MessageMediaPolicy.android(),
      bool isStill = false,
    }) async {
      items ??= photos();
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: isStill),
          child: MediaScopes.wrap(
            Directionality(
              textDirection: TextDirection.ltr,
              child: ContentAssetProvider(
                scope: scope,
                child: MessageMediaStateScope(
                  state: state,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: MessageMediaView(
                      layout: policy.layout(
                        MediaLayoutInput(
                          text: MediaScopes.text,
                          items: items,
                          availableWidth: 300,
                          displaySize: const Size(300, 640),
                        ),
                      ),
                      items: items,
                      policy: policy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (final attempt in [...producer.attempts]) {
        attempt.advance(AssetStage.full);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('move by one ticker', (tester) async {
      await show(tester);
      expect(find.byType(MediaSpoilerCover), findsNWidgets(4));
      expect(tester.binding.transientCallbackCount, 1);
    });

    testWidgets('ask for no frame while the clock is paused, under reduce '
        'motion, or once the viewer has them all', (tester) async {
      final items = photos(once: true);
      await show(tester, items: items);
      scope.clock.setPaused(PlaybackPauseLayer.overlayShown, paused: true);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      scope.clock.setPaused(PlaybackPauseLayer.overlayShown, paused: false);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);

      for (final item in items) {
        state.setViewerHidden(item.id, hidden: true);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.hasScheduledFrame, isFalse);
      for (final item in items) {
        state.setViewerHidden(item.id, hidden: false);
      }
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);

      await show(tester, items: items, isStill: true);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('make no image while they stand, and leave none', (
      tester,
    ) async {
      var made = 0;
      var gone = 0;
      ui.Image.onCreate = (_) => made++;
      ui.Image.onDispose = (_) => gone++;
      addTearDown(() => ui.Image.onCreate = ui.Image.onDispose = null);
      await show(tester);
      final before = made;
      expect(before, greaterThan(0));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(made, before);
      await tester.pumpWidget(const SizedBox());
      expect(gone, made);
    });

    testWidgets('fade through a reveal without a layer', (tester) async {
      await show(tester, policy: const MessageMediaPolicy.desktop());
      state.revealSpoiler(photos().first.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final cover = find.byType(MediaSpoilerCover).first;
      expect(
        tester
            .widget<MediaBakedBlur>(
              find.descendant(of: cover, matching: find.byType(MediaBakedBlur)),
            )
            .opacity
            .value,
        closeTo(0.5, 0.01),
      );
      expect(
        find.descendant(of: cover, matching: find.byType(Opacity)),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 150));
    });
  });
}
