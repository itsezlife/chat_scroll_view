import 'dart:io';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/closed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

/// The app's own players and recorder on a real device: a voice, music and a
/// round video of the server each play, their time moves, and they end; a
/// voice recorded here plays as the message it is sent in.
///
/// The app's start is the real one over the in-process server, with its files
/// in a folder of the run. The player is muted, so nothing is heard.
///
/// `flutter test integration_test/chat_audio_test.dart -d <device-id>`
///
/// **On a phone it takes the installed app's place, and the app's data with
/// it.** Run it there only when that data may go. Nobody is asked for the
/// microphone: silence stands in for it. A round video needs the camera and is
/// checked by hand.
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
        sound: () => SoundPorts.device(recordsSilence: true),
        keyValueStore: FakeKeyValueStore(),
      ),
    );
    addTearDown(dependencies.dispose);
    dependencies.playback.player.setMuted(muted: true);
  }

  // By the clock, not by frames: a window behind another gets few of them, and
  // what plays goes on meanwhile.
  Future<bool> until(
    bool Function() done, {
    Duration within = const Duration(seconds: 20),
  }) async {
    final clock = Stopwatch()..start();
    while (!done() && clock.elapsed < within) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return done();
  }

  // [media] as a message of a chat plays, moves and ends.
  Future<void> plays(MediaItem media) async {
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
        media: [media],
      ),
    );
    final item = entry.toItem()!;
    expect(player.canPlay(item), isTrue);
    player.play(item);

    PlaybackSlot? slot() => player.foremost.value;
    final moved = await until(
      () => (slot()?.position ?? Duration.zero) > const Duration(seconds: 1),
    );
    expect(player.refusal.value, isNull);
    expect(moved, isTrue, reason: '${slot()?.state.value}');

    slot()!.close();
    expect(await until(() => slot() == null), isTrue);
    await Future<void>.delayed(const Duration(seconds: 1));
  }

  for (final (name, sound) in [
    ('a voice', BundledSounds.hello),
    ('music', BundledSounds.morning),
    ('a round video', BundledSounds.sunrise),
  ]) {
    testWidgets('$name plays and its time moves', (tester) async {
      await start(tester);
      await plays(
        MediaItem(
          id: const MediaItemId('1.0'),
          descriptor: sound.descriptor,
          kind: sound.kind,
          audio: sound.audio,
        ),
      );
    });
  }

  testWidgets('a voice is recorded, handed to its chat and plays', (
    tester,
  ) async {
    await start(tester);
    final recording = dependencies.recording;
    expect(recording.kinds, contains(RecordKind.voice));
    final chat = _Chat();
    addTearDown(recording.open(chat, chat));
    final session = recording.session..switchKind(chat, RecordKind.voice);
    expect(session.start(chat), isTrue);
    expect(
      await until(() => session.phase.value is RecordPhase$RecordingHeld),
      isTrue,
      reason: '${session.phase.value}',
    );
    session.lock();
    await Future<void>.delayed(const Duration(seconds: 3));
    session.send();
    expect(
      await until(() => chat.takes.isNotEmpty),
      isTrue,
      reason: '${session.phase.value}',
    );

    final take = chat.takes.single;
    expect(take.duration, greaterThan(const Duration(seconds: 2)));
    expect(await recording.sizeOf(take.path), greaterThan(0));
    final media = dependencies.account.outbox.media;
    final key = media.mint();
    media.know(key, OutgoingSource.file(take.path));
    await plays(
      MediaItem(
        id: const MediaItemId('1.0'),
        kind: MediaItemKind.voice,
        descriptor: ContentDescriptor(
          key: key.contentKey!,
          mimeType: 'audio/ogg',
          duration: take.duration,
        ),
      ),
    );
    await File(take.path).delete();
  });
}

/// A chat that keeps what it is sent.
final class _Chat implements RecordingChat {
  final List<RecordedTake> takes = [];

  @override
  final ChatCapabilitiesSource capabilities = FakeChatCapabilitiesSource();

  @override
  ClosedChatRights closedRights() => ClosedChatRights(
    last: capabilities.value,
    resolve: () => capabilities.value,
  );

  @override
  bool offersOnce(RecordKind kind) => false;

  @override
  void keepText(String text) {}

  @override
  Future<bool> sendText(String text) async => false;

  @override
  Future<bool> send(RecordedTake take) async {
    takes.add(take);
    return true;
  }
}
