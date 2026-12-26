/// A voice plays only once it is here whole on a phone and in a browser: what
/// the server keeps is downloaded, what the user made is here already.
///
/// **Seam:** the app's start over its own transfer engine, with fake engines
/// of sound.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final platform in SoundPlatform.values) {
    test('a voice the server keeps plays by the rules of ${platform.name}', () async {
      // The engine reaches for no system service of a phone.
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final files = Directory.systemTemp.createTempSync('voice_whole_');
      addTearDown(() => files.deleteSync(recursive: true));
      final engines = FakePlayerBackend();
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          transferEngine: true,
          cacheDirectory: (name) async =>
              (Directory('${files.path}/$name')..createSync()).path,
          sound: () => SoundPorts(
            platform: platform,
            hands: FakeSoundHands(),
            samples: null,
            hapticsOf: (_) => FakeHapticPlayer(),
            enginesOf: ({required library, required arbiter}) => PlayerBackends(
              table: PlayerEngineTable.$Android,
              backends: {PlayerEngineKind.system: engines},
            ),
          ),
        ),
      );
      addTearDown(dependencies.dispose);
      final playback = dependencies.playback;
      final sentAt = DateTime(2026, 12, 26);
      const voice = BundledSounds.hello;
      final [entry] = playback.entriesOf(
        const ChatId('ada'),
        ChatMessage.user(
          id: 1,
          sender: 'Ada',
          createdAt: sentAt,
          updatedAt: sentAt,
          content: '',
          hasMedia: true,
          media: [
            MediaItem(
              id: const MediaItemId('1.0'),
              descriptor: voice.descriptor,
              kind: voice.kind,
              audio: voice.audio,
            ),
          ],
        ),
      );

      playback.player.play(entry.toItem()!);
      await pumpEventQueue();

      expect(
        playback.player.voice.state.value,
        isA<PlaybackSlotState$Playing>(),
      );
    });
  }
}
