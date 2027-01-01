import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:flutter/foundation.dart';

/// What a build of the app is configured with: every `--dart-define` it
/// understands, typed, read once at the start by [AppConfig.fromEnvironment]
/// and handed down from there.
///
/// The initialization takes it from its environment and keeps it on the
/// dependencies; what needs one value is given that value. A test builds the
/// value it wants instead of setting defines.
@immutable
final class AppConfig {
  /// A configuration; what is not given is what a build without defines has.
  const AppConfig({
    this.backend = AppBackend.fake,
    this.bundledMessages = BundledMessages.commentsWithShowcase,
    this.startAt = StartDestination.chatList,
    this.supabaseUrl = defaultSupabaseUrl,
    this.supabasePublishableKey = '',
    this.backendChatId = defaultBackendChatId,
    this.messageLengthMax = defaultMessageLengthMax,
    this.uploadServer,
    this.giphyApiKey = '',
    this.speechKey = '',
    this.corpusDirectory = '',
    this.resolveHistoryLinkPreviews = false,
    this.wallpaper = WallpaperChoice.mask,
    this.wallpaperArtwork = WallpaperArtwork.bundled,
    this.glassLite = false,
    this.frameTextures = false,
    this.lottieWorkers = 0,
    this.emojiArtVersion = '',
    this.diskCache = true,
    this.lab = const LabConfig(),
  });

  /// The configuration the build was given with `--dart-define` or
  /// `--dart-define-from-file`.
  ///
  /// A define of a closed set that names no value of it throws an
  /// [ArgumentError] with the define's name: a typo stops the start instead
  /// of quietly running the default.
  factory AppConfig.fromEnvironment() {
    final backend = AppBackend.fromValue(_Defines.chatSource);
    return AppConfig(
      backend: backend,
      bundledMessages: switch (backend) {
        AppBackend.fake => BundledMessages.fromValue(_Defines.chatSource),
        AppBackend.supabase => BundledMessages.commentsWithShowcase,
      },
      startAt: StartDestination.fromValue(_Defines.startAt),
      supabaseUrl: _Defines.supabaseUrl,
      supabasePublishableKey: _Defines.supabasePublishableKey.isNotEmpty
          ? _Defines.supabasePublishableKey
          : _Defines.supabaseAnonKey,
      backendChatId: _Defines.demoChatId,
      messageLengthMax: _Defines.messageLengthMax,
      uploadServer: switch (_Defines.chatUploadServer) {
        '' => null,
        final url => Uri.parse(url),
      },
      giphyApiKey: _Defines.giphyApiKey,
      speechKey: _Defines.deepgramSecret,
      corpusDirectory: _Defines.chatCorpusDir,
      resolveHistoryLinkPreviews: _Defines.resolveHistoryLinkPreviews,
      wallpaper: WallpaperChoice.fromValue(_Defines.wallpaper),
      wallpaperArtwork: WallpaperArtwork.fromValue(_Defines.wallpaperArtwork),
      glassLite: _Defines.glassLite,
      frameTextures: _Defines.frameTextures,
      lottieWorkers: _Defines.lottieWorkers,
      emojiArtVersion: _Defines.emojiArtVersion,
      diskCache: _Defines.diskCache,
      lab: const LabConfig(
        debugTools: _Defines.lab,
        scrollLab: _Defines.scrollLab,
        panelTrace: _Defines.panelTrace,
        frameCounterGifs: _Defines.frameCounterGifs,
      ),
    );
  }

  /// Whether the lab is built into the app at all: a build where it is false
  /// carries no lab code, whatever [lab] says.
  ///
  /// A constant, so that the compiler drops what only it reaches. One place
  /// tests it, the initialization step that composes the lab; everything
  /// else reads the seams that step fills.
  static const bool labBuilt = _Defines.lab;

  /// The local Supabase stack's address, unless the build names another.
  static const String defaultSupabaseUrl = 'http://127.0.0.1:54321';

  /// The backend's first chat, unless the build names another.
  static const int defaultBackendChatId = 1;

  /// The backend's own `message_length_max`, unless the build names another.
  static const int defaultMessageLengthMax = 4096;

  /// Which server the account is on.
  final AppBackend backend;

  /// The chat of the bundled messages, which the in-process server holds
  /// outside the account's list.
  static const ChatId bundledChat = ChatId('chat');

  /// The chat the app opens where none is named.
  ChatId get startChat => switch (backend) {
    AppBackend.fake => bundledChat,
    AppBackend.supabase => ChatId.ofBackend(backendChatId),
  };

  /// Whether a chat's id names the same conversation at the next launch, so
  /// that its reading position and unsent text are worth keeping: not over
  /// messages generated anew each time.
  bool get chatsOutliveLaunch => switch ((backend, bundledMessages)) {
    (AppBackend.fake, BundledMessages.showcase || BundledMessages.sizes) =>
      false,
    _ => true,
  };

  /// Which messages the in-process server's chat opens with; nothing over
  /// [AppBackend.supabase].
  final BundledMessages bundledMessages;

  /// The page the app starts on.
  final StartDestination startAt;

  /// The Supabase project's address.
  final String supabaseUrl;

  /// The Supabase project's publishable key, or its legacy JWT anon key where
  /// the build gives only that; empty without either.
  final String supabasePublishableKey;

  /// The backend chat opened where none is named.
  final int backendChatId;

  /// The most code points of plain text a message may have.
  ///
  /// The unit is the plain text, not the markdown body: delimiters and
  /// formatting cost nothing, and nothing is truncated to fit. The composer
  /// shows what remains and refuses a send over it.
  final int messageLengthMax;

  /// The development upload server uploads go to; null keeps them in the
  /// process.
  final Uri? uploadServer;

  /// What turns the GIF page's Giphy source on; empty leaves the page with
  /// the saved GIFs alone. Never logged.
  final String giphyApiKey;

  /// The key of a service that may write down voices and round videos, where
  /// the user chose it; empty leaves that to this device. Never logged. For the
  /// example only: whoever has the app has it, so a product's own server
  /// holds the key and asks the service.
  final String speechKey;

  /// A directory of sticker pack folders read from disk; empty for none.
  final String corpusDirectory;

  /// Whether a received message without a `linkPreview` field (history,
  /// older clients) has the URLs of its body looked up at receive time. Off,
  /// such a message shows no preview.
  final bool resolveHistoryLinkPreviews;

  /// Which wallpaper the chats show.
  final WallpaperChoice wallpaper;

  /// Where the wallpaper's pattern comes from.
  final WallpaperArtwork wallpaperArtwork;

  /// Whether glass paints flat, as under a host's low-power mode. On-device
  /// suites use it to tell the glass's share of a frame from the
  /// wallpaper's.
  final bool glassLite;

  /// Whether playing assets may take platform textures (ADR 043) where the
  /// platform has a texture host. Off, no host is made and every playing
  /// asset keeps its slot on a dynamic page.
  final bool frameTextures;

  /// The Lottie render isolates to start; 0 for the device's default. The
  /// pool is fixed at start.
  final int lottieWorkers;

  /// The fixed text that stands for the system's emoji art version in the
  /// glyph cache's key; empty for the glyph probe's own fingerprint.
  /// Changing it between two runs is how an OS emoji update is simulated.
  final String emojiArtVersion;

  /// Whether what the app fetches or renders is kept on disk between
  /// launches: the baked glyph pages, the rendered Lottie frames, Giphy's
  /// stills and clips, the app database with the message cache.
  ///
  /// Off, every launch starts cold and leaves no file behind: what a test, a
  /// measured run or a recorded net tape needs, since a file found on disk is
  /// a request never sent. The transfer engine's journal is the outbox's
  /// truth, not a cache, and stays on disk.
  final bool diskCache;

  /// The lab's switches; they matter in a build that carries the lab
  /// ([labBuilt]).
  final LabConfig lab;
}

/// The lab's switches: the debug and measuring tools a build carries.
@immutable
final class LabConfig {
  /// The switches: the debug tools on in a debug and a profile build, the
  /// rest off, unless given.
  const LabConfig({
    this.debugTools = !kReleaseMode,
    this.scrollLab = false,
    this.panelTrace = false,
    this.frameCounterGifs = false,
  });

  /// Whether a chat offers the debug tools in its header's menu, and a
  /// message its logs in its own.
  final bool debugTools;

  /// Whether the scroll lab is mounted: its switches, the frame log and the
  /// pointer tape.
  final bool scrollLab;

  /// Whether the panel's signals are logged, frame by frame.
  final bool panelTrace;

  /// Whether the panel's GIF page lists the frame counter clips first: a
  /// recording of the page scrolled off and back can then be read frame by
  /// frame.
  final bool frameCounterGifs;

  /// Whether any of the lab is on.
  bool get enabled => debugTools || scrollLab || panelTrace || frameCounterGifs;
}

/// Which server the account is on.
enum AppBackend {
  /// The server inside the app's own process: offline, and the test double.
  fake,

  /// The Supabase project the configuration names.
  supabase;

  /// The backend a `CHAT_SOURCE` of [value] asks for: `backend` is
  /// [supabase], every source of [BundledMessages] is [fake]'s. Throws on
  /// one that is neither.
  factory AppBackend.fromValue(String value) {
    if (value == 'backend') return supabase;
    BundledMessages.fromValue(value);
    return fake;
  }
}

/// Which bundled messages the in-process server's chat opens with.
enum BundledMessages {
  /// The bundled issue comments.
  comments,

  /// Generated rows of the inline layer and the emoji-only bodies.
  showcase,

  /// The comments, one round of the showcase bodies, then each chat's own
  /// closing messages as the newest.
  commentsWithShowcase,

  /// Runs of one-line, medium and long messages in every mix.
  sizes;

  /// The messages a `CHAT_SOURCE` of [value] asks for, the default for an
  /// empty one; throws on an unknown one.
  factory BundledMessages.fromValue(String value) => switch (value) {
    '' || 'comments+showcase' => commentsWithShowcase,
    'comments' => comments,
    'showcase' => showcase,
    'sizes' => sizes,
    _ => throw ArgumentError.value(
      value,
      'CHAT_SOURCE',
      'Not one of comments, showcase, comments+showcase, sizes, backend',
    ),
  };
}

/// The page the app starts on.
enum StartDestination {
  /// The chat list; a row pushes the chat, as a product opens one.
  chatList,

  /// The chat itself, as the root page.
  chat;

  /// The page a `START_AT` of [value] asks for, the default for an empty
  /// one; throws on an unknown one.
  factory StartDestination.fromValue(String value) => switch (value) {
    '' || 'list' => chatList,
    'chat' => chat,
    _ => throw ArgumentError.value(value, 'START_AT', 'Not one of list, chat'),
  };
}

/// Which wallpaper the chats show.
enum WallpaperChoice {
  /// The freeform gradient seen through the pattern.
  mask,

  /// The pattern over the gradient.
  softLight,

  /// The gradient of four colour points alone.
  freeform,

  /// A gradient of two colours.
  linear,

  /// One colour.
  solid,

  /// No wallpaper.
  none;

  /// The wallpaper a `WALLPAPER` of [value] asks for, the default for an
  /// empty one; throws on an unknown one.
  factory WallpaperChoice.fromValue(String value) => switch (value) {
    '' || 'mask' => mask,
    'softLight' => softLight,
    'freeform' => freeform,
    'linear' => linear,
    'solid' => solid,
    'none' => none,
    _ => throw ArgumentError.value(
      value,
      'WALLPAPER',
      'Not one of mask, softLight, freeform, linear, solid, none',
    ),
  };
}

/// Where the wallpaper's pattern comes from.
enum WallpaperArtwork {
  /// Compiled from SVG at build time.
  bundled,

  /// Fetched as gzipped SVG at run time, compiled on a worker and kept
  /// compiled in the bytes store.
  downloaded;

  /// The artwork a `WALLPAPER_ARTWORK` of [value] asks for, the default for
  /// an empty one; throws on an unknown one.
  factory WallpaperArtwork.fromValue(String value) => switch (value) {
    '' || 'bundled' => bundled,
    'downloaded' => downloaded,
    _ => throw ArgumentError.value(
      value,
      'WALLPAPER_ARTWORK',
      'Not one of bundled, downloaded',
    ),
  };
}

// The defines as the build gives them, and the only place one is read. Each
// comment is the define's row of the launch flags table in the README, word
// for word; the config's test compares them.
abstract final class _Defines {
  /// Which messages the app opens: `comments`, `showcase`,
  /// `comments+showcase` (the default), `sizes`, or `backend` for the
  /// Supabase backend's chats. Over the comments each chat of the list ends
  /// with its own closing messages.
  static const String chatSource = String.fromEnvironment('CHAT_SOURCE');

  /// The page the app starts on: `list` (the default) or `chat`.
  static const String startAt = String.fromEnvironment('START_AT');

  /// The Supabase project's address; the local stack's by default.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: AppConfig.defaultSupabaseUrl,
  );

  /// The Supabase project's publishable key.
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// The legacy JWT anon key, read when there is no publishable key.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// The backend chat opened where none is named; 1 by default.
  static const int demoChatId = int.fromEnvironment(
    'DEMO_CHAT_ID',
    defaultValue: AppConfig.defaultBackendChatId,
  );

  /// The most code points of plain text a message may have; 4096 by default.
  static const int messageLengthMax = int.fromEnvironment(
    'MESSAGE_LENGTH_MAX',
    defaultValue: AppConfig.defaultMessageLengthMax,
  );

  /// The development upload server's address; without it uploads stay in the
  /// process.
  static const String chatUploadServer = String.fromEnvironment(
    'CHAT_UPLOAD_SERVER',
  );

  /// The Giphy API key; without it the GIF page lists the saved GIFs alone.
  static const String giphyApiKey = String.fromEnvironment('GIPHY_API_KEY');

  /// The Deepgram key, a service that may write down voices and round videos
  /// where the user chose it; without it this device alone does.
  static const String deepgramSecret = String.fromEnvironment(
    'DEEPGRAM_SECRET',
  );

  /// A directory of sticker pack folders, read from disk (desktop only).
  static const String chatCorpusDir = String.fromEnvironment('CHAT_CORPUS_DIR');

  /// `true` looks up the links of received messages that came without a
  /// preview.
  static const bool resolveHistoryLinkPreviews = bool.fromEnvironment(
    'RESOLVE_HISTORY_LINK_PREVIEWS',
  );

  /// The chats' wallpaper: `mask` (the default), `softLight`, `freeform`,
  /// `linear`, `solid` or `none`.
  static const String wallpaper = String.fromEnvironment('WALLPAPER');

  /// Where the wallpaper's pattern comes from: `bundled` (the default) or
  /// `downloaded`.
  static const String wallpaperArtwork = String.fromEnvironment(
    'WALLPAPER_ARTWORK',
  );

  /// `true` paints glass flat, as under a low-power mode.
  static const bool glassLite = bool.fromEnvironment('GLASS_LITE');

  /// `true` lets playing assets take platform textures (Android, iOS,
  /// macOS).
  static const bool frameTextures = bool.fromEnvironment('FRAME_TEXTURES');

  /// The Lottie render isolates to start, 1 to 4; the device's default
  /// without it.
  static const int lottieWorkers = int.fromEnvironment('LOTTIE_WORKERS');

  /// A fixed text in place of the system's emoji art version, to simulate an
  /// OS emoji update.
  static const String emojiArtVersion = String.fromEnvironment(
    'EMOJI_ART_VERSION',
  );

  /// `false` keeps every disk cache in memory, so each launch starts cold;
  /// on by default.
  static const bool diskCache = bool.fromEnvironment(
    'DISK_CACHE',
    defaultValue: true,
  );

  /// Whether the build carries the lab: its debug tools, and what the
  /// switches below turn on. On by default in a debug and a profile build and
  /// where one of them is set; `false` leaves its code out (a measured
  /// profile run passes it).
  static const bool lab = bool.fromEnvironment(
    'LAB',
    defaultValue: !kReleaseMode || scrollLab || panelTrace || frameCounterGifs,
  );

  /// `true` mounts the scroll lab: its switches, the frame log and the
  /// pointer tape.
  static const bool scrollLab = bool.fromEnvironment('SCROLL_LAB');

  /// `true` logs the panel's signals, frame by frame.
  static const bool panelTrace = bool.fromEnvironment('PANEL_TRACE');

  /// `true` lists the frame counter clips first on the GIF page.
  static const bool frameCounterGifs = bool.fromEnvironment(
    'FRAME_COUNTER_GIFS',
  );
}
