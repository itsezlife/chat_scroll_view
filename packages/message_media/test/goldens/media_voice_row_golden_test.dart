/// Goldens of the voice row per platform policy: unheard at rest, playing
/// part way, heard once, and with both buttons.
///
/// Regenerate with `scripts/goldens --update` (baselines are the CI
/// runner's). Each part's place is also held by
/// `test/paint/media_voice_row_cell_test.dart` on every host, and the
/// waveform, the glyph and the level by `test/motion`.
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';
import 'package:message_media/message_media.dart';

import '../support/row_chat.dart';

final _policies = <String, MessageMediaPolicy>{
  'android': const MessageMediaPolicy.android(),
  'ios': const MessageMediaPolicy.ios(),
  'desktop': const MessageMediaPolicy.desktop(),
  'web': MessageMediaPolicy.web(platform: TargetPlatform.macOS),
};

const _id = MediaItemId('voice');

void main() {
  useGoldenBaselines('test/goldens/media_voice_row_golden_test.dart');

  Future<void> expectScene(
    WidgetTester tester,
    String name,
    MessageMediaPolicy policy, {
    MediaLifetime lifetime = MediaLifetime.none,
    MediaPlaybackState state = const MediaPlaybackState.idle(),
    bool contentOpened = true,
    bool button = false,
  }) async {
    final chat = RowChat();
    chat.playback.put(_id, state);
    await chat.pump(
      tester,
      items: [MediaItemFixtures.voice(lifetime: lifetime)],
      policy: policy,
      contentOpened: contentOpened,
      transcripts: {if (button) _id: const MediaTranscript()},
    );
    await expectLater(
      find.byType(MessageMediaView),
      matchesGoldenFile('voice_row_$name.png'),
    );
  }

  // Paused, so the level behind the control is still.
  const paused = MediaPlaybackState.active(
    MediaPlaybackPhase.paused,
    position: Duration(seconds: 5),
    speed: 1.5,
  );

  for (final MapEntry(key: platform, value: policy) in _policies.entries) {
    group(platform, () {
      testWidgets('not heard yet', (tester) async {
        await expectScene(
          tester,
          '${platform}_unheard',
          policy,
          contentOpened: false,
        );
      });

      testWidgets('part way', (tester) async {
        await expectScene(tester, '${platform}_paused', policy, state: paused);
      });

      testWidgets('heard once', (tester) async {
        await expectScene(
          tester,
          '${platform}_once',
          policy,
          lifetime: MediaLifetime.once,
        );
      });

      testWidgets('with both buttons', (tester) async {
        await expectScene(
          tester,
          '${platform}_buttons',
          policy.copyWith(
            rows: policy.rows.copyWith(
              voice: policy.rows.voice.copyWith(
                speed: policy.rows.voice.speed.copyWith(onRow: true),
              ),
            ),
          ),
          state: paused,
          button: true,
        );
      });
    });
  }
}
