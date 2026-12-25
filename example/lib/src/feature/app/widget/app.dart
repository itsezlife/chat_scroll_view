import 'package:account_cache_drift/account_cache_drift.dart'
    show DriftSyncStore;
import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_backend_transport.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/router/app_surface_keyboard.dart';
import 'package:chat_scroll_view_example/src/common/theme/app_theme.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/overlay_pause_observer.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/demo_chat_theme.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/glyph_warmup.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/mouse_back_button.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_action_log.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show AttachPicker;
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/demo_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_prompt_gate.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/demo_wallpaper.dart';
import 'package:chat_ui/chat_ui.dart' show ChatIdentityScope, InAppNoticeHost;
import 'package:chrome_foundation/chrome_foundation.dart'
    show BackdropSnapshotSource, GlassSource, SurfaceKeyboardObserver;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mpx_ui/mpx_ui.dart'
    show ViewerBackdropScope, ViewerBackdropZoom;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

/// {@template chat_demo_app}
/// App hosting the chat viewport demo.
///
/// The app owns nothing: it reads the [Dependencies] above it, which the
/// initialization (or a test) made and frees.
/// {@endtemplate}
class ChatDemoApp extends StatefulWidget {
  /// {@macro chat_demo_app}
  const ChatDemoApp({
    this.chatDataSourceLoader,
    this.chatDataSourceFor,
    this.chatsOutliveLaunch = true,
    this.softKeyboard = const PlatformSoftKeyboard(),
    this.presentationPolicy,
    this.start = StartDestination.chat,
    this.attachPicker,
    super.key,
  });

  /// The app as [config] says: the page it starts on and the messages its
  /// chat opens.
  factory ChatDemoApp.configured(AppConfig config) => ChatDemoApp(
    start: config.startAt,
    chatDataSourceLoader: switch ((config.backend, config.bundledMessages)) {
      (AppBackend.fake, BundledMessages.sizes) => _loadSizeMix,
      _ => null,
    },
    chatDataSourceFor: switch ((config.backend, config.bundledMessages)) {
      (AppBackend.supabase, _) => _loadBackend,
      (_, BundledMessages.showcase) => _loadShowcase,
      (_, BundledMessages.commentsWithShowcase) => _loadCommentsWithShowcase,
      _ => null,
    },
    // Generated anew at each open.
    chatsOutliveLaunch: switch ((config.backend, config.bundledMessages)) {
      (AppBackend.fake, BundledMessages.showcase || BundledMessages.sizes) =>
        false,
      _ => true,
    },
  );

  /// Stands in for the attach sheet and box; see
  /// [WidgetChatScreen.attachPicker]. The app leaves this null.
  final AttachPicker? attachPicker;

  /// The page the app opens on.
  final StartDestination start;

  /// Replaces the bundled message source; see
  /// [WidgetChatScreen.dataSourceLoader]. The app leaves this null.
  final ChatDataSourceLoader? chatDataSourceLoader;

  /// Replaces the bundled message source with one made over the app's
  /// [Dependencies] for the chat a row opens (the backend's chat by its
  /// id, over the message cache), when [chatDataSourceLoader] is null.
  final ChatDataSourceLoader Function(Dependencies dependencies, String chatId)?
  chatDataSourceFor;

  /// Whether the chats of the replaced source are the same conversations at
  /// the next launch; see [WidgetChatScreen.outlivesLaunch].
  final bool chatsOutliveLaunch;

  /// The soft keyboard's readings and commands; a test passes a fake.
  final SoftKeyboardPort softKeyboard;

  /// Where the panel appears; null for the policy of the platform.
  final PanelPresentationPolicy? presentationPolicy;

  @override
  State<ChatDemoApp> createState() => _ChatDemoAppState();
}

class _ChatDemoAppState extends State<ChatDemoApp> {
  // The container is fixed for the process.
  late final Dependencies _dependencies = Dependencies.of(context);

  // Holds the animations still under every dialog, sheet and page opened over
  // the chat. One per app, so the navigator keeps the same observer across
  // rebuilds.
  late final PlaybackOverlayPauseObserver _overlays =
      PlaybackOverlayPauseObserver(
        _dependencies.activity,
        // The chat list pushes the chat as an AppPageRoute: that page is the
        // chat, not an overlay laid over it, unless it says it is one.
        isChat: (route) => route is AppPageRoute<dynamic> && !route.overChat,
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
    theme: AppTheme.material(AppTheme.palette),
    // Above the navigator, as a product mounts them: every chat shares the
    // wallpaper's motion, rasters and last composite.
    builder: (context, child) {
      final app = GlyphWarmupLayer(
        // The chat's text, and the chat as the glass captures it.
        scales: const [1, GlassSource.captureScale],
        child: AppChrome(
          dependencies: _dependencies,
          child: _inAppNotices(
            DemoWallpaperScope(
              wallpaper: DemoWallpaper.of(_dependencies.config.wallpaper),
              artwork: _dependencies.wallpaperArtwork,
              child: DemoMarkdownTheme(child: DemoChatTheme(child: child!)),
            ),
          ),
        ),
      );
      // The window a content preview's menu blurs a still of: everything
      // but the overlay over the whole app.
      // A viewer's backdrop scale, shared with the pages under it: the
      // chat and the attach sheet zoom as a viewer opens over them.
      final backed = ViewerBackdropScope(
        child: MouseBackButton(child: BackdropSnapshotSource(child: app)),
      );
      // Which chat is the user's saved one, told once above the navigator:
      // every chat's avatar (its row, its header, its preview, a question
      // about it) and the list's actions read it from here.
      final identified = ChatIdentityScope(
        isSaved: ChatListScreen.isSavedChat,
        child: backed,
      );
      return _dependencies.lab?.overlay?.call(identified) ?? identified;
    },
    navigatorObservers: [_overlays, _keyboard],
    debugShowCheckedModeBanner: false,
    showPerformanceOverlay: false,
    // The first screen asks for the notification permission once it
    // shows, as the chat list does in a product (iOS and macOS once).
    home: NotificationPromptGate(
      prompt: _dependencies.notificationPrompt,
      child: switch (widget.start) {
        StartDestination.chat => _chat(context),
        StartDestination.chatList => ChatListScreen(
          chatList: _dependencies.accountSync?.chatList,
          localChanges: _dependencies.accountSync?.localChanges,
          presence: _dependencies.presence?.chatList,
          archiveHidden: _dependencies.archiveHidden,
          archiveHintShown: _dependencies.archiveHintShown,
          archiveHelpShown: _dependencies.archiveHelpShown,
          swipeAction: _dependencies.swipeAction,
          unsentStatusOf: _dependencies.outbox.unsentStatusOf,
          unsentTops: () => _dependencies.outbox.unsentTops,
          unsentWasSent: _dependencies.outbox.lastUnsentWasSent,
          unsentChanges: _dependencies.outbox.unsentChanges,
          // The chat list's commands go through the outbox's action log
          // to the account's server (the demo log, or the backend's RPCs).
          // The user's chat filters go straight to the account's server.
          filterWriter: _dependencies.chatFilters,
          contacts: _dependencies.contacts,
          actionLog: ChatListActionLog(
            actions: _dependencies.outbox.actions,
            addSettledListener: _dependencies.outbox.addActionSettledListener,
            removeSettledListener:
                _dependencies.outbox.removeActionSettledListener,
          ),
          // One peek at a time across the app, under its one blur
          // setting: the panel's content preview and the chat preview.
          peeks: _dependencies.previews,
          // A tapped notification or banner opens its chat as a row does.
          opens: _dependencies.chatOpens,
          // The browser asks for its permission only from a click.
          notificationSuggestion: kIsWeb
              ? _dependencies.notificationAccess
              : null,
          connection: _dependencies.connection.status,
          settings: (links) => SettingsPage.route(
            lastSeen: _dependencies.lastSeen,
            largeEmoji: _dependencies.largeEmoji,
            largeEmojiDesktopLimit: _dependencies.largeEmojiDesktopLimit,
            messageCorners: _dependencies.messageCorners,
            swipeAction: _dependencies.swipeAction,
            clipboard: _dependencies.clipboard,
            journal: _dependencies.journal,
            // The whole account cache goes together: messages, chat list
            // and sync state.
            clearMessageCache: DriftSyncStore(_dependencies.database).reset,
            // The folders (the change folder swipe, the folders' page) and
            // the contacts, from the chat list.
            folders: links.folders,
            foldersPage: links.foldersPage,
            contactsPage: links.contactsPage,
            notificationSettings: _dependencies.notificationSettings,
            notificationAccess: _dependencies.notificationAccess,
          ),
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

  // The in-app notice banner above the navigator: a window-level notice of
  // no route, inside the top inset, over every page.
  Widget _inAppNotices(Widget child) => switch (_dependencies.notifications) {
    final notifications? => InAppNoticeHost(
      controller: notifications.banner,
      form: notifications.policy.titleForm,
      child: child,
    ),
    null => child,
  };

  // The chat opened straight away (StartDestination.chat): the backend's
  // configured chat under its account sync id, else the demo's own.
  String get _startChatId => switch (_dependencies.config) {
    AppConfig(backend: AppBackend.supabase, :final backendChatId) =>
      BackendChatDataSource.cacheIdOf(backendChatId).value,
    AppConfig(backend: AppBackend.fake) => 'chat',
  };

  Widget _chat(
    BuildContext context, {
    ChatKind kind = ChatKind.standard,
    String title = 'Chat',
    String? chatId,
    DemoChatRights? rights,
  }) => ViewerBackdropZoom(
    child: WidgetChatScreen(
      dependencies: _dependencies,
      dataSourceLoader:
          widget.chatDataSourceLoader ??
          widget.chatDataSourceFor?.call(
            _dependencies,
            chatId ?? _startChatId,
          ) ??
          _demoChatLoader(chatId),
      softKeyboard: widget.softKeyboard,
      presentationPolicy: widget.presentationPolicy,
      kind: kind,
      title: title,
      chatId: chatId ?? _startChatId,
      outlivesLaunch: widget.chatsOutliveLaunch,
      rights: rights,
      attachPicker: widget.attachPicker,
    ),
  );
}

// The history of a demo chat of the list ([DemoChatHistory]): its own
// closing messages after the shared comments and media, Saved Messages the
// user's own. Null for the demo's lone chat, which keeps the screen's own
// loader.
ChatDataSourceLoader? _demoChatLoader(String? chatId) {
  if (chatId == null || chatId == 'chat') return null;
  return () async => CommentsDataSource.demoChat(
    await CommentsDataSource.readManifest(),
    DemoChatHistory.of(chatId, user: DemoOutbox.defaultSender),
    tailMedia: DemoMediaMessages.all,
  );
}

// Four rounds of the showcase bodies: custom emoji in the text, spoilers,
// mentions and the emoji-only layouts.
ChatDataSourceLoader _loadShowcase(Dependencies dependencies, String _) =>
    () async {
      final bodies = _showcaseBodies(dependencies);
      return GeneratedChatDataSource(
        messageCount: bodies.length * 4,
        style: GeneratedMessageStyle.showcase,
        showcase: bodies,
      );
    };

List<String> _showcaseBodies(Dependencies dependencies) =>
    switch (dependencies.lab?.showcaseBodies) {
      final clips? => ShowcaseBodies.withClips(clips),
      null => ShowcaseBodies.all,
    };

// Runs of one-line, medium and long messages in every mix.
Future<ChatDataSource> _loadSizeMix() async => GeneratedChatDataSource(
  messageCount: sizeMixRun * 5 * 20,
  style: GeneratedMessageStyle.sizeMix,
);

// The bundled comments, then one round of the showcase bodies, then the media
// messages as the newest.
ChatDataSourceLoader _loadCommentsWithShowcase(
  Dependencies dependencies,
  String _,
) =>
    () => CommentsDataSource.load(
      tailBodies: _showcaseBodies(dependencies),
      tailMedia: DemoMediaMessages.all,
    );

// The backend's chat [chatId] (`backend.<id>`; the configured chat for any
// other), over the client its initialization step started (only over
// that backend), served from the message cache first and kept
// current by account sync. It sends and reads as the session's user, which
// it waits for (signed in and joined on the first launch).
ChatDataSourceLoader _loadBackend(Dependencies dependencies, String chatId) =>
    () async {
      final backend = dependencies.backendSync;
      final config = dependencies.config;
      final client = Supabase.instance.client;
      return BackendChatDataSource.connect(
        client: client,
        chatId:
            BackendChatDataSource.chatIdOfCache(CachedChatId(chatId)) ??
            config.backendChatId,
        userId: switch (backend) {
          final backend? => await backend.session.userId(),
          null => 1,
        },
        cache: dependencies.messageCache,
        sync: dependencies.accountSync?.engine,
        catchUp: dependencies.accountSync?.chatBoxes,
        transport:
            backend?.transport ??
            SupabaseBackendTransport.ofProject(
              client,
              url: config.supabaseUrl,
              publishableKey: config.supabasePublishableKey,
            ),
      );
    };
