import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_presence.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/connection_status.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/attach_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_context.dart'
    show InitializationContext;
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/scrolling_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_documents.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart'
    show DescribeContent;
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart'
    show BuildContext, InheritedWidget, Widget;
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart'
    show AutoDownloadPolicy, MediaKey, PlaybackActivity, TrackedTransfers;
import 'package:mpx_library/mpx_library.dart' show FileOpener, MediaSaver;
import 'package:mpx_transfer/mpx_transfer.dart' show Transfers;
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:vector_graphics/vector_graphics.dart' show BytesLoader;

/// The app-lifetime objects the running app reads: the composition root of
/// the demo host.
///
/// Filled step by step by `$initializeDependencies`, in the order of its
/// steps; the fields are read only after it returns. Transient objects used
/// only during composition live on [InitializationContext], not here.
///
/// Nothing here is a service locator: a widget is handed what it needs, or
/// reads it with [Dependencies.of]. The per-chat controllers are the chat
/// screen's, and a disposed chat leaves all of this usable.
class Dependencies {
  /// A container over [config] that the steps fill.
  Dependencies({required this.config});

  /// The dependencies from the closest [InheritedDependencies].
  factory Dependencies.of(BuildContext context) =>
      InheritedDependencies.of(context);

  /// Puts the dependencies above [child].
  Widget inject(Widget child) =>
      InheritedDependencies(dependencies: this, child: child);

  /// Step timings of the initialization run that filled this container.
  late final InitializationMetrics initializationMetrics;

  /// The work the run started behind the first frame, by name, each
  /// settled once it ended (a failure is journaled, never thrown here):
  /// what a surface or a check waits on when it needs that work done.
  late final Map<String, Future<void>> startedWork;

  /// What the build was configured with.
  final AppConfig config;

  // --- Lifetime ---

  /// What the steps made, freed by [dispose]; set by the run that filled
  /// this container.
  late final TeardownStack teardowns;

  /// Whether [dispose] has run.
  bool get isDisposed => teardowns.isClosed;

  /// Frees what the steps made, in the reverse of the order they made it;
  /// an asynchronous close is started, not awaited (see [TeardownStack]).
  /// Idempotent. What the environment handed in is left as it is.
  void dispose() => teardowns.dispose();

  // --- Diagnostics ---

  /// Every diagnostics event of the process (the Logs screen's records): on
  /// disk at the app's start, in memory in a test.
  late final DiagnosticsJournal journal;

  // --- Stores ---

  /// The app database: the app's key-value values and the message cache's
  /// tables; a file on native platforms, the browser's storage on the web,
  /// in memory in a test or with the disk tiers off.
  late final Database database;

  /// The adapter every store writes through.
  late final KeyValueStore keyValueStore;

  /// What the user picked, per kind of content: the emoji recents, by
  /// frequency. The recent stickers and the GIF recents are the [library]'s.
  late final RecentsStore recents;

  /// The user's own lists: recent and favourite stickers, saved GIFs (the
  /// GIF recents) and installed packs, kept to the library's limits and
  /// persisted in its namespace. Sending a sticker adds it to the recents,
  /// sending a GIF saves it.
  late final ContentLibrary library;

  /// The variant chosen per emoji, the selected panel page and the dock
  /// choice.
  late final PreferenceStore preferences;

  /// The keyboard height remembered per orientation.
  late final KeyboardHeightStore keyboardHeights;

  /// The width the user dragged the docked panel to.
  late final DockWidthStore dockWidths;

  /// The saved reading position of each chat.
  late final ChatCenterBandStore centerBands;

  /// The unsent text of each chat's composer.
  late final DraftStore$Stored drafts;

  /// The device's copy of the chats' messages, which a chat already read
  /// opens from without a connection and after a restart: tables of the
  /// [database] (for this launch only where that is in memory).
  late final MessageCache messageCache;

  /// The server the account is on, by the seams it answers.
  late final AccountBackend backend;

  /// The account kept current by account sync: the chat list, the engine
  /// every chat follows and the outbox's receipts; null where the environment
  /// turned it off.
  late final AccountSync? accountSync;

  /// The account's presence (who types, who is online, the device's own
  /// status), beside [accountSync]; null where account sync is off.
  late final AccountPresence? presence;

  /// Who sees the user's last seen time and online status.
  late final StoredSetting<LastSeenPrivacy> lastSeen;

  /// Whether an emoji-only message is shown large and without a bubble.
  late final StoredSetting<bool> largeEmoji;

  /// How many regular emoji a message may hold and still be enlarged on
  /// desktop.
  late final StoredSetting<int> largeEmojiDesktopLimit;

  /// Whether the user hid the archive row above the chat list.
  late final StoredSetting<bool> archiveHidden;

  /// Whether the first archive's hint was shown on this device.
  late final StoredSetting<bool> archiveHintShown;

  /// Whether the archive's help sheet was shown on this device.
  late final StoredSetting<bool> archiveHelpShown;

  /// The user's one swipe action for the chat list.
  late final StoredSetting<ChatSwipeAction?> swipeAction;

  /// The language the user reads the app in.
  late final StoredSetting<AppLanguage> language;

  /// How round the message bubbles' corners are.
  late final StoredSetting<int> messageCorners;

  /// The clipboard every copy and paste goes through: plain text for other
  /// apps, and the text with its entities for this one (ADR 032). Not
  /// disposed: it holds nothing.
  late final RichClipboard clipboard;

  // --- Media ---

  /// Fires when the system asks for memory; the glyph atlas shares it.
  late final SystemMemoryPressure memoryPressure;

  /// Whether the chat list or the panel scrolls now, as the chat screen and
  /// its input set report it: the texture pool of [assets] waits with its
  /// creations while it does (ADR 043, "Pool").
  late final ScrollingSurfaces scrolling;

  /// The device photo library and the players its videos, the camera's
  /// captures and the chat's clips play on; made on the first read.
  late final DeviceLibrary deviceLibrary;

  /// The files the user sent as documents this session.
  late final SentDocuments sentDocuments;

  /// Decodes the previews of the media under the keys given ahead of their
  /// cells and answers how many are decoded (the media pipeline's
  /// `AssetPipeline.warmPreviews`): a chat calls it for the window it opens
  /// at. Warms nothing until the media pipeline is made.
  Future<int> Function(Iterable<MediaKey> keys) warmPreviews = _warmNothing;

  static Future<int> _warmNothing(Iterable<MediaKey> keys) async => 0;

  /// Where the attach sheet's camera keeps each shot: the bytes store the
  /// pipeline and the library players read captures from.
  late final CaptureCache captureCache;

  /// What decides whether missing media downloads by itself: the platform's
  /// limits per conversation class over the device's network class, weighed
  /// per surface by the kind of chat it shows
  /// (`ChatDeliveryKind.downloadContext`); the panel's catalogue previews
  /// always download
  /// (`PanelCatalogViewport.catalogDownloadContext`); an SVG document's
  /// preview never does (`SvgDocumentPreview.downloadContext`).
  late final AutoDownloadPolicy autoDownload;

  /// The asset cache the panel pages and the composer's inline content draw
  /// through. Glyphs are baked sprites where an atlas is registered with it
  /// and text where none is.
  late final ContentAssetScope assets;

  /// Whether the device is saving power; the clock pauses while it is true.
  ///
  /// A stub switch: the example detects nothing. A host sets it from the
  /// battery saver (macOS and Windows: Low Power Mode and Battery Saver; see
  /// docs/host-integration.md) and may combine several signals.
  late final ValueNotifier<bool> lowPower;

  /// Turns the app's focus and visibility, [lowPower], the system's
  /// reduced-motion setting and the overlays over the chat into pause layers
  /// of [assets]'s clock. `holdOverlay` is what the navigator observer calls.
  late final PlaybackActivity activity;

  /// The wallpaper patterns' artwork; a downloaded one is kept compiled in
  /// the bytes store.
  late final Map<String, BytesLoader> wallpaperArtwork;

  // --- Emoji ---

  /// The emoji structure.
  late final EmojiCatalog catalog;

  /// The shipped keyword packs.
  late final KeywordSource keywords;

  /// Which glyphs the system cannot draw.
  late final MissingGlyphProbe glyphProbe;

  /// The art version in the atlas cache key: the probe's, unless the
  /// environment gave one.
  late final GlyphArtVersionSource glyphArtVersion;

  /// Shows the probe each cell the bake draws.
  late final GlyphBakeObserver glyphBakeObserver;

  /// Where baked pages persist, or null to bake in memory every launch.
  late final GlyphCacheStore? glyphCache;

  /// The recents as the panel shows them: those of [recents] as of the last
  /// `commit`. A pick is recorded in [recents] at once and listed here when
  /// the host commits, so the grid does not reorder under the finger that is
  /// picking from it.
  late final DeferredRecentsStore recentsShown;

  /// The emoji collections.
  late final EmojiCollectionSource emojiSource;

  /// Emoji search.
  late final EmojiSearchSource emojiSearch;

  // --- Packs and the panel's pages ---

  /// The Giphy clips this session lists and plays, or null without a key.
  late final GiphyContent? giphy;

  /// The local corpus of Lottie stickers; [CorpusStickerPack.none] when the
  /// build has none.
  late final CorpusStickerPack corpus;

  /// What the host knows of a key beyond the bundled packs: the corpus and
  /// the Giphy clips this session listed.
  late final DescribeContent describe;

  /// Every pack by its id, as a content's descriptor names it: the bundled
  /// packs and the local corpus.
  late final PackSource packs;

  /// The [library] as the panel shows it: as of the last commit, except that
  /// what leaves the library leaves it at once and an edit the user asks for
  /// (`DeferredLibraryView.apply`) shows at once. The record of a send
  /// (`DeferredLibraryView.record`) waits.
  late final DeferredLibraryView libraryShown;

  /// The panel's content previews: the one that is up (which back closes
  /// first) and the [library] their menus read.
  late final ContentPreviewController previews;

  /// What the emoji page lists: the collections of [emojiSource], then the
  /// installed packs of custom emoji in the library's order. It owns none.
  late final CollectionSource emojiPageSource;

  /// What the stickers page lists: the favourite stickers, the recent
  /// stickers, then the installed sticker packs in the library's order. It
  /// owns none.
  late final CollectionSource stickerPageSource;

  /// What the GIF page lists: the saved GIFs, then Giphy's trending clips
  /// when there is a key. It owns none.
  late final CollectionSource gifPageSource;

  /// Search of Giphy for the GIF page, or null without a key.
  late final SearchSource? gifSearch;

  /// What the GIF page's search lists before anything is typed: Giphy's
  /// trending clips alone, the list the page shows under its recents (so no
  /// second request), or null without a key. It owns none.
  late final CollectionSource? gifSuggestions;

  /// What the panel lists, as its pages and the pack sheets read it.
  PanelContent get panel => PanelContent(
    emoji: EmojiPanelContent(
      collections: emojiPageSource,
      search: emojiSearch,
      emoji: emojiSource,
      catalog: catalog,
      preferences: preferences,
      assets: assets,
      previews: previews,
      scrolling: scrolling,
      memoryPressure: memoryPressure,
      glyphCache: glyphCache,
      glyphArtVersion: glyphArtVersion,
      glyphBakeObserver: glyphBakeObserver,
    ),
    media: MediaPanelContent(
      gifs: gifPageSource,
      gifSearch: gifSearch,
      gifSuggestions: gifSuggestions,
      stickers: stickerPageSource,
      assets: assets,
      previews: previews,
      trace: mediaTrace,
    ),
    packs: PackContent(
      source: packs,
      library: library,
      libraryShown: libraryShown,
      assets: assets,
      previews: previews,
    ),
    recents: recents,
    recentsShown: recentsShown,
    describe: describe,
  );

  // --- The composer ---

  /// What a chat's composer takes from the app.
  ComposerDependencies get composer => ComposerDependencies(
    panel: panel,
    mentions: backend.mentions,
    clipboard: clipboard,
    keyboardHeights: keyboardHeights,
    dockWidths: dockWidths,
  );

  /// What attaching takes from the app.
  AttachDependencies get attach => AttachDependencies(
    library: deviceLibrary,
    captures: captureCache,
    saver: saver,
    documents: sentDocuments,
    options: keyValueStore,
    samplesGlass: tuning.sheetSamplesGlass,
    emoji: panel.emoji,
    recents: recents,
    keyboardHeights: keyboardHeights,
  );

  // --- Outgoing messages and saves ---

  /// The outgoing messages of every chat: the outbox and each
  /// chat's binding (`AppOutbox.chat`).
  late final AppOutbox outbox;

  /// The account's chats, each opened over its history on the account's
  /// server: for a screen, and for a send with none.
  late final ChatRepository chats;

  /// The app's connection status (waiting for network, connecting,
  /// updating, online) and what the headers show of it.
  late final DemoConnection connection;

  /// The transfer engine the outbox's jobs run in, for a debug panel; null
  /// when the environment gave the outbox a fake.
  late final Transfers? transfers;

  /// The ask for the notification permission (the message notices', and
  /// on Android the transfer envelope's too), run when the chat list first
  /// shows (`NotificationPromptGate`); null where nothing is asked at the
  /// start (a desktop without a permission, the web, a test).
  late final NotificationPrompt? notificationPrompt;

  // --- Notifications ---

  /// The notification permission as the platform asks for it: the
  /// settings' row and the web's suggestion row ask through it; null where
  /// there is none to ask.
  late final NotificationAccessPort? notificationAccess;

  /// Chats a tapped notification or banner opens; the app's router opens
  /// them as a row does (`ChatOpenRouter`).
  final ChatOpenRequests chatOpens = ChatOpenRequests();

  /// The notification settings (per kind of chat on the server, in-app and
  /// badge on the device); null without account sync.
  late final NotificationSettingsStore? notificationSettings;

  /// The account's message notifications beside [accountSync]: the board,
  /// the banner, the chat being read; null without account sync.
  late final AccountNotifications? notifications;

  /// The one media saver: the chat's menus, the viewer and the debug panel
  /// save through it.
  late final MediaSaver saver;

  /// Where a content's whole bytes are on the device, as the saver reads
  /// them: the local sources (the user's outgoing items, the sent
  /// documents, the bundle) first, then the transfer engine, which also
  /// downloads what is not local. The file actions lease from it too. Null
  /// without an engine.
  late final TrackedTransfers? localContent;

  /// Opens a file with the system and shows a saved one in its folder: the
  /// chat's file actions go through it.
  late final FileOpener fileOpener;

  // --- Lab ---

  /// The lab's part of the app's seams; null in a build without the lab, or
  /// with every tool of it off.
  AppLab? lab;

  /// The values playback and the surfaces over it run with.
  PlaybackTuning get tuning => lab?.tuning ?? PlaybackTuning.standard;

  /// What watches the media path.
  MediaTrace get mediaTrace => lab?.trace ?? MediaTrace.none;
}

/// {@template inherited_dependencies}
/// Hands the app's [Dependencies] to the subtree.
/// {@endtemplate}
class InheritedDependencies extends InheritedWidget {
  /// {@macro inherited_dependencies}
  const InheritedDependencies({
    required this.dependencies,
    required super.child,
    super.key,
  });

  /// The container the subtree reads.
  final Dependencies dependencies;

  /// The dependencies from the closest instance of this class that encloses
  /// [context], if any.
  static Dependencies? maybeOf(BuildContext context) =>
      (context
                  .getElementForInheritedWidgetOfExactType<
                    InheritedDependencies
                  >()
                  ?.widget
              as InheritedDependencies?)
          ?.dependencies;

  static Never _notFoundInheritedWidgetOfExactType() => throw ArgumentError(
    'Out of scope, not found inherited widget '
        'a InheritedDependencies of the exact type',
    'out_of_scope',
  );

  /// The dependencies from the closest instance of this class that encloses
  /// [context].
  static Dependencies of(BuildContext context) =>
      maybeOf(context) ?? _notFoundInheritedWidgetOfExactType();

  // The container is fixed for the process: nothing below ever rebuilds
  // because of it.
  @override
  bool updateShouldNotify(InheritedDependencies oldWidget) => false;
}
