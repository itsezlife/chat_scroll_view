/// Demo Supabase settings from `--dart-define` / `--dart-define-from-file`.
abstract final class DemoConfig {
  /// Supabase URL from `--dart-define`.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'http://127.0.0.1:54321',
  );

  static const String _supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: '',
  );

  static const String _supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Publishable (preferred) or legacy JWT anon key from `--dart-define-from-file`.
  static String get supabasePublishableKey => _supabasePublishableKey.isNotEmpty
      ? _supabasePublishableKey
      : _supabaseAnonKey;

  /// Demo chat id from `--dart-define`.
  static const int demoChatId = int.fromEnvironment(
    'DEMO_CHAT_ID',
    defaultValue: 1,
  );

  /// The most code points of plain text a message may have: the demo
  /// backend's `message_length_max` (4096 by default),
  /// from `--dart-define=MESSAGE_LENGTH_MAX`.
  ///
  /// The unit is the plain text, not the markdown body: delimiters and
  /// formatting cost nothing, and nothing is truncated to fit. The composer
  /// shows what remains and refuses a send over it.
  static const int messageLengthMax = int.fromEnvironment(
    'MESSAGE_LENGTH_MAX',
    defaultValue: 4096,
  );

  /// Which messages the app opens: `comments` (the bundled issue comments,
  /// the default), `showcase` (generated rows of the inline layer and the
  /// emoji-only bodies) or `comments+showcase` (the comments, then one round
  /// of the showcase bodies as the newest messages) or `sizes` (runs of
  /// one-line, medium and long messages in every mix) or `backend` (the demo
  /// Supabase backend's chat; the backend is started only for this source),
  /// from `--dart-define=CHAT_SOURCE=showcase`.
  static const String chatSource = String.fromEnvironment(
    'CHAT_SOURCE',
    defaultValue: 'comments+showcase',
  );

  /// Where the app starts: `list` (the chat list, a chat pushed from a row,
  /// the default) or `chat` (straight into the chat), from
  /// `--dart-define=START_AT=chat`.
  static const String startAt = String.fromEnvironment(
    'START_AT',
    defaultValue: 'list',
  );

  /// Which wallpaper the chats show: `mask` (the freeform gradient seen
  /// through the pattern, the default), `softLight` (the pattern over the
  /// gradient), `freeform`, `linear`, `solid` or `none`, from
  /// `--dart-define=WALLPAPER=freeform`. On-device suites compare them.
  static const String wallpaper = String.fromEnvironment(
    'WALLPAPER',
    defaultValue: 'mask',
  );

  /// Where the wallpaper's pattern comes from: `bundled` (compiled from SVG
  /// at build time, the default) or `downloaded` (gzipped SVG fetched at run
  /// time, compiled on a worker and kept compiled in the bytes store), from
  /// `--dart-define=WALLPAPER_ARTWORK=downloaded`.
  static const String wallpaperArtwork = String.fromEnvironment(
    'WALLPAPER_ARTWORK',
    defaultValue: 'bundled',
  );

  /// Whether glass paints flat, as under a host's low-power mode, from
  /// `--dart-define=GLASS_LITE=true`. On-device suites use it to tell the
  /// glass's share of a frame from the wallpaper's.
  static const bool glassLite = bool.fromEnvironment('GLASS_LITE');

  /// Whether playing assets may take platform textures (ADR 043) where the
  /// platform has a texture host (Android, iOS, macOS), from
  /// `--dart-define=FRAME_TEXTURES=true`. Off by default: no host is made and
  /// every playing asset keeps its slot on a dynamic page.
  static const bool frameTextures = bool.fromEnvironment('FRAME_TEXTURES');

  /// Whether the panel's GIF page lists the frame counter clips first
  /// (`FrameCounterPack`), from `--dart-define=FRAME_COUNTER_GIFS=true`: a
  /// recording of the page scrolled off and back can then be read frame by
  /// frame. Off by default: the page lists no bundled clip.
  static const bool frameCounterGifs = bool.fromEnvironment(
    'FRAME_COUNTER_GIFS',
  );

  /// Whether the scroll lab is mounted: the LAB switches, the frame log and
  /// the pointer tape, from `--dart-define=SCROLL_LAB=true`. Off, the app and
  /// its tests run without them.
  static const bool scrollLab = bool.fromEnvironment('SCROLL_LAB');

  /// Whether a received message without a `linkPreview` field (history,
  /// older clients) has the URLs of its body looked up at receive time, from
  /// `--dart-define=RESOLVE_HISTORY_LINK_PREVIEWS=true`. Off, such a message
  /// shows no preview (`ChatReceivedLinkPreview.read`).
  static const bool resolveHistoryLinkPreviews = bool.fromEnvironment(
    'RESOLVE_HISTORY_LINK_PREVIEWS',
  );

  /// Whether what the app fetches or renders is kept on disk between
  /// launches (the baked glyph pages, the rendered Lottie frames, Giphy's
  /// stills and clips, the app database with the message cache), from `--dart-define=DISK_CACHE=false`. On by
  /// default, as in a shipped client. Off, every launch starts cold and
  /// leaves no file behind: what a test, a measured run or a recorded net
  /// tape needs, since a file found on disk is a request never sent.
  static const bool diskCache = bool.fromEnvironment(
    'DISK_CACHE',
    defaultValue: true,
  );

  /// Whether the Supabase publishable key is set.
  static bool get hasSupabasePublishableKey =>
      supabasePublishableKey.isNotEmpty;
}
