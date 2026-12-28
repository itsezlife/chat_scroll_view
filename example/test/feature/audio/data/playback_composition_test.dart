/// The player as the app composes it: nothing of it is waited for, nothing
/// native is made before the first play, and what a chat opened reaches the
/// account.
///
/// **Seam:** `PlaybackComposition.compose` over fake engines.
library;

import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/opened_content_report.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/playback_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart' show Locale, ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TeardownStack teardowns;
  late Map<String, Future<void> Function()> started;
  late FakeKeyValueStore storage;

  setUp(() {
    teardowns = TeardownStack();
    started = {};
    storage = FakeKeyValueStore();
  });
  tearDown(() => teardowns.unwind());

  AppPlayback compose({
    PlayerEnginesOf? engines,
    ViewOnceDevice device = const ViewOnceDevice$None(),
  }) => PlaybackComposition.compose(
    teardowns: teardowns,
    start: (what, work, {afterFirstFrame = false, closeWaits = false}) {
      started[what] = work;
      return Future.value();
    },
    storage: storage,
    ports: SoundPorts(
      platform: SoundPlatform.android,
      hands: FakeSoundHands(),
      samples: null,
      hapticsOf: (_) => FakeHapticPlayer(),
      enginesOf: engines,
      viewOnceDevice: device,
    ),
    arbiter: FakeSoundArbiter(),
    library: DeviceLibrary(make: () => null),
    transfers: null,
    account: AccountCacheOwner.demo,
    hints: HintCounts(),
    self: () => null,
    mark: (_, _, _) async {},
    report: OpenedContentReport(
      server: _NoServer(),
      reachable: ValueNotifier(false),
      storage: storage,
      account: 'demo',
    ),
    l10n: () => lookupAppLocalizations(const Locale('en')),
  );

  const item = PlaybackItem(
    key: PlaybackItemKey('chat', 'a'),
    kind: SoundKind.voiceMessage,
    media: MediaKey.remote('a'),
    mimeType: 'audio/ogg',
  );

  test('what is remembered is read behind the first frame', () async {
    storage.failure = Exception('not read yet');
    final playback = compose();
    expect(started.keys, {
      'the playback memory',
      'the spent content',
      'the view once settings',
      'the hint counts',
      'the floating places',
      'what was opened',
    });

    storage.failure = null;
    playback.memory.keepPosition(item.key, const Duration(minutes: 2));
    for (final work in started.values) {
      await work();
    }
    expect(playback.memory.positionOf(item.key), const Duration(minutes: 2));
  });

  test('an item played once is kept from the screen by the device the platform '
      'gives', () async {
    final device = FakeViewOnceDevice();
    final playback = compose(
      device: device,
      engines: ({required library, required arbiter}) => PlayerBackends(
        table: PlayerEngineTable.$Android,
        backends: {PlayerEngineKind.system: FakePlayerBackend()},
      ),
    );
    await playback.once!.open(
      ViewOnceRequest(
        entry: ChatPlaybackEntry(
          chat: const CachedChatId('ann'),
          messageId: 1,
          item: MediaItem(
            id: const MediaItemId('1.0'),
            kind: MediaItemKind.voice,
            descriptor: const ContentDescriptor(key: ContentKey.document('a')),
            lifetime: MediaLifetime.once,
          ),
        ),
        peerName: 'Ann',
      ),
    );
    expect(device.guarded?.isHidden, isTrue);
  });

  test('a platform without engines refuses, and one with plays', () async {
    expect(compose().player.canPlay(item), isFalse);

    final engines = FakePlayerBackend();
    final playback = compose(
      engines: ({required library, required arbiter}) => PlayerBackends(
        table: PlayerEngineTable.$Android,
        backends: {PlayerEngineKind.system: engines},
      ),
    );
    expect(engines.created, isEmpty);
    playback.player.play(item);
    await pumpEventQueue();
    expect(engines.created, hasLength(1));
  });
}

final class _NoServer implements OpenedContentServer {
  @override
  Future<void> open(CachedChatId chat, Set<int> messages) =>
      throw const OpenedContentUnreachable();
}
