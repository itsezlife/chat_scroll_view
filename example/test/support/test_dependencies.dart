import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/transcription_composition.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, NoticeStrings, NotificationPolicy, RichClipboard;
import 'package:content_model/testing.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:glyph_atlas/glyph_atlas.dart' show GlyphCacheStore;
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals;
import 'package:mpx/testing.dart' show FakeDeviceSignals;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart'
    show FakeKeyboardLanguages, FakeSoundHands;
import 'package:mpx_cues/testing.dart' show FakeHapticPlayer, FakeSampleHands;
import 'package:mpx_library/mpx_library.dart' show MediaLibrary, MediaSaver;
import 'package:mpx_library/testing.dart';
import 'package:mpx_lottie/mpx_lottie.dart' show LottieEngine;
import 'package:mpx_player/mpx_player.dart' show PlayerPool;
import 'package:mpx_speech/mpx_speech.dart' show DeviceSpeech;
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;
import 'package:mpx_video_decoder/mpx_video_decoder.dart' show VideoEngine;

import 'device_speech_fake.dart';

/// The configuration of a test that names none: the bundled comments, each
/// chat of the list with its own history.
const AppConfig testConfig = AppConfig(
  bundledMessages: BundledMessages.comments,
);

/// The environment of a test: nothing on disk, no process policy touched,
/// and every platform part a stand-in.
///
/// [storage] is the key-value store a test may pre-fill and read back;
/// [loader] replaces the bundle read (to observe it). The clipboard is a
/// `FakeRichClipboard` unless [clipboard] is given, which a test reads back.
///
/// [config] is the build's configuration: one without defines unless given.
///
/// Neither Giphy nor a local sticker corpus is on unless [config]'s Giphy key
/// (with a fake [giphyHttpClient]) or [corpus] says so: a test never sends a request,
/// and never lists files a maintainer keeps on their machine.
///
/// Lottie and video playback are off unless [startLottie] or [startVideo]
/// say otherwise: the platform without the library, which every host must
/// handle, and no render isolate in the many tests that do not draw
/// stickers.
///
/// Presence is off unless [presence] says so: an online peer's grant is a
/// timer that would outlive the test.
///
/// Account sync is off unless [accountSync] says so: the demo chats hear the
/// server's deliveries directly, and no sync engine runs behind a test that
/// does not exercise it.
///
/// The chats open with their own bundled comments ([testConfig]); a [config]
/// of a test's own names its messages itself.
///
/// Over the Supabase backend the project is [supabase] (an in-memory server's,
/// `BackendServer$Fake.project`): a test opens no client of its own.
///
/// The outbox makes its jobs through [outboxTransfers] (a new fake unless
/// given), so a test scripts the jobs' states and no engine journals on
/// disk; with [transferEngine] it is the app's own engine, whose journal
/// needs a [cacheDirectory]. The media saver is a `FakeMediaSaver` unless [startSaver] makes
/// another: no test reaches the platform's save channel. The device library
/// is the one [mediaLibrary] makes, the platform's unless given, and the
/// viewers' videos play on [videoPlayers], the platform's unless given.
///
/// [cacheDirectory] gives the disk tiers folders (none: everything in
/// memory), [databaseDirectory] the app database's (none: in memory),
/// [config]'s disk switch is theirs and [glyphCache] keeps the baked pages.
InitializationEnvironment testEnvironment({
  AppConfig config = testConfig,
  KeyValueStore? storage,
  EmojiAssetLoader? loader,
  RichClipboard? clipboard,
  LottiePlaybackStarter startLottie = _noLottie,
  VideoPlaybackStarter startVideo = _noVideo,
  Future<LottieEngine> Function() startLottieEngine = _noEngine,
  Future<VideoEngine> Function() startVideoEngine = _noEngine,
  http.Client? giphyHttpClient,
  CorpusStickerPack corpus = CorpusStickerPack.none,
  IDeviceSignals? deviceSignals,
  FakeOutboxTransfers? outboxTransfers,
  MediaSaverStarter startSaver = _fakeSaver,
  MediaLibrary? Function()? mediaLibrary,
  PlayerPool Function()? videoPlayers,
  Future<String?> Function(String name)? cacheDirectory,
  Future<String?> Function()? databaseDirectory,
  GlyphCacheStore? glyphCache,
  bool accountSync = false,
  bool presence = false,
  PlatformNotificationsStarter notifications = _fakeNotifications,
  SoundPorts Function() sound = _fakeSound,
  ServerSpeechStarter serverSpeech = _noServerSpeech,
  DeviceSpeech? deviceSpeech,
  List<Locale> keyboards = const [],
  Future<void> Function()? firstFrame,
  Duration serverLatency = Duration.zero,
  Map<ChatServerRequest, String> serverRefusals = const {},
  SupabaseProject? supabase,
  AccountSeed? seed,
  bool transferEngine = false,
  Duration? peerReadDelay,
}) => InitializationEnvironment(
  config: config,
  startChatServer:
      (
        store, {
        required messages,
        required showcaseClips,
        required showcaseFiles,
        required readDelay,
      }) async {
        final server = await switch (seed) {
          final seed? => ChatServer$Fake.load(
            store,
            seed: seed,
            readDelay: readDelay,
          ),
          null => BundledAccount.serve(
            store,
            messages: messages,
            showcaseClips: showcaseClips,
            showcaseFiles: showcaseFiles,
            readDelay: readDelay,
          ),
        };
        return server..requests.refusals.addAll(serverRefusals);
      },
  openSupabase: ({required url, required publishableKey}) async =>
      supabase ??
      (throw StateError('This test gave no Supabase project to open')),
  accountSync: accountSync,
  presence: presence,
  // No plugin channel: a fake sink records what the model draws.
  notifications: notifications,
  // No sound and no channel.
  sound: sound,
  // Nobody hears, and nothing is sent or fetched.
  serverSpeech: serverSpeech,
  deviceSpeech:
      ({
        required platform,
        required folder,
        required conditions,
        required fetchesOn,
        required isHot,
        required memoryWarning,
        required candidates,
        required lastHeard,
        required isKeyboardUp,
      }) => deviceSpeech ?? DeviceSpeech$Fake(),
  // No test reaches the platform's keyboards.
  keyboards: () => FakeKeyboardLanguages(keyboards),
  // No frame of the app is pumped: the work for after it runs at once,
  // unless a test holds it.
  firstFrame: firstFrame,
  serverLatency: serverLatency,
  ownsProcess: false,
  cacheDirectory: cacheDirectory,
  databaseDirectory: databaseDirectory,
  glyphCache: () => (cache: glyphCache, artVersion: null),
  startSaver: startSaver,
  // No test reaches the platform's open channel.
  fileOpener: FakeFileOpener(),
  mediaLibrary: mediaLibrary,
  videoPlayers: videoPlayers,
  startLottie: startLottie,
  startVideo: startVideo,
  startLottieEngine: startLottieEngine,
  startVideoEngine: startVideoEngine,
  giphyHttpClient: giphyHttpClient,
  corpus: corpus,
  keyValueStore: storage ?? FakeKeyValueStore(),
  // The platform's signals have no plugin under test: their channel's
  // missing-plugin error lands asynchronously in whichever test runs then.
  deviceSignals: deviceSignals ?? FakeDeviceSignals(),
  assetLoader: loader ?? rootBundle.loadString,
  clipboard: clipboard ?? FakeRichClipboard(),
  // No transfer engine unless asked for: the outbox's jobs are a fake's, which
  // a test moves (`FakeOutboxTransfers`).
  outboxTransfers: transferEngine
      ? null
      : outboxTransfers ?? FakeOutboxTransfers(),
  // No peer reads on a timer unless asked for: a test reads on purpose
  // (`markRead`), and no timer outlives it.
  peerReadDelay: peerReadDelay,
  // Its answers come with no timer of their own; a test that wants a slow
  // server says so (`ChatServer$Fake.requests`).
);

/// The app's dependencies over [testEnvironment], for host-integration
/// tests; see there for what each part is.
Future<Dependencies> createTestDependencies({
  AppConfig config = testConfig,
  KeyValueStore? storage,
  EmojiAssetLoader? loader,
  LottiePlaybackStarter startLottie = _noLottie,
  VideoPlaybackStarter startVideo = _noVideo,
  Future<LottieEngine> Function() startLottieEngine = _noEngine,
  Future<VideoEngine> Function() startVideoEngine = _noEngine,
  http.Client? giphyHttpClient,
  CorpusStickerPack corpus = CorpusStickerPack.none,
  FakeOutboxTransfers? outboxTransfers,
  MediaSaverStarter startSaver = _fakeSaver,
  MediaLibrary? Function()? mediaLibrary,
  PlayerPool Function()? videoPlayers,
  Future<String?> Function()? databaseDirectory,
  bool accountSync = false,
  bool presence = false,
  PlatformNotificationsStarter notifications = _fakeNotifications,
  SoundPorts Function() sound = _fakeSound,
  ServerSpeechStarter serverSpeech = _noServerSpeech,
  DeviceSpeech? deviceSpeech,
  SupabaseProject? supabase,
  IDeviceSignals? deviceSignals,
  Duration serverLatency = Duration.zero,
  Map<ChatServerRequest, String> serverRefusals = const {},
  AccountSeed? seed,
  Duration? peerReadDelay,
}) => $initializeDependencies(
  environment: testEnvironment(
    config: config,
    accountSync: accountSync,
    presence: presence,
    supabase: supabase,
    deviceSignals: deviceSignals,
    notifications: notifications,
    sound: sound,
    serverSpeech: serverSpeech,
    deviceSpeech: deviceSpeech,
    storage: storage,
    loader: loader,
    startLottie: startLottie,
    startVideo: startVideo,
    startLottieEngine: startLottieEngine,
    startVideoEngine: startVideoEngine,
    giphyHttpClient: giphyHttpClient,
    corpus: corpus,
    outboxTransfers: outboxTransfers,
    startSaver: startSaver,
    mediaLibrary: mediaLibrary,
    videoPlayers: videoPlayers,
    databaseDirectory: databaseDirectory,
    serverLatency: serverLatency,
    serverRefusals: serverRefusals,
    seed: seed,
    peerReadDelay: peerReadDelay,
  ),
);

PlatformNotifications _fakeNotifications({
  required NoticeStrings strings,
  required NotificationPolicy policy,
  required KeyValueStore store,
  TransferEnvelope? envelope,
  NoticeToneUri? toneUri,
}) => HeadlessNotifications(FakeNotificationSink());

ClipRecogniser? _noServerSpeech(AppConfig config, TeardownStack teardowns) =>
    null;

SoundPorts _fakeSound() => SoundPorts(
  platform: SoundPlatform.desktop,
  hands: FakeSoundHands(),
  samples: FakeSampleHands(),
  hapticsOf: (_) => FakeHapticPlayer(),
);

MediaSaver _fakeSaver({TrackedTransfers? transfers}) =>
    FakeMediaSaver(transfers: transfers);

Future<LottiePlayback?> _noLottie({
  required PlaybackClock clock,
  required Listenable memoryPressure,
  FrameTexturePool? textures,
  String? cacheDirectory,
  IBytesStore? bytesStore,
}) async => null;

Future<Never> _noEngine() async => throw UnsupportedError('No engine');

Future<VideoPlayback?> _noVideo({
  required PlaybackClock clock,
  required Listenable memoryPressure,
  FrameTexturePool? textures,
}) async => null;

/// What a test over the in-process server and a synced account reads of its
/// [Dependencies].
extension TestServer on Dependencies {
  /// The account's update log, which a test posts to as the server would.
  SyncSource$Fake get serverLog => (account.backend as AccountBackend$Fake).log;

  /// The account's sync; the test asked for one (`accountSync: true`).
  AccountSync get accountSync => (account as Account$Synced).sync;

  /// The notices of the synced account's messages.
  AccountNotifications get notices => _notices.messages;

  /// The notification settings of the synced account.
  NotificationSettingsStore get notificationSettings => _notices.settings;

  /// The tones the account can choose from.
  ToneCatalog$Device get tones => _notices.tones;

  NotificationsGroup$Synced get _notices =>
      notifications as NotificationsGroup$Synced;
}
