import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, NoticeStrings, NotificationPolicy, RichClipboard;
import 'package:content_model/testing.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:glyph_atlas/glyph_atlas.dart' show GlyphCacheStore;
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals;
import 'package:mpx/testing.dart' show FakeDeviceSignals;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart' show MediaLibrary, MediaSaver;
import 'package:mpx_library/testing.dart';
import 'package:mpx_lottie/mpx_lottie.dart' show LottieEngine;
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;
import 'package:mpx_video_decoder/mpx_video_decoder.dart' show VideoEngine;

/// The environment of a test: nothing on disk, no process policy touched,
/// and every platform part a stand-in.
///
/// [storage] is the key-value store a test may pre-fill and read back;
/// [loader] replaces the bundle read (to observe it). The clipboard is a
/// `FakeRichClipboard` unless [clipboard] is given, which a test reads back.
///
/// Neither Giphy nor a local sticker corpus is on unless [giphyApiKey] (with a
/// fake [giphyHttpClient]) or [corpus] says so: a test never sends a request,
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
/// The outbox makes its jobs through [outboxTransfers] (a new fake unless
/// given), so a test scripts the jobs' states and no engine journals on
/// disk. The media saver is a `FakeMediaSaver` unless [startSaver] makes
/// another: no test reaches the platform's save channel. The device library
/// is the one [mediaLibrary] makes, the platform's unless given.
///
/// [cacheDirectory] gives the disk tiers folders (none: everything in
/// memory), [databaseDirectory] the app database's (none: in memory),
/// [diskCache] is their switch and [glyphCache] keeps the baked pages.
InitializationEnvironment testEnvironment({
  KeyValueStore? storage,
  EmojiAssetLoader? loader,
  RichClipboard? clipboard,
  LottiePlaybackStarter startLottie = _noLottie,
  VideoPlaybackStarter startVideo = _noVideo,
  Future<LottieEngine> Function() startLottieEngine = _noEngine,
  Future<VideoEngine> Function() startVideoEngine = _noEngine,
  String giphyApiKey = '',
  http.Client? giphyHttpClient,
  CorpusStickerPack corpus = CorpusStickerPack.none,
  IDeviceSignals? deviceSignals,
  FakeOutboxTransfers? outboxTransfers,
  MediaSaverStarter startSaver = _fakeSaver,
  MediaLibrary? Function()? mediaLibrary,
  Future<String?> Function(String name)? cacheDirectory,
  Future<String?> Function()? databaseDirectory,
  bool diskCache = true,
  GlyphCacheStore? glyphCache,
  bool accountSync = false,
  bool presence = false,
  PlatformNotificationsStarter notifications = _fakeNotifications,
  Future<void> Function()? firstFrame,
}) => InitializationEnvironment(
  accountSync: accountSync,
  presence: presence,
  // No plugin channel: a fake sink records what the model draws.
  notifications: notifications,
  // No frame of the app is pumped: the work for after it runs at once,
  // unless a test holds it.
  firstFrame: firstFrame,
  ownsProcess: false,
  cacheDirectory: cacheDirectory,
  databaseDirectory: databaseDirectory,
  diskCache: diskCache,
  glyphCache: () => (cache: glyphCache, artVersion: null),
  startSaver: startSaver,
  // No test reaches the platform's open channel.
  fileOpener: FakeFileOpener(),
  mediaLibrary: mediaLibrary,
  startLottie: startLottie,
  startVideo: startVideo,
  startLottieEngine: startLottieEngine,
  startVideoEngine: startVideoEngine,
  giphyApiKey: giphyApiKey,
  giphyHttpClient: giphyHttpClient,
  corpus: corpus,
  keyValueStore: storage ?? FakeKeyValueStore(),
  // The platform's signals have no plugin under test: their channel's
  // missing-plugin error lands asynchronously in whichever test runs then.
  deviceSignals: deviceSignals ?? FakeDeviceSignals(),
  assetLoader: loader ?? rootBundle.loadString,
  clipboard: clipboard ?? FakeRichClipboard(),
  // No transfer engine: the outbox's jobs are a fake's, which a test moves
  // (`FakeOutboxTransfers`).
  outboxTransfers: outboxTransfers ?? FakeOutboxTransfers(),
  // No peer reads on a timer: a test reads on purpose (`markRead`), and no
  // timer outlives it.
  peerReadDelay: null,
);

/// The app's dependencies over [testEnvironment], for host-integration
/// tests; see there for what each part is.
Future<Dependencies> createTestDependencies({
  FakeKeyValueStore? storage,
  EmojiAssetLoader? loader,
  LottiePlaybackStarter startLottie = _noLottie,
  VideoPlaybackStarter startVideo = _noVideo,
  Future<LottieEngine> Function() startLottieEngine = _noEngine,
  Future<VideoEngine> Function() startVideoEngine = _noEngine,
  String giphyApiKey = '',
  http.Client? giphyHttpClient,
  CorpusStickerPack corpus = CorpusStickerPack.none,
  FakeOutboxTransfers? outboxTransfers,
  MediaSaverStarter startSaver = _fakeSaver,
  MediaLibrary? Function()? mediaLibrary,
  Future<String?> Function()? databaseDirectory,
  bool accountSync = false,
  PlatformNotificationsStarter notifications = _fakeNotifications,
}) => $initializeDependencies(
  environment: testEnvironment(
    accountSync: accountSync,
    notifications: notifications,
    storage: storage,
    loader: loader,
    startLottie: startLottie,
    startVideo: startVideo,
    startLottieEngine: startLottieEngine,
    startVideoEngine: startVideoEngine,
    giphyApiKey: giphyApiKey,
    giphyHttpClient: giphyHttpClient,
    corpus: corpus,
    outboxTransfers: outboxTransfers,
    startSaver: startSaver,
    mediaLibrary: mediaLibrary,
    databaseDirectory: databaseDirectory,
  ),
);

PlatformNotifications _fakeNotifications({
  required NoticeStrings strings,
  required NotificationPolicy policy,
  required KeyValueStore store,
  TransferEnvelope? envelope,
}) => HeadlessNotifications(FakeNotificationSink());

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
