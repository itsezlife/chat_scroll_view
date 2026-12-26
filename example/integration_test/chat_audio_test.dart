import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mpx_player/mpx_player.dart';

/// The app's own players on a real device: a bundled voice, music and round
/// video each play, their time moves, and they end.
///
/// The app's start is the real one over the in-process server, with its files
/// in a folder of the run. The player is muted, so nothing is heard.
///
/// `flutter test integration_test/chat_audio_test.dart -d <device-id>`
///
/// **On a phone it takes the installed app's place, and the app's data with
/// it.** Run it there only when that data may go. The microphone is not used:
/// recording is checked by hand.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;

  Future<void> start(WidgetTester tester) async {
    final files = Directory.systemTemp.createTempSync('chat_audio_');
    addTearDown(() => files.deleteSync(recursive: true));
    await tester.pumpWidget(const SizedBox());
    dependencies = await $initializeDependencies(
      environment: InitializationEnvironment(
        config: const AppConfig(),
        ownsProcess: false,
        cacheDirectory: (name) async =>
            (Directory('${files.path}/$name')..createSync()).path,
        databaseDirectory: null,
        keyValueStore: FakeKeyValueStore(),
      ),
    );
    addTearDown(dependencies.dispose);
    dependencies.playback.player.setMuted(muted: true);
  }

  Future<bool> until(
    WidgetTester tester,
    bool Function() done, {
    Duration within = const Duration(seconds: 20),
  }) async {
    final clock = Stopwatch()..start();
    while (!done() && clock.elapsed < within) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return done();
  }

  for (final (name, sound) in [
    ('a voice', BundledSounds.hello),
    ('music', BundledSounds.morning),
    ('a round video', BundledSounds.sunrise),
  ]) {
    testWidgets('$name plays and its time moves', (tester) async {
      await start(tester);
      final playback = dependencies.playback;
      final player = playback.player;
      final [entry] = playback.entriesOf(
        const ChatId('ada'),
        ChatMessage.user(
          id: 1,
          sender: 'Ada',
          createdAt: DateTime(2026, 12, 26),
          updatedAt: DateTime(2026, 12, 26),
          content: '',
          hasMedia: true,
          media: [
            MediaItem(
              id: const MediaItemId('1.0'),
              descriptor: sound.descriptor,
              kind: sound.kind,
              audio: sound.audio,
            ),
          ],
        ),
      );
      final item = entry.toItem()!;
      expect(player.canPlay(item), isTrue);
      player.play(item);

      PlaybackSlot? slot() => player.foremost.value;
      final moved = await until(
        tester,
        () => (slot()?.position ?? Duration.zero) > const Duration(seconds: 1),
      );
      expect(player.refusal.value, isNull);
      expect(moved, isTrue, reason: '${slot()?.state.value}');

      slot()!.close();
      expect(await until(tester, () => slot() == null), isTrue);
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
