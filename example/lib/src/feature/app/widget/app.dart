import 'package:account_cache_drift/account_cache_drift.dart'
    show DriftSyncStore;
import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/router/app_surface_keyboard.dart';
import 'package:chat_scroll_view_example/src/common/theme/app_theme.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/chat_open_router.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/overlay_pause_observer.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/glyph_warmup.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/mouse_back_button.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_action_log.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_routes.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show AttachPicker;
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_prompt_gate.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/data/app_wallpaper.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:chat_ui/chat_ui.dart' show ChatIdentityScope, InAppNoticeHost;
import 'package:chrome_foundation/chrome_foundation.dart'
    show BackdropSnapshotSource, GlassSource, SurfaceKeyboardObserver;
import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mpx_ui/mpx_ui.dart'
    show ViewerBackdropScope, ViewerBackdropZoom;
import 'package:panel_presentation/panel_presentation.dart';

/// {@template chat_demo_app}
/// App hosting the chat viewport demo.
///
/// The app owns nothing: it reads the [Dependencies] above it, which the
/// initialization (or a test) made and frees.
/// {@endtemplate}
class App extends StatefulWidget {
  /// {@macro chat_demo_app}
  const App({
    this.chats,
    this.softKeyboard = const PlatformSoftKeyboard(),
    this.presentationPolicy,
    this.start = StartDestination.chat,
    this.attachPicker,
    super.key,
  });

  /// The app as [config] says: the page it starts on.
  factory App.configured(AppConfig config) => App(start: config.startAt);

  /// Stands in for the attach sheet and box; see
  /// [ChatScreen.attachPicker]. The app leaves this null.
  final AttachPicker? attachPicker;

  /// The page the app opens on.
  final StartDestination start;

  /// Opens the chats in place of the account's own, for a harness; see
  /// [ChatScreen.chats]. The app leaves this null.
  final ChatRepository? chats;

  /// The soft keyboard's readings and commands; a test passes a fake.
  final SoftKeyboardPort softKeyboard;

  /// Where the panel appears; null for the policy of the platform.
  final PanelPresentationPolicy? presentationPolicy;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  // The container is fixed for the process.
  late final Dependencies _dependencies = Dependencies.of(context);

  Account get _account => _dependencies.account;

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

  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();

  // The chat list's commands, and the unread mark a chat opened from a
  // notification takes off.
  late final ChatListActionLog _actionLog = ChatListActionLog(
    actions: _account.outbox.actions,
    addSettledListener: _account.outbox.addActionSettledListener,
    removeSettledListener: _account.outbox.removeActionSettledListener,
  );

  // A tapped notification or banner opens its chat as a row does.
  late final ChatOpenRouter _chatOpens = ChatOpenRouter(
    navigator: () => _navigator.currentState,
    entryOf: _entryOf,
    mayLeave: _dependencies.playback.mayLeave,
    onOpen: _onChatOpened,
    chat: _chatOf,
  );

  // What the chat list reads and writes; null without account sync.
  late final ChatListDependencies? _chatList = switch (_account) {
    Account$Synced(
      :final sync,
      :final presence,
      :final backend,
      :final outbox,
      :final connection,
      :final chatRights,
    ) =>
      ChatListDependencies(
        chatList: sync.chatList,
        localChanges: sync.localChanges,
        presence: presence?.chatList,
        capabilitiesOf: (entry) => chatRights
            .now(entry.id)
            .resolve(
              DateTime.now(),
              kind: entry.kind,
              messageLength: _dependencies.config.messageLengthMax,
            ),
        stores: _dependencies.chatListStores,
        unsent: ChatListUnsent(
          statusOf: outbox.unsent.statusOf,
          tops: () => outbox.unsent.tops,
          wasSent: outbox.unsent.lastWasSent,
          changes: outbox.unsent.changes,
        ),
        // The chat list's commands go through the outbox's action log to
        // the account's server; the filters and contacts go straight to
        // it.
        accountCommands: backend.commands,
        actionLog: _actionLog,
        // One peek at a time across the app, under its one blur setting:
        // the panel's content preview and the chat preview.
        peeks: _dependencies.panel.packs.previews,
        // The browser asks for its permission only from a click.
        notificationSuggestion: kIsWeb
            ? _dependencies.notifications.access
            : null,
        connection: connection.status,
        playback: _dependencies.playback,
      ),
    Account$Unsynced() => null,
  };

  @override
  void initState() {
    super.initState();
    // Over the chat list alone: a run that starts in one chat opens no
    // other. After the first frame, when the navigator is there to push on.
    if (widget.start == StartDestination.chatList) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _followOpens();
      });
    }
    // While the first page shows, not in the frame the first composer mounts
    // in: the query blocks the UI thread on Android.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ComposerView.prefetchTextActions(),
    );
  }

  // Follows the requests once the account's list has chats: one made at a
  // cold start, before the device's copy is read, waits for it.
  void _followOpens() {
    final account = _account;
    if (account is! Account$Synced) return;
    final chats = account.sync.chatList;
    chats.removeListener(_followOpens);
    if (chats.value.isEmpty) {
      chats.addListener(_followOpens);
    } else {
      _chatOpens.follow(_dependencies.notifications.opens);
    }
  }

  @override
  void dispose() {
    if (_account case Account$Synced(:final sync)) {
      sync.chatList.removeListener(_followOpens);
    }
    _chatOpens.dispose();
    _overlays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppLanguage>(
    valueListenable: _dependencies.language.value,
    builder: (context, language, _) => _app(context, language),
  );

  Widget _app(BuildContext context, AppLanguage language) => MaterialApp(
    onGenerateTitle: (context) => context.l10n.appTitle,
    // The device's language unless the user picked one.
    locale: language.locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppTheme.material(AppTheme.palette),
    // Above the navigator, as a product mounts them: every chat shares the
    // wallpaper's motion, rasters and last composite.
    builder: (context, child) {
      final app = GlyphWarmupLayer(
        // The chat's text, and the chat as the glass captures it.
        scales: const [1, GlassSource.captureScale],
        child: AppChrome(
          dependencies: _dependencies.chrome,
          child: _inAppNotices(
            ValueListenableBuilder(
              valueListenable: _dependencies.editor.kept,
              builder: (context, kept, child) => AppWallpaperScope(
                wallpaper: AppWallpaper.of(
                  _dependencies.config.wallpaper,
                  kept.wallpaper,
                ),
                artwork: _dependencies.wallpaperArtwork,
                pictures: {
                  if (kept.wallpaper case final picture?)
                    picture.file.name: _dependencies.pictures.imageOf(picture),
                },
                child: child!,
              ),
              // What plays floats over every page, in the app's chrome.
              child: SoundLayer(
                playback: _dependencies.playback,
                navigator: () => _navigator.currentState,
                openChat: _chatOpens.open,
                child: MessageMarkdownTheme(
                  child: ChatWidthTheme(child: child!),
                ),
              ),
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
        isSaved: (chat) => _summaryOf(chat)?.saved ?? false,
        child: backed,
      );
      return _dependencies.lab.overlay?.call(identified) ?? identified;
    },
    navigatorKey: _navigator,
    navigatorObservers: [_overlays, _keyboard],
    debugShowCheckedModeBanner: false,
    showPerformanceOverlay: false,
    // The first screen asks for the notification permission once it
    // shows, as the chat list does in a product (iOS and macOS once).
    home: NotificationPromptGate(
      prompt: _dependencies.notifications.prompt,
      child: switch ((widget.start, _chatList)) {
        // Without an account there is no list to start on.
        (StartDestination.chat, _) || (_, null) => _chat(context),
        (StartDestination.chatList, final chatList?) => ChatListScreen(
          dependencies: chatList,
          settings: (session) => SettingsPage.routeOf(_settings(session)),
          chat: _chatOf,
        ),
      },
    ),
  );

  // What the chat list's settings show, with the pages the list links to.
  SettingsGroups _settings(ChatListSession session) => SettingsGroups(
    messages: _dependencies.chatStores.messages,
    chatList: ChatListSettingsGroup(
      swipeAction: _dependencies.chatListStores.swipeAction,
      // The folders (the change folder swipe, the folders' page) and the
      // contacts, from the chat list.
      folders: session.hasFolders,
      foldersPage: () => ChatListRoutes.folders(session),
      contactsPage: () => ChatListRoutes.contacts(session),
    ),
    lastSeen: _account.lastSeen,
    notifications: switch (_dependencies.notifications) {
      NotificationsGroup$Synced(
        :final settings,
        :final access,
        :final soundPickers,
      ) =>
        NotificationSettingsGroup(
          store: settings,
          access: access,
          sounds: soundPickers,
        ),
      NotificationsGroup$Unsynced() => null,
    },
    audio: _dependencies.audio,
    once: _dependencies.playback.onceSettings,
    speech: _dependencies.speech,
    language: _dependencies.language,
    pictures: PicturesSettingsGroup(
      pictures: _dependencies.pictures,
      name: _account.backend.session.user?.name ?? '',
    ),
    data: DataSettingsGroup(
      journal: _dependencies.journal,
      // The whole account cache goes together: messages, chat list and sync
      // state.
      clearMessageCache: DriftSyncStore(_dependencies.database).reset,
    ),
    clipboard: _dependencies.clipboard,
  );

  // The in-app notice banner above the navigator: a window-level notice of
  // no route, inside the top inset, over every page.
  Widget _inAppNotices(Widget child) => switch (_dependencies.notifications) {
    NotificationsGroup$Synced(:final messages) => InAppNoticeHost(
      controller: messages.banner,
      form: messages.policy.titleForm,
      child: child,
    ),
    NotificationsGroup$Unsynced() => child,
  };

  ChatSummary? _summaryOf(CachedChatId chat) => switch (_account) {
    Account$Synced(:final sync) => sync.chatList.value.firstWhereOrNull(
      (summary) => summary.chat == chat,
    ),
    Account$Unsynced() => null,
  };

  // What opens [chat], as its row does.
  ChatListEntry? _entryOf(CachedChatId chat) => switch (_summaryOf(chat)) {
    final summary? => ChatListEntry.ofSummary(summary),
    null => null,
  };

  // Opened, a chat marked unread is not any more.
  void _onChatOpened(CachedChatId chat) {
    if ((_summaryOf(chat), _account) case (
      final summary?,
      Account$Synced(:final sync),
    )) {
      _actionLog.clearUnreadMark(summary, sync.localChanges);
    }
  }

  Widget _chatOf(BuildContext context, ChatListEntry entry) =>
      _chat(context, kind: entry.kind, title: entry.title, chatId: entry.id);

  Widget _chat(
    BuildContext context, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
    String? title,
    ChatId? chatId,
  }) => ViewerBackdropZoom(
    child: ChatScreen(
      dependencies: _dependencies.chat,
      chats: widget.chats ?? _account.chats,
      softKeyboard: widget.softKeyboard,
      presentationPolicy: widget.presentationPolicy,
      kind: kind,
      title: title,
      chatId: chatId ?? _dependencies.config.startChat,
      attachPicker: widget.attachPicker,
    ),
  );
}
