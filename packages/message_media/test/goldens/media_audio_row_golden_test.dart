/// Goldens of the audio form of the file row per platform policy: at rest,
/// playing part way with a buffered share, and a stack of a file and two
/// tracks.
///
/// Regenerate with `scripts/goldens --update` (baselines are the CI
/// runner's). Each part's place and colour is also held by
/// `test/paint/media_audio_row_cell_test.dart` on every host.
library;

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/testing.dart';

import '../support/media_scopes.dart';

final _policies = <String, MessageMediaPolicy>{
  'android': const MessageMediaPolicy.android(),
  'ios': const MessageMediaPolicy.ios(),
  'desktop': const MessageMediaPolicy.desktop(),
  'web': MessageMediaPolicy.web(platform: TargetPlatform.macOS),
};

void main() {
  useGoldenBaselines('test/goldens/media_audio_row_golden_test.dart');

  Future<void> expectScene(
    WidgetTester tester,
    String name,
    MessageMediaPolicy policy,
    List<MediaItem> items, {
    MediaPlaybackState state = const MediaPlaybackState.idle(),
  }) async {
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    final playback = FakeMediaItemPlayback();
    addTearDown(scope.dispose);
    addTearDown(playback.dispose);
    playback.put(items.last.id, state);
    await tester.pumpWidget(
      MediaScopes.wrap(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ContentAssetProvider(
            scope: scope,
            child: MediaItemPlaybackScope(
              playback: playback,
              child: Center(
                child: RepaintBoundary(
                  key: const ValueKey('scene'),
                  child: ColoredBox(
                    color: const Color(0xFFFFFFFF),
                    child: MessageMediaView(
                      layout: policy.layout(
                        MediaLayoutInput(
                          text: MediaScopes.text,
                          items: items,
                          availableWidth: 375,
                          displaySize: const Size(375, 640),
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
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byKey(const ValueKey('scene')),
      matchesGoldenFile('audio_row_$name.png'),
    );
  }

  const playing = MediaPlaybackState.active(
    MediaPlaybackPhase.playing,
    position: Duration(seconds: 50),
    duration: Duration(seconds: 200),
    buffered: MediaTimeRange(Duration.zero, Duration(seconds: 120)),
  );

  for (final MapEntry(key: platform, value: policy) in _policies.entries) {
    group(platform, () {
      testWidgets('at rest', (tester) async {
        await expectScene(tester, '${platform}_idle', policy, [
          MediaItemFixtures.audio(),
        ]);
      });

      testWidgets('playing', (tester) async {
        await expectScene(tester, '${platform}_playing', policy, [
          MediaItemFixtures.audio(),
        ], state: playing);
      });

      testWidgets('a stack with a file', (tester) async {
        await expectScene(tester, '${platform}_stack', policy, [
          MediaItem(
            id: const MediaItemId('file'),
            kind: MediaItemKind.file,
            descriptor: const ContentDescriptor(
              key: ContentKey.document('file'),
              fileName: 'notes.zip',
              byteSize: 2048,
            ),
          ),
          MediaItemFixtures.audio(id: 'one'),
          MediaItemFixtures.audio(id: 'two', title: 'Evening'),
        ], state: playing);
      });
    });
  }
}
