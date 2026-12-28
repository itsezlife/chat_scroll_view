/// A voice plays only once it is here whole on a phone and in a browser: what
/// the server keeps is downloaded, what the user made is here already.
///
/// **Seam:** the app's start over its own transfer engine, with fake engines
/// of sound.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_assets/content_assets.dart';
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

  Future<Dependencies> start(
    SoundPlatform platform,
    FakePlayerBackend engines, {
    Map<ChatServerRequest, String> refusals = const {},
  }) async {
    // The engine reaches for no system service of a phone.
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final files = Directory.systemTemp.createTempSync('voice_whole_');
    addTearDown(() => files.deleteSync(recursive: true));
    final dependencies = await $initializeDependencies(
      environment: testEnvironment(
        transferEngine: true,
        serverRefusals: refusals,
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
    return dependencies;
  }

  // Plays a voice of [descriptor] and gives what its slot settles on.
  Future<PlaybackSlotState> played(
    Dependencies dependencies,
    ContentDescriptor descriptor,
  ) async {
    final AppPlayback(:player, :entriesOf) = dependencies.playback;
    final sentAt = DateTime(2026, 12, 26);
    final [entry] = entriesOf(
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
            descriptor: descriptor,
            kind: MediaItemKind.voice,
          ),
        ],
      ),
    );
    player.play(entry.toItem()!);
    final state = player.voice.state;
    for (var i = 0; i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (state.value is! PlaybackSlotState$Loading) break;
    }
    return state.value;
  }

  for (final platform in SoundPlatform.values) {
    test('a voice the server keeps plays by the rules of '
        '${platform.name}', () async {
      final dependencies = await start(platform, FakePlayerBackend());
      expect(
        await played(dependencies, BundledSounds.hello.descriptor),
        isA<PlaybackSlotState$Playing>(),
      );
    });
  }

  test('a row brings the file of a voice to the device, and says so', () async {
    final dependencies = await start(
      SoundPlatform.android,
      FakePlayerBackend(),
    );
    for (final sound in BundledSounds.all) {
      // A round video is drawn, by a decoder no test has.
      if (sound.kind == MediaItemKind.round) continue;
      final row = dependencies.assets.media.attach(
        sound.key.mediaKey,
        const AssetSpec(pixelWidth: 132, pixelHeight: 132),
        const AssetProfile(),
      );
      addTearDown(row.detach);
      expect(row.transfer, isNot(AssetTransfer.none), reason: sound.name);
      for (var i = 0; i < 100 && row.transfer != AssetTransfer.none; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(
        row.transfer,
        AssetTransfer.none,
        reason: '${sound.name}: ${row.lastError}',
      );
      expect(row.lastError, isNull, reason: sound.name);
    }
  });

  test('the user\'s own voice plays from its file, which no server has '
      'yet', () async {
    final dependencies = await start(
      SoundPlatform.android,
      FakePlayerBackend(),
    );
    final recorded = File(
      '${Directory.systemTemp.createTempSync('own_voice_').path}/take.ogg',
    )..writeAsBytesSync([1, 2, 3]);
    addTearDown(() => recorded.parent.deleteSync(recursive: true));
    final media = dependencies.account.outbox.media;
    final key = media.mint();
    media.know(key, OutgoingSource.file(recorded.path));

    expect(
      await played(
        dependencies,
        ContentDescriptor(key: key.contentKey!, mimeType: 'audio/ogg'),
      ),
      isA<PlaybackSlotState$Playing>(),
    );
  });

  test(
    'a voice the server refuses fails, and does not wait for ever',
    () async {
      final engines = FakePlayerBackend();
      final dependencies = await start(
        SoundPlatform.android,
        engines,
        refusals: {ChatServerRequest.file: 'not_now'},
      );
      expect(
        await played(dependencies, BundledSounds.hello.descriptor),
        isNot(isA<PlaybackSlotState$Loading>()),
      );
      expect(engines.live, isEmpty);
    },
  );
}
