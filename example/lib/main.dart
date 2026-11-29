import 'dart:async';

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/app/app_binding.dart';
import 'package:chat_scroll_view_example/src/app/app_chrome.dart';
import 'package:chat_scroll_view_example/src/app/app_services.dart';
import 'package:chat_scroll_view_example/src/app/app_surface_keyboard.dart';
import 'package:chat_scroll_view_example/src/app/environment_specific/cache_directory.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/app/notification_prompt_gate.dart';
import 'package:chat_scroll_view_example/src/app/overlay_pause_observer.dart';
import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/common/emoji_glyph_cache.dart';
import 'package:chat_scroll_view_example/src/common/environment_specific/host_environment.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/common/frame_rate_boost.dart';
import 'package:chat_scroll_view_example/src/common/glyph_warmup.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/mouse_back_button.dart';
import 'package:chat_scroll_view_example/src/common/pointer_tape.dart';
import 'package:chat_scroll_view_example/src/common/pre_ime_back.dart';
import 'package:chat_scroll_view_example/src/common/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/common/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/error_log.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_attach.dart'
    show AttachPicker;
import 'package:chat_scroll_view_example/src/features/chat/view/chat_page_route.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/widget_chat_screen.dart';
import 'package:chat_scroll_view_example/src/features/chat/wallpaper/demo_wallpaper.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_chat_theme.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/unread_separator.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/view/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/journal_store.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show BackdropSnapshotSource, GlassSource, SurfaceKeyboardObserver;
import 'package:content_model/content_model.dart' show ChatDiagnostics;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show BrowserContextMenu;
import 'package:http_bytes_cache/http_bytes_cache.dart' show BytesDiagnostics;
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show CacheDiagnosticsBridge;
import 'package:mpx_core/mpx_core.dart' show MpxDiagnostics;
import 'package:mpx_ui/mpx_ui.dart'
    show ViewerBackdropScope, ViewerBackdropZoom;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Entry point for the widget-based [ChatScrollView] demo.
void main() => l.capture<void>(
  () => runZonedGuarded<void>(() async {
    AppBinding();
    // Every error, in full, to the log the device keeps.
    logEveryError();
    if (DemoConfig.scrollLab) ScrollLab.install();
    FrameRateBoost.install();
    // In a browser a right-click opens the browser's own menu over the
    // app's (message menus, the composer's, the panel's) unless the app
    // takes it over.
    if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
    bindExamplePreImeBack(
      onBack: DemoConfig.scrollLab
          ? () => PointerTape.note(TapeSystemEvent.backPreIme)
          : null,
    );
    await bootApp(
      createServices: _createServices,
      appOf: (services) => ChatDemoApp(
        services: services,
        start: switch (DemoConfig.startAt) {
          'chat' => DemoStart.chat,
          _ => DemoStart.chatList,
        },
        chatDataSourceLoader: switch (DemoConfig.chatSource) {
          'showcase' => _loadShowcase,
          'comments+showcase' => _loadCommentsWithShowcase,
          'sizes' => _loadSizeMix,
          _ => null,
        },
      ),
    );
  }, reportTopLevelError),
  // Every log goes through `print`, so `adb logcat -s flutter`, `flutter run`
  // and `grep` all see it. Verbose levels follow `l`'s defaults.
  const LogOptions(
    handlePrint: true,
    printColors: false,
    output: LogOutput.print,
    outputInRelease: true,
  ),
);

// Four rounds of the showcase bodies: custom emoji in the text, spoilers,
// mentions and the emoji-only layouts.
Future<ChatDataSource> _loadShowcase() async => GeneratedChatDataSource(
  messageCount: ShowcaseBodies.all.length * 4,
  style: GeneratedMessageStyle.showcase,
);

// Runs of one-line, medium and long messages in every mix.
Future<ChatDataSource> _loadSizeMix() async => GeneratedChatDataSource(
  messageCount: sizeMixRun * 5 * 20,
  style: GeneratedMessageStyle.sizeMix,
);

// The bundled comments, then one round of the showcase bodies, then the media
// messages as the newest.
Future<ChatDataSource> _loadCommentsWithShowcase() => CommentsDataSource.load(
  tailBodies: ShowcaseBodies.all,
  tailMedia: DemoMediaMessages.all,
);

// The diagnostics journal, first, so every later step's events are in it:
// every chat package's events through `ChatDiagnostics.current`, the media
// side's through `MpxDiagnostics.current` as `JournalSource.media` records,
// and the bytes cache's bridged into the media side's (`CacheDiagnosticsBridge`,
// category `cache`). The journal lives as long as the process.
//
// A store that cannot open leaves the journal in memory for this run: the
// logs are a tool, and a full disk must not stop the app starting.
Future<DiagnosticsJournal> _openJournal() async {
  JournalStore store;
  try {
    store = await JournalStore.open(
      directory: await environment_specific.$appCacheDirectory(
        'diagnostics_journal',
      ),
      capBytes: DiagnosticsJournal.defaultCapBytes,
    );
  } on Object catch (error, stackTrace) {
    debugPrint('The diagnostics journal stays in memory: $error\n$stackTrace');
    store = MemoryJournalStore();
  }
  final journal = DiagnosticsJournal(store: store);
  ChatDiagnostics.current = journal.chatDiagnostics;
  MpxDiagnostics.current = journal.mediaDiagnostics;
  BytesDiagnostics.current = CacheDiagnosticsBridge.policy;
  // Restored behind the boot: what arrives meanwhile goes after it.
  unawaited(journal.restore());
  return journal;
}

// Backend, stores and the emoji catalogue before the first frame, so the
// panel's last page and the recents are there when it first paints. When one
// of the two fails the other, if it got as far as existing, is freed.
//
// On the web the page's loading widget shows the boot's last steps (the
// page loaded the code up to 90%); it goes with the first frame.
Future<AppServices> _createServices() async {
  environment_specific.$reportBootProgress(92, 'Preparing chats and emoji');
  final journal = await _openJournal();
  final glyphCache = createExampleEmojiGlyphCache();
  final services = AppServices.create(
    glyphCache: glyphCache.cache,
    glyphArtVersion: glyphCache.artVersion,
    // Giphy's stills and clips are in the bytes store's own folder; the
    // rendered Lottie frames in a folder beside it that counts against the
    // store's `lottie_frames` quota, so the store's one budget keeps both.
    bytesCacheDirectory: environment_specific.$appCacheDirectory('http_bytes'),
    lottieFramesDirectory: environment_specific
        .$appCacheDirectory('media')
        .then((root) => root == null ? null : '$root/lottie_frames'),
    journal: journal,
    // The transfer engine's journal: the outbox's sends survive a restart.
    transfersDirectory: environment_specific.$appCacheDirectory('transfers'),
  );
  // Its own failure is awaited below; until then it is not an unhandled one.
  services.ignore();
  try {
    environment_specific.$reportBootProgress(95, 'Connecting');
    await Supabase.initialize(
      url: DemoConfig.supabaseUrl,
      publishableKey: DemoConfig.supabasePublishableKey,
    );
  } on Object {
    unawaited(services.then((made) => made.dispose(), onError: (_) {}));
    rethrow;
  }
  final made = await services;
  environment_specific.$reportBootProgress(100, 'Opening');
  return made;
}

/// {@template chat_demo_app}
/// App hosting the chat viewport demo.
///
/// The app owns nothing: [services] are created by the caller (`main`, or a
/// test) and disposed by it.
/// {@endtemplate}
class ChatDemoApp extends StatefulWidget {
  /// {@macro chat_demo_app}
  const ChatDemoApp({
    required this.services,
    this.chatDataSourceLoader,
    this.softKeyboard = const PlatformSoftKeyboard(),
    this.presentationPolicy,
    this.start = DemoStart.chat,
    this.attachPicker,
    super.key,
  });

  /// Stands in for the attach sheet and box; see
  /// [WidgetChatScreen.attachPicker]. The app leaves this null.
  final AttachPicker? attachPicker;

  /// The page the app opens on.
  final DemoStart start;

  /// The long-lived services every screen draws on.
  final AppServices services;

  /// Replaces the bundled message source; see
  /// [WidgetChatScreen.dataSourceLoader]. The app leaves this null.
  final ChatDataSourceLoader? chatDataSourceLoader;

  /// The soft keyboard's readings and commands; a test passes a fake.
  final SoftKeyboardPort softKeyboard;

  /// Where the panel appears; null for the policy of the platform.
  final PanelPresentationPolicy? presentationPolicy;

  @override
  State<ChatDemoApp> createState() => _ChatDemoAppState();
}

class _ChatDemoAppState extends State<ChatDemoApp> {
  // Holds the animations still under every dialog, sheet and page opened over
  // the chat. One per app, so the navigator keeps the same observer across
  // rebuilds.
  late final PlaybackOverlayPauseObserver _overlays =
      PlaybackOverlayPauseObserver(
        widget.services.activity,
        // The chat list pushes the chat as a ChatPageRoute: that page is the
        // chat, not an overlay laid over it.
        isChat: (route) => route is ChatPageRoute<dynamic>,
      );

  // Closes the keyboard for every surface opened on the navigator; one per
  // app, as the playback observer.
  late final SurfaceKeyboardObserver _keyboard = AppSurfaceKeyboard.observer();

  @override
  void initState() {
    super.initState();
    // While the first page shows, not in the frame the first composer mounts
    // in: the query blocks the UI thread on Android.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ComposerView.prefetchTextActions(),
    );
  }

  @override
  void dispose() {
    _overlays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Chat Scroll View',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      ),
      extensions: const <ThemeExtension<dynamic>>[UnreadSeparatorColors.dark],
    ),
    // Above the navigator, as a product mounts them: every chat shares the
    // wallpaper's motion, rasters and last composite.
    builder: (context, child) {
      final app = GlyphWarmupLayer(
        // The chat's text, and the chat as the glass captures it.
        scales: const [1, GlassSource.captureScale],
        child: AppChrome(
          services: widget.services,
          child: DemoWallpaperScope(
            wallpaper: DemoWallpaper.configured,
            artwork: widget.services.wallpaperArtwork,
            child: DemoMarkdownTheme(child: DemoChatTheme(child: child!)),
          ),
        ),
      );
      // The window a content preview's menu blurs a still of: everything
      // but the lab's own overlay.
      // A viewer's backdrop scale, shared with the pages under it: the
      // chat and the attach sheet zoom as a viewer opens over them.
      final backed = ViewerBackdropScope(
        child: MouseBackButton(child: BackdropSnapshotSource(child: app)),
      );
      return DemoConfig.scrollLab ? ScrollLabOverlay(child: backed) : backed;
    },
    navigatorObservers: [_overlays, _keyboard],
    debugShowCheckedModeBanner: false,
    showPerformanceOverlay: false,
    // The first screen asks for the notification permission once it
    // shows, as the chat list does in a product.
    home: NotificationPromptGate(
      prompt: widget.services.notificationPrompt,
      child: switch (widget.start) {
        DemoStart.chat => _chat(context),
        DemoStart.chatList => ChatListScreen(
          journal: widget.services.journal,
          chat: (context, entry) => _chat(
            context,
            kind: entry.kind,
            title: entry.title,
            chatId: entry.id,
            rights: entry.rights,
          ),
        ),
      },
    ),
  );

  Widget _chat(
    BuildContext context, {
    ChatKind kind = ChatKind.standard,
    String title = 'Chat',
    String chatId = 'chat',
    DemoChatRights? rights,
  }) => ViewerBackdropZoom(
    child: WidgetChatScreen(
      services: widget.services,
      dataSourceLoader: widget.chatDataSourceLoader,
      softKeyboard: widget.softKeyboard,
      presentationPolicy: widget.presentationPolicy,
      kind: kind,
      title: title,
      chatId: chatId,
      rights: rights,
      attachPicker: widget.attachPicker,
    ),
  );
}

/// The page [ChatDemoApp] opens on.
enum DemoStart {
  /// The chat list; a row pushes the chat, as a product opens one.
  chatList,

  /// The chat itself, as the root page.
  chat,
}
