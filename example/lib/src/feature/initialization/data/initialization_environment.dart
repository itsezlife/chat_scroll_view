import 'package:chat_outbox/chat_outbox.dart' show OutboxTransfers;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/platform/cache_directory.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/common/platform/database.dart'
    as database_platform;
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/transcription_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/emoji_glyph_cache.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech_engine.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, RichClipboard;
import 'package:emoji_data/emoji_data.dart' show EmojiAssetLoader;
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:glyph_atlas/glyph_atlas.dart'
    show GlyphArtVersionSource, GlyphCacheStore;
import 'package:http/http.dart' as http;
import 'package:mpx/mpx.dart' show IDeviceSignals;
import 'package:mpx_core/mpx_core.dart'
    show KeyboardLanguages, PlatformKeyboardLanguages;
import 'package:mpx_library/mpx_library.dart' show FileOpener, MediaLibrary;
import 'package:mpx_lottie/mpx_lottie.dart' show LottieEngine;
import 'package:mpx_player/mpx_player.dart' show PlayerPool;
import 'package:mpx_video_decoder/mpx_video_decoder.dart' show VideoEngine;
import 'package:rich_clipboard/rich_clipboard.dart' show SystemRichClipboard;

/// Where the baked emoji pages are kept between launches, and the art
/// version in their key; a null cache bakes in memory every launch, a null
/// version is [AppConfig.emojiArtVersion], else the glyph probe's.
typedef GlyphCacheSource =
    ({GlyphCacheStore? cache, GlyphArtVersionSource? artVersion}) Function();

/// What the initialization takes from outside the app: the process it runs
/// in, and the platform's adapters, folders and starters, or a test's
/// stand-ins for them.
///
/// The default is the app's own start. A test composes the same steps over
/// fakes, keeps everything in memory, and leaves the process as the test
/// binding set it up. What is handed in here stays the caller's: the steps
/// use it and never close it.
final class InitializationEnvironment {
  /// The environment of the app's start, or of a test that replaces parts.
  const InitializationEnvironment({
    required this.config,
    this.ownsProcess = true,
    this.cacheDirectory = environment_specific.$appCacheDirectory,
    this.databaseDirectory = database_platform.$databaseDirectory,
    this.keyValueStore,
    this.assetLoader,
    this.glyphCache = EmojiGlyphCache.open,
    this.languages = const <String>['ru', 'en'],
    this.clipboard = const SystemRichClipboard(),
    this.startLottie,
    this.startVideo,
    this.startLottieEngine = LottiePlayback.startEngine,
    this.startVideoEngine = VideoPlayback.startEngine,
    this.giphyHttpClient,
    this.corpus,
    this.deviceSignals,
    this.outboxTransfers,
    this.peerReadDelay = ChatServer$Fake.peerReadDelay,
    this.serverLatency = const Duration(milliseconds: 150),
    this.startChatServer = BundledAccount.serve,
    this.openSupabase = SupabaseProject.open,
    this.accountSync = true,
    this.presence = true,
    this.notifications = PlatformNotifications.platform,
    this.sound = SoundPorts.device,
    this.serverSpeech = TranscriptionComposition.server,
    this.deviceSpeech = DeviceSpeech$Engine.platform,
    this.keyboards = PlatformKeyboardLanguages.new,
    this.startSaver = ChatSaveWiring.platform,
    this.fileOpener,
    this.mediaLibrary,
    this.videoPlayers,
    this.firstFrame = firstFrameRasterized,
  });

  /// The process's first frame, rasterized: the binding's.
  static Future<void> firstFrameRasterized() =>
      WidgetsBinding.instance.waitUntilFirstFrameRasterized;

  /// What the build is configured with; every step and the app read it from
  /// here.
  final AppConfig config;

  /// Whether this run is the process's start, and so installs what is the
  /// process's alone: the error routing, the listener error policy, the
  /// controller observer, the input hooks, and the diagnostics journal on
  /// disk as the destination of every diagnostics policy.
  ///
  /// False in a test: those are the test binding's, and a test that changed
  /// them would leak into the tests after it. The journal is then in memory
  /// and freed with the rest.
  final bool ownsProcess;

  /// The folder named `name` of the app's cache, or null where there are no
  /// files (the web); null itself keeps everything in memory, as in a test.
  /// The bytes store, the Lottie frames, the transfer engine's journal and
  /// the diagnostics journal each have a folder.
  final Future<String?> Function(String name)? cacheDirectory;

  /// The folder [name] of the app's cache when the disk tiers are on; null
  /// keeps the tier in memory.
  Future<String?> diskCacheFolder(String name) async =>
      switch (cacheDirectory) {
        final directory? when config.diskCache => await directory(name),
        _ => null,
      };

  /// The folder the app database's file is kept in, or null where there are
  /// no files (the web keeps it in the browser's storage); null itself keeps
  /// it in memory, as in a test. Not the cache folder: the database holds the
  /// app's own values beside the disposable message cache, and the platform
  /// may clear a cache folder under storage pressure.
  final Future<String?> Function()? databaseDirectory;

  /// The adapter every store writes through; the platform's
  /// (`shared_preferences`) unless given.
  final KeyValueStore? keyValueStore;

  /// Reads the bundled emoji catalogue; the app bundle unless given.
  final EmojiAssetLoader? assetLoader;

  /// Where baked emoji pages are kept between launches (see
  /// `EmojiGlyphCache.open`); in memory with
  /// [AppConfig.diskCache] off.
  final GlyphCacheSource glyphCache;

  /// The ordered language set of emoji search, the app language first.
  final List<String> languages;

  /// The clipboard every copy and paste goes through.
  final RichClipboard clipboard;

  /// Starts the Lottie decoder; it answers null where there is none, and
  /// then nothing is registered. The platform's, as [config] tunes it,
  /// unless given.
  final LottiePlaybackStarter? startLottie;

  /// Starts the video decoder; it answers null where there is none. The
  /// platform's unless given.
  final VideoPlaybackStarter? startVideo;

  /// Starts the renderer the media editor draws vector animations with; fails
  /// where there is none, and then they stand still there.
  final Future<LottieEngine> Function() startLottieEngine;

  /// Starts the decoder the media editor reads videos with, as
  /// [startLottieEngine].
  final Future<VideoEngine> Function() startVideoEngine;

  /// Makes what hears voices on a server, where the user's settings send them
  /// there; the service [config] has a key for, unless given.
  final ServerSpeechStarter serverSpeech;

  /// Makes what hears voices on this device; the platform's unless given.
  final DeviceSpeechStarter deviceSpeech;

  /// Makes what tells the languages of the user's keyboards; the platform's
  /// unless given.
  final KeyboardLanguages Function() keyboards;

  /// The transport Giphy sends through; one is made (and closed) when null.
  final http.Client? giphyHttpClient;

  /// The local sticker corpus; null looks for one in the app bundle and in
  /// [AppConfig.corpusDirectory].
  final CorpusStickerPack? corpus;

  /// What the auto-download policy reads the network class from; the
  /// platform's (made and freed here) unless given.
  final IDeviceSignals? deviceSignals;

  /// What the outbox makes its publish jobs through: the transfer engine
  /// unless a test passes a fake, and then no engine is opened.
  final OutboxTransfers? outboxTransfers;

  /// How long after the user's message is stored the demo server's peer
  /// reads it (the second check); null leaves it unread, for a test that
  /// reads it on purpose (`ChatServer$Fake.markRead`).
  final Duration? peerReadDelay;

  /// How long the in-process server takes to answer, whatever it is asked; a
  /// test that waits for none gives zero.
  final Duration serverLatency;

  /// Starts the in-process server, once per run, where [config] names that
  /// backend: the chats `store` keeps of an earlier run, opening with
  /// `messages`, a showcase with `showcaseClips` among its bodies and
  /// `showcaseFiles` among its files. A test starts a server of its own.
  final Future<ChatServer$Fake> Function(
    KeyValueStore store, {
    required BundledMessages messages,
    required List<String> showcaseClips,
    required List<BundledItem> showcaseFiles,
    required Duration? readDelay,
  })
  startChatServer;

  /// Opens the Supabase project where [config] names that backend; a test
  /// answers one over an in-memory server.
  final Future<SupabaseProject> Function({
    required String url,
    required String publishableKey,
  })
  openSupabase;

  /// Whether the demo chats follow account sync: the demo server's update
  /// log, the sync engine over the app database's account cache, and the
  /// chat list it keeps. Off, the demo chats hear the server's deliveries
  /// directly and the connection acts its catch-up, as before account
  /// sync; a test that does not exercise sync leaves it off.
  final bool accountSync;

  /// Whether presence runs beside account sync: the peers' send actions
  /// and statuses, the device's own heartbeat. Off, the chat header keeps
  /// its fixed subtitle and the rows show no typing or dot; a test that
  /// does not exercise presence leaves it off, so no status timer (an
  /// online peer's grant) outlives it.
  final bool presence;

  /// Makes the platform's message notifications (the plugin on a device,
  /// the browser's on the web); a test passes headless ones over a fake
  /// sink, so no plugin channel is reached.
  final PlatformNotificationsStarter notifications;

  /// Makes the platform's side of the app's sound; a test passes fakes, so
  /// nothing sounds and no channel is reached.
  final SoundPorts Function() sound;

  /// Makes the media saver over the engine's tracked transfers (none when
  /// [outboxTransfers] stands in for the engine).
  final MediaSaverStarter startSaver;

  /// Opens files with the system: the platform's
  /// (`PlatformFileOpener.create`) unless given.
  final FileOpener? fileOpener;

  /// Makes the device library on its first use: the platform's (Android and
  /// iOS) unless given.
  final MediaLibrary? Function()? mediaLibrary;

  /// Makes the players the viewers play videos on, whoever gives them ends
  /// them: the platform's unless given.
  final PlayerPool Function()? videoPlayers;

  /// When the first frame is out: the work started to run after it (the
  /// journal's restore, the database's shrink, the panel's collections)
  /// waits for this. Null runs that work at once, as a test does, which
  /// pumps no frame of the app.
  final Future<void> Function()? firstFrame;
}
