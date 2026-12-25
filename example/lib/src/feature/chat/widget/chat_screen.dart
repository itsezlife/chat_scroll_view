import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart' show AttachItemId, PlannedSend;
import 'package:attach_sheet/attach_sheet.dart' show AttachDropOverlay;
import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_composer/chat_composer.dart' show ComposerBottomFade;
import 'package:chat_outbox/chat_outbox.dart' show ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/demo_reaction_peers.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_reaction_set.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_extent.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/widget/glass_header.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_file_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_presence_feed.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reading_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_texture_warmer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/emoji_interaction_batcher.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/unread_boundary_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/android_clipboard_toast.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_data_source_extension.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_back_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_copy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_messages_copy_format.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/unread_boundary_sender_run_layout.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_dialogs.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_presence_subtitle.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_selection_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_top_fade.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/date_separator.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/demo_backend_error.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/side_controls/chat_side_controls.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/unread_separator.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/address_link_preview_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/http_open_graph_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_bottom_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_draft_preview_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/diagnostics_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/capabilities_switcher.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/panel_trace.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/capabilities_switcher_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/demo_server_script_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/notifications_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/outbox_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/presence_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/reaction_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/save_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/widget/save_progress_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/media_viewer/data/chat_media_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_quick_reaction.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/demo_reactor_people.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/link_activation.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/body_prefill.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/row_entrance.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_picker.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_reactors.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_policy.dart'
    show MessageMenuContent, MessageMenuDelivery;
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_media.dart'
    show MessageMenuMediaRows;
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/chat_unread_reactions_host.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/widget/source_lost_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/chat_pack_targets.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_confirm_box.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_pack_sheets.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/demo_wallpaper.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    as model
    show ChatKind, RichText;
import 'package:content_model/content_model.dart'
    show
        AppliedEdit,
        CachedChatId,
        ChatCorrelation,
        ChatDiagnostics,
        ChatEventCategory,
        ChatEventLevel,
        ChatSummary,
        ContentDescriptor,
        ContentKey,
        LibraryPackEdit,
        LinkPreview,
        LinkPreviewResolver,
        LinkPreviewMediaSlot,
        LinkPreviewWire,
        MediaItem,
        MediaItemId,
        MediaItemKind,
        PackId,
        PackKind,
        PackInstallState,
        PackLookup$Found,
        PastedMedia,
        ReactionTrigger,
        SemanticKind;
import 'package:control/control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter_md/flutter_md.dart'
    show
        MarkdownPainterCache,
        MarkdownPainterCacheScope,
        MarkdownSpoilerController;
import 'package:http/http.dart' as http;
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaLoadingStyleScope, MediaStageStyle, PreparedMedia;
import 'package:mpx_library/mpx_library.dart' show PlatformIntake;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource, SourceBytes;
import 'package:mpx_ui/mpx_ui.dart'
    show
        ViewerBackdropLayer,
        ViewerBackdropZoom,
        ViewerFlightLayer,
        ViewerFlightLink;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:viewport_scroll/viewport_scroll.dart' show ViewportScrollRouter;

/// Supplies the message source of a [WidgetChatScreen].
typedef ChatDataSourceLoader = Future<ChatDataSource> Function();

/// Demo screen for the widget-based [ChatScrollView] — the chat viewport,
/// a bottom composer, the emoji panel and a contextual selection bar, wired
/// together.
///
/// The screen creates one [ChatInputSet] (composer, panel shell, presentation)
/// over the app's [Dependencies] and disposes it with itself.
class WidgetChatScreen extends StatefulWidget {
  /// Demo route wiring [ChatScrollView], composer, panel and selection chrome.
  const WidgetChatScreen({
    required this.dependencies,
    this.dataSourceLoader,
    this.softKeyboard = const PlatformSoftKeyboard(),
    this.presentationPolicy,
    this.kind = ChatKind.standard,
    this.title = 'Chat',
    this.chatId = 'chat',
    this.rights,
    this.attachPicker,
    super.key,
  });

  /// How long the chat prepares its messages before a spinner shows: a
  /// chat read from the device (the bundled history, the message cache)
  /// is ready well within it and opens with no spinner at all, its
  /// wallpaper alone until the rows land. Opened held from the chat list,
  /// it slides in only once it is ready (`HeldOpenScope.ready`) or the
  /// hold's timeout passes, so the wallpaper alone shows only past that.
  static const Duration spinnerGrace = Duration(milliseconds: 600);

  /// Picks what to send in place of the attach sheet and the confirm box
  /// ([ChatAttach.picker]), so a harness sends through the real attach flow
  /// without a device library's grid. The app leaves this null.
  final AttachPicker? attachPicker;

  /// The app's long-lived dependencies; the screen disposes none of them.
  final Dependencies dependencies;

  /// Supplies the message source instead of the bundled comments asset, so a
  /// harness can run the real screen on generated messages with no backend.
  ///
  /// The screen owns the returned source and disposes it. The app leaves this
  /// null.
  final ChatDataSourceLoader? dataSourceLoader;

  /// The soft keyboard's readings and commands.
  final SoftKeyboardPort softKeyboard;

  /// Where the panel appears, or null for the policy of the platform.
  final PanelPresentationPolicy? presentationPolicy;

  /// The class of the conversation: its media attach with its download
  /// context ([ChatKind.downloadContext]).
  final ChatKind kind;

  /// The chat's name: where attached media go (the picker viewer's title).
  final String title;

  /// The chat's id: every capabilities event of the chat carries it.
  final String chatId;

  /// What the user may do in the chat, resolved into its capabilities; null
  /// for the rights of its [kind] (`DemoChatRights.forKind`).
  final DemoChatRights? rights;

  /// The per-chat store key of the demo chat [chatId]: `comments` for the
  /// demo's lone chat (as before the list had chats of its own), else
  /// `comments.<chatId>`.
  static String demoChatKey(String chatId) =>
      chatId == 'chat' ? 'comments' : 'comments.$chatId';

  @override
  State<WidgetChatScreen> createState() => _WidgetChatScreenState();
}

class _WidgetChatScreenState extends State<WidgetChatScreen> {
  ChatDataSource? _dataSource;
  late final ChatScrollController _controller;

  /// Stops reporting [_controller]'s motion to the app's scrolling surfaces.
  late final VoidCallback _stopScrollReport;

  /// Laid-out message bodies that scrolled away, for when they scroll back: a
  /// little more than a screen of rows each way.
  final MarkdownPainterCache _bodyPainters = MarkdownPainterCache(capacity: 96);
  late final ChatSelectionController _selection;

  /// The actions on the selected messages, for the header.
  late final ChatSelectionActions _selectionActions;

  /// Whether the header's more-options menu is up.
  var _optionsMenuOpen = false;

  /// Which messages have their spoilers revealed. The screen owns it (the
  /// facade is only given it) to turn the dust's motion off with the
  /// chrome's motion speed.
  final MarkdownSpoilerController _spoilers = MarkdownSpoilerController();

  /// What the chat's media items remember while it is open (a revealed
  /// spoiler, where each item is on screen): one per chat, above the list,
  /// so leaving the chat and coming back hides the spoilers again.
  /// Its outgoing items fly in from the picker's thumbnails: each origin
  /// is the outbox's, taken once.
  late final MessageMediaState _mediaState = MessageMediaState(
    sendOrigin: widget.dependencies.outbox.outbox.takeSendOrigin,
  );

  /// The chat's outbox binding: its sends, the server's messages delivered
  /// into the chat, and the message source it keeps for the app's run.
  /// Null for a chat whose own backend sends.
  DemoOutboxChat? _outboxChat;

  /// The transport the link previews are fetched through; closed with the
  /// screen.
  final http.Client _http = http.Client();

  /// Looks up link previews, for the composer's strip and for a received
  /// message that came without a page: the page's Open Graph tags, fetched
  /// from here. A browser's page may not fetch another site's, so the web
  /// shows the address alone.
  late final LinkPreviewResolver _linkPreviews = kIsWeb
      ? const AddressLinkPreviewResolver()
      : HttpOpenGraphResolver(client: _http, chatId: widget.chatId);

  /// The chat's media seams: the platform's media policy, the link preview
  /// lookups, the viewer, the item menu and the card's taps.
  late final ChatMediaHost _media = ChatMediaHost(
    chatId: widget.chatId,
    resolver: _linkPreviews,
    downloadContext: widget.kind.downloadContext,
    onOpenViewer: _openMediaViewer,
    onItemMenu: _openItemMenu,
    onLinkPreview: _onLinkPreview,
  );

  /// What the message bodies take from this screen: the embeds over the
  /// app's asset cache, the sticker lookup and the stickers already played.
  late final ChatBodyHost _bodies;

  /// The double press on a message; null until the chat is open.
  MessageQuickReaction? _quickReaction;

  /// The quick reaction's control at a message under the pointer.
  late final QuickReactionController _quickReactionControl =
      QuickReactionController(
        onChosen: (message, reaction, picture) {
          if (message case final int id) {
            _quickReaction?.pressControl(id, reaction, picture);
          }
        },
      );

  bool _hasDoublePress(int id) => _quickReaction?.isPossibleAt(id) ?? false;

  void _onDoublePress(ChatMessageDoublePress press) =>
      _quickReaction?.pressTwice(press.messageId);

  /// Takes a chosen reaction to its chip, with a phone's tick as its effect
  /// starts.
  final ReactionFlight _reactionFlight = ReactionFlight(
    set: const DemoReactionSet(),
    onEffect: HapticFeedback.mediumImpact,
  );

  /// The chat's unread reactions: read as their messages come into view,
  /// counted by account sync; null for a chat not on it.
  UnreadReactionsController? _unreadReactions;
  MappedValueListenable<List<ChatSummary>, int?>? _serverUnreadReactions;

  /// The animation of the chat's page: what shows as it comes in is not
  /// seen yet.
  Animation<double>? _arrival;

  UnreadReactionsController? _unreadReactionsOf(AccountSync? sync) {
    if (sync == null) return null;
    return _unreadReactions = UnreadReactionsController(
      chat: CachedChatId(widget.chatId),
      kind: _modelKind,
      server: _serverUnreadReactions = sync.unreadReactionsOf(widget.chatId),
      reading: _readGate,
      source: widget.dependencies.outbox.unreadReactions,
      host: ChatUnreadReactionsHost(
        chatId: ChatId(widget.chatId),
        actions: () => widget.dependencies.outbox.actions,
        follow: (told) => sync.followReactionsOf(widget.chatId, told),
        clipOf: _visibleBand,
        moving: () =>
            _controller.isAnimating || !(_arrival?.isCompleted ?? true),
        scrollTo: _scrollToUnreadReaction,
        scrollBy: (by) async => _controller.animateBy(-by),
      ),
      flight: _reactionFlight,
    );
  }

  Future<void> _scrollToUnreadReaction(int serverId) async {
    final id = _outboxChat?.rowOf(serverId);
    if (id == null) return;
    await _controller.animateTo(id, highlight: false, alignment: 0.5);
  }

  /// Where a tap on an emoji sticker goes: the stand-in for the peer
  /// broadcast. It sends nothing; the screen shows what it would send.
  late final StickerInteractionStub _stickerInteractions;
  late final ValueNotifier<LargeEmojiPolicy> _emojiPolicy;

  /// How the chat's embeds draw an outline preview: the loading style the
  /// screen is under, fed again when it changes (the bodies paint on a
  /// canvas, with no context to resolve it from).
  ValueNotifier<MediaStageStyle>? _stages;

  /// How the chat's document rows are set: the reference's metrics over the
  /// chrome's text root, fed again when the root changes.
  ValueNotifier<DocumentRowStyle>? _documentStyle;

  /// The demo chat's other fact that gates the large emoji: the user is no
  /// admin of it (its stickers right is the capabilities').
  static const bool _isChatAdmin = false;
  static const int _demoEffectCount = 3;
  final GlobalKey _composerGlassKey = GlobalKey(debugLabel: 'ComposerGlass');
  final GlobalKey _presentationSpace = GlobalKey(debugLabel: 'PanelSpace');
  // The box the chat's list fills, under its header and composer.
  final GlobalKey _history = GlobalKey(debugLabel: 'History');
  // The media viewer's flight layer, over the list and under the bars.
  final ViewerFlightLink _flightLink = ViewerFlightLink();

  /// The per-chat input set; created with the first dependencies (it needs
  /// the view) and disposed with the screen.
  ChatInputSet? _inputSet;

  /// The user's send actions here (typing, a sticker choice), told to the
  /// account's presence; null without one.
  ChatPresenceFeed? _presenceFeed;

  /// Logs the panel's signals when `PANEL_TRACE` is defined.
  PanelTrace? _trace;

  bool _loading = true;

  /// Whether the open has outlasted [WidgetChatScreen.spinnerGrace]: only
  /// then does the loading page show a spinner.
  bool _loadingLong = false;
  Timer? _$spinnerGrace;
  String? _errorMessage;
  MessageMenu? _messageMenu;

  // What the reaction picker stands on.
  double _safeBottom = 0;
  late final SoftKeyboardExtent _keyboardExtent = SoftKeyboardExtent(
    widget.softKeyboard,
    safeBottom: () => _safeBottom,
  );

  /// Highest message id counted as read for [ChatScrollToBottomButton]. Seeded
  /// to stored last-read on off-tail open; advanced by the FAB while scrolling.
  final ValueNotifier<int?> _pillLastSeenBaseline = ValueNotifier<int?>(null);

  /// Unread boundary of the current open; `null` until the open resolves.
  /// Independent of [_pillLastSeenBaseline] — reading advances the baseline,
  /// never the boundary.
  UnreadBoundaryController? _unreadBoundary;

  /// Keeps this chat's reading position from the open on; `null` before
  /// the open resolves and for a chat whose history does not outlive a
  /// relaunch.
  ChatReadingPositionKeeper? _readingPosition;

  /// Writes this chat's reading position and draft when the app hides.
  late final AppLifecycleListener _lifecycle;

  /// Whether the reader sees the chat ([ChatReadGate]): the app shown, the
  /// chat's route current and the chat not in a preview. Read marks move,
  /// and what scrolls by counts as seen, only while it is true: a message
  /// that arrived at the tail while the app was hidden, or while the chat
  /// was a preview over the chat list, is not read until the reader sees
  /// it. The route alone said yes in a preview (the list's route is
  /// current), so a chat built in a card would have marked itself read.
  final ChatReadGate _readGate = ChatReadGate();

  /// Whether the chat is shown as a preview ([ChatPreviewScope]); a stable
  /// listenable the message rows follow, so they take no gesture until the
  /// preview expands.
  final ValueNotifier<bool> _previewing = ValueNotifier<bool>(false);

  /// The preview above the chat, heard directly: it ends as its card's
  /// expand starts, outside a build, so the rows are held in the frame the
  /// card snaps to the window.
  ChatPreviewController? _preview;

  /// The server's unread count of this chat, for the page-down counter
  /// (account sync's; null for a chat not on it).
  MappedValueListenable<List<ChatSummary>, int?>? _serverUnread;

  /// Whether this chat follows account sync: every chat while the app runs
  /// it (the demo chats over the demo server's log, the backend's chat
  /// over the backend's).
  bool get _onAccountSync => widget.dependencies.accountSync != null;

  /// Notifies when account sync could not list what changed in the chat;
  /// null for a chat not on it.
  Listenable? get _historyStale => switch ((_dataSource, _outboxChat)) {
    (final BackendChatDataSource source, _) => source.historyStale,
    (_, final chat?) when _onAccountSync => chat.historyStale,
    _ => null,
  };

  /// Page-down chrome show-intent — drives [ChatSideControlsBar] stack slot.
  ///
  /// A notifier, not screen state: it flips whenever the viewport leaves or
  /// reaches the tail, and a `setState` there rebuilt the whole screen (every
  /// mounted row with it) in the frame of that scroll.
  final _pageDownChromeVisible = ValueNotifier<bool>(false);

  /// The chat's capabilities, resolved from its rights: the one signal the
  /// composer, the picker, the large-emoji gate and the Logs screen read,
  /// with the denial feedback that shows an attempt as a bulletin.
  late final ChatCapabilitiesHost _rights = ChatCapabilitiesHost.forRights(
    widget.rights ?? DemoChatRights.forKind(widget.kind),
    chatId: widget.chatId,
    bulletins: _surfaces,
  );

  /// The chat's protection over [_selection]: the copy hook, the rows it
  /// takes from the menus and the bar, the desktop selection cleared on a
  /// live change, the capture block.
  late final ChatProtectionHost _protection;

  /// The chat's save entries and saves, through the app's one saver.
  late final ChatMediaSaves _saves = ChatMediaSaves(
    saver: widget.dependencies.saver,
    chatId: widget.chatId,
    entries: ChatSaveEntries.current(),
    mediaOf: (id) => _dataSource?.getMessage(id)?.media ?? const [],
    allowedOf: _itemActionsOf,
    reportDenied: (id) => _protection.reportDenied(CapabilityAction.save, id),
    onStarted: (job, items, entry) {
      _saveFeedback.follow(
        job,
        kinds: items.map((item) => item.kind),
        destination: entry.destination,
      );
      _files.follow(job, items, entry.destination);
    },
  );

  /// The chat's file actions: a tap on a file row opens it with the system,
  /// the menu's Share and Show in Folder; read from where the device holds
  /// each file.
  late final ChatFileActions _files = ChatFileActions(
    chatId: widget.chatId,
    opener: widget.dependencies.fileOpener,
    lease: (key) async =>
        await widget.dependencies.localContent?.leaseFile(key),
    download: widget.dependencies.localContent?.download,
    bulletins: _surfaces,
    share: ChatFileShares.shareSheet,
    closeKeyboard: () => FocusManager.instance.primaryFocus?.unfocus(),
  );

  /// The feedback of [_saves]' jobs: the progress dialog of a long one, and
  /// the bulletin each earns. Opening the Downloads is a stub.
  late final ChatSaveFeedback _saveFeedback = ChatSaveFeedback(
    chatId: widget.chatId,
    bulletins: _surfaces,
    present: (progress) =>
        mounted ? SaveProgressDialog.show(context, progress) : () {},
    openDownloads: () => _showNotice('Would open Downloads'),
  );

  /// The debug switcher's rows over [_rights].
  late final CapabilitiesSwitcher _switcher = CapabilitiesSwitcher(_rights);

  /// The stickers right, which the large-emoji gate follows.
  late final listen.ValueListenable<Capability> _stickersRight = _rights
      .capabilities
      .select((c) => c.sending.stickers);

  ChatSearchController? _search;

  ChatInputSet get _input => _inputSet!;

  /// The attach host: the sheet, the confirm box and the drop zones.
  late final ChatAttach _attach = ChatAttach(
    dependencies: widget.dependencies,
    composer: _input.composer,
    bulletins: _surfaces,
    send: _sendInChat,
    sendPlanned: _sendPlanned,
    chatTitle: widget.title,
    capabilities: _rights.attach,
    yieldKeyboard: _input.yieldKeyboardToPanel,
    returnKeyboard: _input.handOffToKeyboard,
    holdChatPlayback: () => _input.holdChatPlayback().release,
    keyboardUp: () => _input.keyboardUp,
    ownKeyboard: (owned) => _input.surfaceOwnsKeyboard = owned,
    picker: widget.attachPicker,
  );

  /// The app's live surfaces (`AppChrome`'s), or the screen's own where it
  /// is mounted without the app's chrome: feedback raised without a context
  /// (a denial, a save's outcome, a notice from a callback) shows on the
  /// topmost, which is the chat's host while nothing is over the chat, and
  /// a sheet, a viewer or a box while one is up. Read once: the stack lives
  /// as long as the app.
  late final BulletinSurfaces _surfaces =
      BulletinSurfaces.maybeOf(context) ?? BulletinSurfaces();

  /// The chat's bulletins: one slot for the screen, on the policy of the
  /// platform. Feedback the chat's own UI raises shows here directly. A pack sheet over it shows its own while it is up
  /// (`ChatSheetBulletins`). Mounted over the chat region; disposed with the
  /// screen, which commits an Undo still showing.
  final BulletinController _bulletins = BulletinController();

  /// What covers the chat's bottom for a bulletin: the composer, its safe
  /// inset and the keyboard or panel. Made with the input set.
  MappedValueListenable<double, EdgeInsets>? _bulletinObstruction;

  late final BulletinBuilders _bulletinBuilders = ChatBulletins.buildersFor(
    _bulletins.policy,
  );

  @override
  void initState() {
    super.initState();
    unawaited(
      systemConfirmsCopy().then((confirms) => _systemConfirmsCopy = confirms),
    );
    _controller = ChatScrollController();
    // The texture pool creates nothing while the list moves.
    _stopScrollReport = widget.dependencies.scrolling.followChat(_controller);
    if (DemoConfig.scrollLab) ScrollLab.watch(_controller);
    _selection = ChatSelectionController(
      onInteraction: _onSelectionInteraction,
      chatId: widget.chatId,
      // Selections and code taps keep their formatting on the clipboard.
      copyWriter: (copy) =>
          widget.dependencies.clipboard.write(ChatCopy.of(copy)),
      // A tap on an embed means something here (a pack stub).
      handlesEmbedHits: true,
      spoilers: _spoilers,
      // The dust moves on the asset cache's frames and pause layers.
      spoilerClock: widget.dependencies.assets.clock,
    )..selectionCap = 100;
    _protection = ChatProtectionHost(
      chatId: widget.chatId,
      capabilities: _rights.capabilities,
      feedback: _rights.feedback,
      selection: _selection,
      messageProtected: (id) =>
          _dataSource?.getMessage(id)?.isProtected ?? false,
    );
    _selectionActions = ChatSelectionActions(
      selection: _selection,
      onSelectText: _selectTextFromBar,
      onCopy: _copySelected,
      canCopy: (id) => _protection.canCopy(id),
      onEdit: _editSelectedFromBar,
      canEdit: _canEdit,
      onDelete: () => _handleDeleteSelected(_selection.selectedIds),
      saveEntryOf: (ids) => _saves.selectionEntryOf(ids),
      // A started save ends the selection, as a delete does.
      onSave: (entry) {
        if (_saves.saveSelection(_selection.selectedIds, entry) != null) {
          _selection.clear();
        }
      },
    );
    _emojiPolicy = ValueNotifier(_currentEmojiPolicy());
    _stickersRight.addListener(_refreshEmojiPolicy);
    widget.dependencies.largeEmoji.enabled.addListener(_refreshEmojiPolicy);
    widget.dependencies.largeEmoji.desktopLimit.addListener(
      _refreshEmojiPolicy,
    );
    _stickerInteractions = StickerInteractionStub(
      onBroadcast: (broadcast) => _showNotice('Would broadcast $broadcast'),
      // A real host counts the effects the animated-emoji set holds for the
      // emoji; the demo gives every emoji of the pack the same number.
      animationCount: (emoji) =>
          AnimatedEmojiPack.stickerFor(emoji) == null ? 0 : _demoEffectCount,
      // The demo chat stands for a private chat with another user.
      canInteract: () => true,
    );
    _pillLastSeenBaseline.addListener(_onPillBaselineChanged);
    _readGate.addListener(_onReadGateChanged);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _readGate.appShown = false;
        _readingPosition?.flush();
        _inputSet?.flushDraft();
        // A read mark still held in the action log's delay goes now, as
        // the app may not come back.
        if (_dataSource is BackendChatDataSource || _onAccountSync) {
          _outboxChat?.flushActions();
        }
      },
      // What shows now is seen: the gate opens and the read mark catches
      // up with it.
      onShow: () => _readGate.appShown = true,
    );
    _init();
  }

  /// The chat's emoji decision now: the setting's two choices and the chat's
  /// own facts.
  LargeEmojiPolicy _currentEmojiPolicy() => LargeEmojiPolicy(
    enabled: widget.dependencies.largeEmoji.enabled.value,
    stickers: _stickersRight.value,
    isAdmin: _isChatAdmin,
    desktopRegularLimit: widget.dependencies.largeEmoji.desktopLimit.value,
  );

  // A `ValueNotifier` tells only when the policy (a value) really changed.
  void _refreshEmojiPolicy() => _emojiPolicy.value = _currentEmojiPolicy();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final fresh = _inputSet == null;
    final input = _inputSet ??= ChatInputSet(
      dependencies: widget.dependencies,
      view: View.of(context),
      send: _sendComposed,
      edit: _handleEditSelected,
      confirmClearRecents: _confirmClearRecents,
      keyboard: widget.softKeyboard,
      policy: widget.presentationPolicy,
      selection: _selection,
      onPastedMedia: _onPastedMedia,
      onPackRequested: _openPack,
      onPackEditRequested: _editPack,
      onLibraryEdited: _onLibraryEdited,
      // The composer's length follows the chat's limits.
      messageLengthLimit: null,
      capabilities: _rights.capabilities,
      capabilityFeedback: _rights.feedback,
      panelFeedback: _rights.panelFeedback,
      chatId: _rights.chatId,
      accessAction: _rights.accessAction,
      linkPreviewResolver: _linkPreviews,
      // The strip's draft options preview the draft as this chat draws a
      // message it sent, by its media policy.
      mediaPolicy: _media.policy,
      draftBubble: (context, preview) => ChatDraftPreviewBubble(
        preview: preview,
        bodies: _bodies,
        sender: _demoSender,
        chatId: _rights.chatId,
      ),
    );
    if (fresh && kPanelTrace) _trace = PanelTrace(input);
    if (fresh) {
      _bulletinObstruction = input.insets.bottomPadding.map(
        (bottom) => EdgeInsets.only(bottom: bottom),
      );
    }
    // The document rows set their text over the chrome's text root, and
    // a new root reaches the rows already in the chat.
    final documentStyle = const DocumentRowStyle().withText(
      DefaultTextStyle.of(context).style,
    );
    if (_documentStyle case final notifier?) {
      notifier.value = documentStyle;
    } else {
      _documentStyle = ValueNotifier(documentStyle);
    }
    // A new loading style reaches the embeds already in the chat.
    final stages = MediaLoadingStyleScope.resolve(context).stages;
    if (_stages case final notifier?) {
      notifier.value = stages;
    } else {
      _stages = ValueNotifier(stages);
    }
    // Made with the input set: the composer's text and the sticker page
    // are the user's send actions here.
    if (fresh) {
      if (widget.dependencies.presence case final presence?) {
        bool stickersShown() =>
            input.presentation.state.value.isVisible &&
            input.shell.selectedPageId.value == MediaPanelPages.stickersId;
        _presenceFeed = ChatPresenceFeed(
          presence: presence,
          chat: CachedChatId(widget.chatId),
          text: input.composer.text,
          hasText: () => !input.composer.richText.isEmpty,
          editing: input.editing,
          panel: Listenable.merge([
            input.presentation.state,
            input.shell.selectedPageId,
          ]),
          stickersShown: stickersShown,
        );
      }
    }
    // Made with the input set: the chat's embeds hold while its popup panel
    // is over the chat.
    if (fresh) {
      _bodies = ChatBodyHost(
        assets: widget.dependencies.assets,
        policy: _emojiPolicy,
        describe: widget.dependencies.describe,
        held: input.chatPlaybackHeld,
        downloadContext: widget.kind.downloadContext,
        stages: _stages,
        documents: (id) =>
            DemoDocuments.document(id) ??
            widget.dependencies.sentDocuments.document(id),
        documentStyle: _documentStyle,
        media: _media,
        kind: _modelKind,
        peerName: widget.title,
        reactionFlight: _reactionFlight,
        unreadReactions: _unreadReactionsOf(widget.dependencies.accountSync),
        quickReactionsOf: (id) => switch (_quickReaction) {
          final quick? when !_selection.isSelectionMode => quick.offeredAt(id),
          _ => const [],
        },
        onOpenUser: (person) => _showNotice(
          'Профиль: ${DemoReactorPeople(_bodies).nameOf(person)}',
        ),
      );
    }
    // The chat's stickers and GIFs composite as texture layers: the pool is
    // warmed for them once, as the screen opens (ADR 043, "Pool"), in the
    // class of a sticker as the media size policy draws one.
    if (fresh) {
      if (widget.dependencies.assets.textures case final pool?) {
        final viewport = MediaQuery.sizeOf(context);
        final sizes = _bodies.mediaSizes;
        ChatTextureWarmer.warm(
          pool,
          stickerExtent: sizes
              .sizeFor(
                const ChatMediaItem(kind: ChatMediaKind.sticker),
                viewport: viewport,
                parentWidth: viewport.width,
              )
              .longestSide,
          devicePixelRatio: View.of(context).devicePixelRatio,
          maxPixelExtent: sizes.maxDecodeExtent,
        );
      }
    }
    // The spoiler token's particles: no tick (reduce motion, lite mode) leaves
    // the dust still. The particle colour follows the hidden text; the
    // engine takes no other.
    _spoilers.animate =
        ChromeThemeScope.spoilerOf(
          context,
        ).particles.tickAt(ChromeMotionScope.of(context).speed) !=
        null;
    // A preview is a card below the status bar with nothing to type into:
    // its header is not under the status bar and the viewport keeps no
    // room for a composer.
    final preview = ChatPreviewScope.maybeOf(context);
    if (!identical(preview, _preview)) {
      _preview?.removeListener(_onPreviewChanged);
      _preview = preview?..addListener(_onPreviewChanged);
    }
    final previewing = preview?.value ?? false;
    final safe = MediaQuery.viewPaddingOf(context);
    _safeBottom = safe.bottom;
    input
      ..updateEnvironment(
        size: MediaQuery.sizeOf(context),
        safeTop: previewing ? 0 : safe.top,
        safeBottom: safe.bottom,
      )
      ..applyTheme(ChromeThemeScope.composerOf(context));
    input.insets
      ..setHeaderBar(GlassHeaderMetrics.barHeight)
      ..setComposerShown(shown: !previewing);
    _arrival = ModalRoute.of(context)?.animation;
    _readGate
      ..previewing = preview
      ..routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _reportVisible();
    if (_previewing.value != previewing) {
      _previewing.value = previewing;
      // No message selection in a preview: the span gesture finds no row.
      _selection.selectionAllowed = previewing ? _noSelection : null;
      if (previewing) _selection.clear();
    }
  }

  // The preview ended: the expand starts. The card snaps to the window in
  // the next frame, and the composer (laid out offstage until now, so its
  // extent is known) and the back come in with it, in the same frame, under
  // the card's bounce: the composer's room is reserved in that frame and
  // the chat relayouts as the full chat at once; nothing settles after.
  // Its rows keep their distance to the band's bottom edge, which moves up
  // from the preview's gap over the card's edge to the composer's top
  // (`ChatViewportInsets.previewGap`), as a list laid out from its
  // bottom does when its box grows and its bottom padding with it: at the
  // tail the viewport keeps them there itself; off it, the box's growth is
  // scrolled back ([PreviewExpandShift]).
  void _onPreviewChanged() {
    final preview = _preview;
    if (!mounted || preview == null || preview.value) return;
    if (!_previewing.value) return;
    if (_controller.isAtTail.value) return;
    final object = _history.currentContext?.findRenderObject();
    if (object case final RenderBox box when box.attached && box.hasSize) {
      final shift = PreviewExpandShift.of(
        card: MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
        window: MediaQuery.sizeOf(context),
      );
      if (shift != 0) _controller.scrollBy(shift);
    }
  }

  static ChatSelectionAllowed _noSelection(int messageId) =>
      ChatSelectionAllowed.none;

  // The gate opened (the app shown again, the route back on top, the
  // preview expanded): what shows now is seen.
  void _onReadGateChanged() {
    if (_readGate.value) _onPillBaselineChanged();
    _reportVisible();
  }

  // The chat being read is the one no notice shows for: told to the
  // account's notifications as the gate opens and closes.
  void _reportVisible() {
    final visible = widget.dependencies.notifications?.visibleChat;
    if (visible == null) return;
    final chat = CachedChatId(widget.chatId);
    if (_readGate.value) {
      visible.shown(chat);
    } else {
      visible.hidden(chat);
    }
  }

  void _onSelectionInteraction(ChatSelectionInteraction interaction) {
    switch (interaction) {
      case ChatCopyRefused():
        _protection.reportRefused(interaction);
      case ChatCopied(:final text, :final origin, :final gesture):
        if (gesture == ChatInlineGesture.longPress) {
          HapticFeedback.lightImpact();
        }
        _showCopied(switch (origin) {
          ChatCopyOrigin.textSelection => ChatCopyKind.textSelection,
          ChatCopyOrigin.messageSelection => ChatCopyKind.messages,
          ChatCopyOrigin.codeTap => ChatCopyKind.code,
        }, text);
      case ChatLinkActivated(
        :final messageId,
        :final title,
        :final url,
        :final gesture,
      ):
        switch (gesture) {
          case ChatInlineGesture.tap:
            _onLinkTap(messageId, title, url);
          case ChatInlineGesture.longPress:
            _onLinkLongPress(messageId, title, url);
        }
      // The host decides what a mention means: a resolved one opens the user it
      // names; a username was only typed, so it is looked up by name first.
      case ChatResolvedMentionActivated(:final id, :final name):
        _showNotice('User Profile: $name (id $id)');
      case ChatUsernameMentionActivated(:final name):
        _showNotice('Resolving username: $name');
      case ChatHashtagActivated(:final tag):
        _showNotice('Search: #$tag');
      // A custom emoji in the text opens its pack's emoji sheet. A long press
      // is the message's.
      // The tapped emoji shows above the sheet.
      case ChatEmbedActivated(:final target, gesture: ChatInlineGesture.tap):
        _openPackOf(
          ChatPackTargets.ofEmbed(target, widget.dependencies.describe),
          previewEmoji: ContentKey.tryParse(target),
        );
      case ChatEmbedActivated(gesture: ChatInlineGesture.longPress):
        break;
      case ChatStickerActivated(:final content, :final gesture):
        // A tap on an emoji with an effect is a direct interaction, and the
        // body replays it. Otherwise a tap on a sticker or a custom emoji
        // opens its pack; a GIF or a sticker without a pack
        // opens nothing. A long press is message selection and the body's
        // own.
        if (!_stickerInteractions.onActivated(interaction) &&
            gesture == ChatInlineGesture.tap) {
          _openPackOf(
            ChatPackTargets.ofContent(content, widget.dependencies.describe),
          );
        }
      // A body part's activation is its body's own (the media cell); the demo
      // adds nothing on top.
      case ChatBodyPartActivated():
        break;
      case ChatCodeActivated(:final gesture):
        // Host-owned copy path only when [copyCodeOnClick] is false.
        if (gesture == ChatInlineGesture.longPress) {
          HapticFeedback.lightImpact();
        }
    }
  }

  // Whether a copy is confirmed is the platform family's (the selection
  // policy's), not the trigger's: see [ChatCopyFeedback].
  // Whether the system shows its own clipboard toast; read once at start.
  bool _systemConfirmsCopy = false;

  void _showCopied(ChatCopyKind kind, String text) {
    if (!mounted || text.isEmpty) return;
    final feedback = ChatCopyFeedback.forPolicy(
      _selection.selectionPolicy,
      systemConfirms: _systemConfirmsCopy,
    );
    if (!feedback.showsToast(kind)) return;
    _bulletins.show(ChatBulletins.copied(kind, ChatBulletinStrings.demo));
  }

  // An edit of the user's lists asked from the panel: its bulletin, if one
  // is shown.
  // The sticker or GIF a message body is, for the message menu's rows.
  MessageMenuContent? _menuContentOf(String body) {
    final key = StickerMessageBody.keyOf(body);
    if (key == null) return null;
    final library = widget.dependencies.library;
    return switch (widget.dependencies.describe(key)) {
      ContentDescriptor(semanticKind: SemanticKind.sticker, :final pack) =>
        MessageMenuContent.sticker(
          key: key,
          pack: pack,
          packInstalled:
              pack != null &&
              library.installStateOf(pack) == PackInstallState.installed,
          favourite: library.favouriteStickers.value.contains(key),
        ),
      ContentDescriptor(semanticKind: SemanticKind.gif) =>
        MessageMenuContent.gif(key: key),
      _ => null,
    };
  }

  void _onLibraryEdited(AppliedEdit applied) {
    if (!mounted) return;
    if (ChatPackSheets.libraryEditBulletin(
          applied,
          limits: widget.dependencies.library.limits,
          bulletins: _bulletins,
        )
        case final bulletin?) {
      _bulletins.show(bulletin);
    }
  }

  void _onLinkTap(int messageId, String title, String url) {
    if (!mounted) return;
    final label = switch (LinkActivation.fromUrl(url)) {
      WebLinkActivation(:final uri) => 'Opening: $uri',
      MentionLinkActivation(:final id) => 'Mention: $id',
      UsernameLinkActivation(:final name) => 'Username: $name',
      HashtagLinkActivation(:final tag) => 'Hashtag: $tag',
      OtherLinkActivation(:final url) => 'Link: $url',
    };
    _showNotice(label);
  }

  void _onLinkLongPress(int messageId, String title, String url) {
    if (!mounted) return;
    HapticFeedback.lightImpact();
    unawaited(
      showLinkActionsSheet(
        context,
        title: title,
        url: url,
        onOpen: () => _onLinkTap(messageId, title, url),
        onCopied: (text) => _showCopied(ChatCopyKind.link, text),
      ),
    );
  }

  /// The per-item actions protection allows on [item] of the message
  /// [messageId].
  Set<MediaItemAction> _itemActionsOf(int messageId, MediaItem item) =>
      MediaItemAction.allowedItemActions(
        item,
        protection: _rights.capabilities.value.protection,
        messageProtected:
            _dataSource?.getMessage(messageId)?.isProtected ?? false,
      );

  /// The per-item rows the message menu offers on [item]: what protection
  /// allows ([_itemActionsOf]), and on a file only the rows of the
  /// platform's table (`AppPlatformPolicy.fileRowActions`) that have a file
  /// to act on.
  Set<MediaItemAction> _menuItemActionsOf(int messageId, MediaItem item) =>
      MessageMenuMediaRows.offeredOf(
        item,
        _itemActionsOf(messageId, item),
        fileRows: AppPlatformPolicy.current().fileRowActions,
        canShare: _files.canShare,
        canReveal: _files.canReveal(item),
      );

  /// The address of [message]'s link preview card: the page's, else the
  /// sender's options'.
  static Uri? _linkPreviewUrlOf(IChatMessage? message) => switch (message) {
    UserChatMessage(:final payload) => switch (LinkPreviewWire.readLinkPreview(
      payload,
    )) {
      final preview? => preview.page?.url ?? preview.options.url,
      null => null,
    },
    _ => null,
  };

  /// The media item of [message]'s link preview card, as the card's layout
  /// names it, or null when the card shows none (or the message carries no
  /// page: a page the receiver looked up is not here).
  static MediaItem? _cardMediaOf(IChatMessage? message) => switch (message) {
    UserChatMessage(:final id, :final payload) =>
      switch (LinkPreviewWire.readLinkPreview(payload)?.page) {
        final page? => switch (LinkPreviewMediaSizeRule.mediaOf(page)) {
          (:final descriptor, :final slot) => MediaItem(
            id: MediaItemId.linkPreviewOf('$id', slot: slot),
            descriptor: descriptor,
            kind: slot == LinkPreviewMediaSlot.photo
                ? MediaItemKind.photo
                : null,
          ),
          null => null,
        },
        null => null,
      },
    _ => null,
  };

  /// The chat's media lists the viewer pages through, over the data source
  /// it was made for: made on the first open, again when the screen holds
  /// another source, disposed with the screen.
  ScanningChatMediaHistory? _mediaHistory;

  ScanningChatMediaHistory _mediaHistoryOf(ChatDataSource source) {
    if (_mediaHistory case final history? when history.source == source) {
      return history;
    }
    _mediaHistory?.dispose();
    return _mediaHistory = ScanningChatMediaHistory(
      source: source,
      entriesOf: ChatMediaEntries.of,
    );
  }

  /// Opens the viewer on a tapped picture, over the chat's whole list of
  /// its kind; a file alone has no page in it and opens with the system
  /// ([ChatFileActions.open]; on the web a tap downloads it).
  void _openMediaViewer(
    BuildContext context,
    MediaViewerRequest request,
    List<MediaItem> items,
  ) {
    final source = _dataSource;
    if (!mounted || source == null) return;
    if (!ChatMediaViewer.shows(request, items)) {
      // A file the viewer does not page through opens with the system; a
      // browser opens no local file, so there a tap downloads it.
      if (items.where((item) => item.id == request.item).firstOrNull
          case final item?) {
        if (kIsWeb) {
          _saves.save(
            request.messageId,
            [item],
            _saves.entries.entryOf(item.kind),
            source: ChatSaveSource.tap,
          );
        } else {
          unawaited(_files.open(request.messageId, item));
        }
      }
      return;
    }
    // One set of viewer saves per message for the whole open, so the save
    // entry each reports changes only when it changes.
    final saves = <int, ChatViewerSaves>{};
    unawaited(
      ChatMediaViewer.open(
        context,
        request,
        items,
        chat: ChatMediaViewerContext.forSource(
          source,
          chatId: widget.chatId,
          entriesOf: ChatMediaEntries.of,
          history: _mediaHistoryOf(source),
          state: _mediaState,
          players: widget.dependencies.deviceLibrary.players,
          downloadContext: widget.kind.downloadContext,
          dateOf: DemoMessageMeta.formatTime,
          // Save, Share and Forward leave the open viewer when protection
          // turns on.
          changes: ListenableBridge(
            _rights.capabilities.select((c) => c.protection),
          ),
          visibleBand: _visibleBand,
          flightLink: _flightLink,
          actionsOf: (entry) {
            final viewerSaves = saves[entry.messageId] ??= _saves.forViewer(
              entry.messageId,
            );
            return ChatViewerChrome.actionsFor(
              entry.item,
              allowed: _itemActionsOf(entry.messageId, entry.item),
              saveLabel: viewerSaves.entryOf(entry.item)?.label,
              canForward: !_forwardDeniedOf(entry.messageId),
              canDelete: true,
              canShowInChat: true,
              canReply: true,
              onAction: (item, action) =>
                  _onViewerAction(viewerSaves, item, action),
            );
          },
        ),
      ),
    );
  }

  /// Whether the chat's protection forbids forwarding the message
  /// [messageId].
  bool _forwardDeniedOf(int messageId) => _rights.capabilities.value.protection
      .forMessage(
        messageProtected:
            _dataSource?.getMessage(messageId)?.isProtected ?? false,
      )
      .contains(ProtectionFlags.forward);

  /// A viewer action on [item] of the viewer's message ([saves]'): save goes
  /// through the viewer's saves, share where the menu's does, show in chat
  /// scrolls the chat to the message (the viewer has closed), and so does
  /// reply; forward, delete and the reply itself are stubs that say what
  /// they would do, as the message menu's are.
  void _onViewerAction(
    ChatViewerSaves saves,
    MediaItem item,
    ChatViewerAction action,
  ) {
    switch (action) {
      case ChatViewerAction.save:
        saves.save(item);
      case ChatViewerAction.share:
        _onMediaAction(saves.messageId, item, MediaItemAction.share);
      case ChatViewerAction.forward:
        _showNotice('Would forward the message');
      case ChatViewerAction.delete:
        _showNotice('Would delete the message');
      case ChatViewerAction.showInChat:
        _showMessage(saves.messageId);
      case ChatViewerAction.reply:
        // The chat at the message, as Show in chat; the reply itself is a
        // stub, as the message menu's is.
        _showMessage(saves.messageId);
        _replyTo(saves.messageId);
    }
  }

  // A stub, as the message menu's is.
  void _replyTo(int _) => _showNotice('Would reply to the message');

  /// Scrolls the chat to [messageId] and highlights it: where a viewer
  /// action that leaves the viewer lands.
  void _showMessage(int messageId) {
    if (!mounted) return;
    unawaited(
      _controller.animateTo(
        messageId,
        highlight: true,
        alignment: 0.5,
        loadPolicy: AnimateToLoadPolicy.immediate,
      ),
    );
  }

  /// The item's options from its semantics action: the per-item rows over
  /// the item's rect.
  void _openItemMenu(
    BuildContext context,
    int messageId,
    MediaHitPart part,
    Rect rect,
  ) {
    final menu = _messageMenu;
    if (menu == null || !mounted) return;
    unawaited(menu.presentItem(context, messageId, part, rect));
  }

  /// A tap on a link preview card: its body opens the page, its button runs
  /// the button's action.
  void _onLinkPreview(
    int messageId,
    LinkPreviewHitPart part,
    LinkPreview page,
  ) {
    switch (part.zone) {
      case LinkPreviewZone.body:
        _onLinkTap(messageId, page.title ?? '', page.url.toString());
      case LinkPreviewZone.button:
        _showNotice('Would open the page in place: ${page.url.host}');
    }
  }

  /// A per-item row other than the save entry ([ChatMediaSaves]): Copy File
  /// Name copies; a file's Share and Show in Folder are [_files]'; the rest
  /// (a picture's share, copy image) show what they would do.
  void _onMediaAction(int messageId, MediaItem item, MediaItemAction action) {
    switch ((action, item.descriptor.fileName)) {
      case (MediaItemAction.copyFileName, final name?):
        unawaited(
          widget.dependencies.clipboard.write(model.RichText.plain(name)),
        );
        _showNotice('File name copied');
      case (MediaItemAction.share, _) when !item.kind.isPicture:
        unawaited(_files.share(messageId, item));
      case (MediaItemAction.showInFolder, _):
        unawaited(_files.reveal(messageId, item));
      case _:
        _showNotice('Would ${action.name} the item');
    }
  }

  void _onAvatarTap(String sender) {
    _showNotice('User Profile: $sender');
  }

  @override
  void dispose() {
    _$spinnerGrace?.cancel();
    _flightLink.dispose();
    _pillLastSeenBaseline.removeListener(_onPillBaselineChanged);
    _lifecycle.dispose();
    // The viewport has detached by now; the keeper writes where the reader
    // was while it was attached.
    _readingPosition?.dispose();
    // A read mark still held in the action log's delay goes now.
    if (_dataSource is BackendChatDataSource || _onAccountSync) {
      _outboxChat?.flushActions();
    }
    _pillLastSeenBaseline.dispose();
    widget.dependencies.notifications?.visibleChat.hidden(
      CachedChatId(widget.chatId),
    );
    if (_outboxChat case final chat?
        when identical(chat.unreadReactions, _unreadReactions)) {
      chat.unreadReactions = null;
    }
    _unreadReactions?.dispose();
    _serverUnreadReactions?.dispose();
    _readGate
      ..removeListener(_onReadGateChanged)
      ..dispose();
    _preview?.removeListener(_onPreviewChanged);
    _previewing.dispose();
    _serverUnread?.dispose();
    _historyStale?.removeListener(_onHistoryStale);
    _pageDownChromeVisible.dispose();
    _unreadBoundary?.dispose();
    _search?.dispose();
    _stopScrollReport();
    _controller.dispose();
    _bodyPainters.clear();
    _saves.dispose();
    _saveFeedback.dispose();
    _files.dispose();
    _protection.dispose();
    _selectionActions.dispose();
    _selection.dispose();
    _spoilers.dispose();
    _stickersRight.removeListener(_refreshEmojiPolicy);
    widget.dependencies.largeEmoji.enabled.removeListener(_refreshEmojiPolicy);
    widget.dependencies.largeEmoji.desktopLimit.removeListener(
      _refreshEmojiPolicy,
    );
    _emojiPolicy.dispose();
    _stages?.dispose();
    _documentStyle?.dispose();
    _stickerInteractions.dispose();
    _media.dispose();
    _mediaHistory?.dispose();
    _mediaState.dispose();
    _http.close();
    _trace?.dispose();
    _presenceFeed?.dispose();
    _$reactionPeers?.dispose();
    _reactionFlight.dispose();
    _quickReactionControl.dispose();
    _inputSet?.dispose();
    _outboxChat?.detach();
    _disposeOwnSource();
    _messageMenu = null;
    _keyboardExtent.dispose();
    _bulletinObstruction?.dispose();
    _attach.dispose();
    _rights.dispose();
    _bulletins.dispose();
    super.dispose();
  }

  /// Frees the message source unless the outbox's binding keeps it.
  void _disposeOwnSource() {
    final source = _dataSource;
    if (source == null || (_outboxChat?.holds(source) ?? false)) return;
    source.dispose();
  }

  Future<void> _init() async {
    final sinceOpen = Stopwatch()..start();
    setState(() {
      _loading = true;
      _loadingLong = false;
      _errorMessage = null;
    });
    _$spinnerGrace?.cancel();
    _$spinnerGrace = Timer(WidgetChatScreen.spinnerGrace, () {
      if (mounted && _loading) setState(() => _loadingLong = true);
    });

    try {
      // final backend = await BackendChatDataSource.connect(
      //   client: Supabase.instance.client,
      // );
      // A chat the outbox sends for keeps its source in the outbox's binding
      // across opens: its outgoing rows and sent messages are there.
      final outboxChat = widget.dependencies.outbox.chat(widget.chatId);
      final backend =
          outboxChat.source ??
          await (widget.dataSourceLoader ?? _loadDemoChat)();

      // The screen may have been popped while `load()` was in flight. The
      // `dispose()` above already ran with `_dataSource == null`, so we
      // would otherwise assign the newly-loaded source into the dead State
      // and never free it.
      if (!mounted) {
        if (!outboxChat.holds(backend)) backend.dispose();
        return;
      }
      // Owned from here on: `dispose()` and the catch below free it, unless
      // the outbox's binding holds it.
      _dataSource = backend;
      // Every chat sends through the outbox, the backend's too: a send shows
      // at once with the clock, outlives a restart and goes again, with the
      // same client message id, until the server answers.
      _outboxChat = outboxChat..unreadReactions = _unreadReactions;
      _rights.followSendInFlight(outboxChat.sendInFlight);
      if ((widget.dependencies.outbox.reactionRights, backend) case (
        final read?,
        BackendChatDataSource(:final cacheId),
      )) {
        _rights.followReactionRights(() => read(cacheId));
      }
      // Messages an earlier run left sending come back first.
      await outboxChat.attach(
        backend,
        capabilities: _rights.capabilities,
        denialText: _rights.denialText,
        onDenied: _rights.showDenied,
        announce: _announceOutgoing,
        askForSource: _askForLostSource,
        atBottom: () => _controller.isAtTail.value,
        delivery: widget.kind.delivery,
        // A refused edit: the message went back to its text; the notice
        // shows on whatever surface is on top, as a denial does.
        onReactionRefused: _rights.refreshReactionRights,
        onEditRejected: () =>
            _surfaces.show(ChatBulletins.editFailed(ChatBulletinStrings.demo)),
      );
      if (!mounted) return;
      // An edit ends when its message is deleted.
      _input.bindMessages(backend);
      // The composer keeps this chat's unsent text; a chat that does not
      // outlive a relaunch keeps none.
      if (_chatKey(backend) case final key?) {
        unawaited(_input.bindDrafts(widget.dependencies.drafts, key));
      }

      // The chat opens at the read mark: the server's (the backend's own
      // call, or the account's chat list), with a read mark of this device
      // the server has not confirmed yet over it. A chat with no known mark
      // (the bundled sources off account sync, a thread the account's list
      // does not have) opens without one and reads nothing it has not
      // shown.
      final account = switch (widget.dependencies.accountSync) {
        final sync? when _onAccountSync => sync.readMarkOf(widget.chatId),
        _ => null,
      };
      final lastRead = switch (backend) {
        final BackendChatDataSource source => _later(
          _later(await _readMarkOf(source), account),
          outboxChat.pendingReadMark,
        ),
        _ when _onAccountSync => switch (_later(
          account,
          outboxChat.pendingReadMark,
        )) {
          final mark? => outboxChat.rowOfReadMark(mark),
          null => null,
        },
        _ => null,
      };
      final centerBands = widget.dependencies.centerBands;
      final chatKey = _chatKey(backend);
      final savedCenterBand = switch (chatKey) {
        final key? => await centerBands.read(key),
        null => null,
      };
      final openPosition = await backend.resolveOpenPosition(
        storedLastRead: lastRead,
        isSelfMessage: _isSelfMessage,
        // No row is loaded yet to walk back through: a saved message the
        // server keeps deleted lands on the nearest older one here.
        savedCenterBand: switch ((savedCenterBand, _outboxChat)) {
          (final band?, final chat?) => ChatCenterBand(
            messageId: chat.keptAtOrBefore(band.messageId),
            offsetFromMessageTop: band.offsetFromMessageTop,
          ),
          (final band, _) => band,
        },
      );
      if (!mounted) return;

      final choice = MessageReactionChoice(
        reactions: outboxChat.reactions,
        flight: _reactionFlight,
        recents: widget.dependencies.recents,
      );
      _quickReaction = MessageQuickReaction(
        setting: widget.dependencies.quickReaction,
        choice: choice,
        setOrder: _bodies.reactionSet.order,
        isBusy: (id) =>
            _input.editing.value != null || outboxChat.isEditPendingAt(id),
        onReply: _replyTo,
      );
      _messageMenu = MessageMenu(
        dataSource: backend,
        clipboard: widget.dependencies.clipboard,
        selection: _selection,
        canEdit: _canEdit,
        reactionFlight: _reactionFlight,
        reactionsOf: (id) => outboxChat.reactions.stripAt(
          id,
          setOrder: _bodies.reactionSet.order,
          recents: choice.recent,
        ),
        chosenOf: (id) => outboxChat.reactions.effectiveAt(id).own.toSet(),
        picker: MessageMenuPicker(
          set: _bodies.reactionSet,
          assets: widget.dependencies.assets,
          packs: widget.dependencies.emojiPacks,
          search: widget.dependencies.reactionSearch,
          resultOf: outboxChat.reactions.resultOfPick,
          onDenied: outboxChat.reactions.deny,
          keyboard: _keyboardExtent,
        ),
        reactors: MessageMenuReactors(
          of: (id) => outboxChat.reactions.reactorsAt(id, kind: _modelKind),
          host: _bodies,
        ),
        actions: MessageMenuActions(
          onReact: (id, reaction, picture, source) => choice.choose(
            id,
            reaction,
            ReactionTrigger.pick,
            origin: picture,
            source: source,
          ),
          onDelete: (messageId) => _handleDeleteSelected([messageId]),
          onDeleteSelected: _handleDeleteSelected,
          onEdit: _beginEdit,
          onCopy: (text) => _showCopied(ChatCopyKind.messages, text),
          onCopySelected: (text) =>
              _showCopied(ChatCopyKind.textSelection, text),
          onCopyLink: (text) => _showCopied(ChatCopyKind.link, text),
          onCopyCode: (text) => _showCopied(ChatCopyKind.code, text),
          onEmojiPacks: (packs) => unawaited(_openEmojiPacks(packs)),
          onViewPack: (pack) => unawaited(_openPack(pack)),
          onLibraryEdit: (edit) =>
              _onLibraryEdited(widget.dependencies.libraryShown.apply(edit)),
          onNotice: _showNotice,
          onMessageLogs: kDebugMode ? _openMessageLogs : null,
          onMediaAction: _onMediaAction,
          onMediaSave: (messageId, items, entry) => _saves.save(
            messageId,
            items,
            entry,
            source: items.length > 1
                ? ChatSaveSource.album
                : ChatSaveSource.menu,
          ),
          onRetry: (messageId) => unawaited(_outboxChat?.retryAt(messageId)),
          onDeleteUnsent: (messageId) => _outboxChat?.deleteAt(messageId),
          onCancelSending: (messageId, item) =>
              _outboxChat?.cancelItemAt(messageId, item.id),
          onCancelEditing: (messageId) => _outboxChat?.cancelEditAt(messageId),
          onForwardItem: (_, _) => _showNotice('forward 1 item'),
          onDeleteItem: _deleteMediaItem,
          onDenied: (actionId, messageId) =>
              _protection.reportDenied(switch (actionId) {
                MessageMenuActionId.forward => CapabilityAction.forward,
                MessageMenuActionId.saveGif => CapabilityAction.save,
                _ => CapabilityAction.copy,
              }, messageId),
        ),
        protectionOf: _protection.flagsOfAll,
        writeAccess: () => _rights.capabilities.value.writeAccess,
        isFailed: (id) => _outboxChat?.isFailedAt(id) ?? false,
        isSending: (id) => _outboxChat?.isSendingAt(id) ?? false,
        isEditPending: (id) => _outboxChat?.isEditPendingAt(id) ?? false,
        mediaOf: (id) => backend.getMessage(id)?.media ?? const [],
        itemActionsOf: _menuItemActionsOf,
        saveEntryOf: _saves.entryFor,
        cardMediaOf: (id) => _cardMediaOf(backend.getMessage(id)),
        linkPreviewUrlOf: (id) => _linkPreviewUrlOf(backend.getMessage(id)),
        contentOf: (id) => switch (backend.getMessage(id)?.text) {
          final text? => _menuContentOf(text),
          null => null,
        },
        emojiPacks: MessageEmojiPacks(
          of: (id) => switch (backend.getMessage(id)?.text) {
            final text? => ChatPackTargets.emojiPacksOf(
              text,
              widget.dependencies.describe,
            ),
            null => const [],
          },
          source: widget.dependencies.packs,
        ),
      );
      _search?.dispose();
      _search = ChatSearchController(dataSource: backend);
      final newest = backend.newestKnownId;
      // The baseline the chat opens with is where its reads start from,
      // not a read itself.
      _readSent = null;
      _pillLastSeenBaseline.value =
          lastRead != null && newest != null && lastRead < newest
          ? lastRead
          : null;
      _readSent = _pillLastSeenBaseline.value;
      _unreadBoundary?.dispose();
      final boundary = _unreadBoundary = UnreadBoundaryController(
        dataSource: backend,
        controller: _controller,
        isSelfMessage: _isSelfMessage,
        boundary: switch (openPosition) {
          MessageOpenPosition(:final unreadBoundary) => unreadBoundary,
          CenterBandOpenPosition() => null,
        },
        readElsewhere: switch (backend) {
          final BackendChatDataSource source => source.readElsewhere,
          _ when _onAccountSync => outboxChat.readElsewhere,
          _ => null,
        },
      );
      if (_onAccountSync) {
        _historyStale
          ?..removeListener(_onHistoryStale)
          ..addListener(_onHistoryStale);
        _serverUnread ??= widget.dependencies.accountSync?.unreadOf(
          widget.chatId,
        );
      }
      switch (openPosition) {
        case MessageOpenPosition(
          :final anchor,
          :final alignment,
          :final tailFitFraction,
          :final pixelOffset,
        ):
          _controller.jumpTo(
            anchor,
            alignment: alignment,
            tailFitFraction: tailFitFraction,
            pixelOffset: pixelOffset,
          );
        case CenterBandOpenPosition(
          :final centerBand,
          :final pendingBoundaryFrom,
        ):
          if (pendingBoundaryFrom case final fromId?) {
            boundary.setPendingBoundary(fromId);
          }
          _controller.jumpToCenterBand(
            centerBand.messageId,
            centerBand.offsetFromMessageTop,
          );
      }
      _readingPosition?.dispose();
      _readingPosition = switch (chatKey) {
        final key? => ChatReadingPositionKeeper(
          store: centerBands,
          chatKey: key,
          saved: savedCenterBand,
          centerBand: _controller.centerBand,
          isAtTail: _controller.isAtTail,
          readMark: _pillLastSeenBaseline,
        ),
        null => null,
      };
      // The rows the chat opens at, and their media's previews, before it
      // shows: each media cell draws its preview on its first frame.
      await ChatOpenWindow.prepare(
        source: switch (backend) {
          final ChatOpenWindowSource source => source,
          _ => null,
        },
        anchor: switch (openPosition) {
          MessageOpenPosition(:final anchor) => anchor,
          CenterBandOpenPosition(:final centerBand) => centerBand.messageId,
        },
        warmPreviews: widget.dependencies.warmPreviews,
        sinceOpen: sinceOpen,
        correlation: ChatCorrelation(chatId: widget.chatId),
      );
    } on Object catch (error, stackTrace) {
      dev.log(
        'Error initializing chat screen',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _unreadBoundary?.dispose();
      _unreadBoundary = null;
      _readingPosition?.dispose();
      _readingPosition = null;
      _disposeOwnSource();
      _dataSource = null;
      _messageMenu = null;
      _errorMessage = error.toString();
    }

    _$spinnerGrace?.cancel();
    if (!mounted) return;
    setState(() => _loading = false);
    // A chat pushed held slides in now, its rows built in this frame.
    HeldOpenScope.ready(context);
  }

  /// The stored read mark of [source]'s chat, or null when the server cannot
  /// be reached: a chat opened from the device's copy offline opens at its
  /// saved reading position, without an unread separator. A chat opened from
  /// the device's copy online (the server was slow) does not wait for it
  /// either: it opens at its saved reading position, and the newest id read
  /// again reports what came while away ([BackendChatDataSource.openedFromCache]).
  static Future<int?> _readMarkOf(BackendChatDataSource source) async {
    if (source.openedFromCache) return null;
    try {
      return await source.getLastReadMessageId();
    } on Object catch (error, stackTrace) {
      dev.log(
        'Read mark unreachable; opening without one',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  static int? _later(int? a, int? b) => switch ((a, b)) {
    (final a?, final b?) => math.max(a, b),
    (final a, final b) => a ?? b,
  };

  /// The most rows one read counts off the chat list's unread count.
  static const int _readCountSpan = 4096;

  /// The row up to which the chat has sent its read mark, or the baseline
  /// it opened with (the read mark it opened at, or what the page-down
  /// seeded as seen when none was known): only a move past it is a read.
  int? _readSent;

  // The server-backed chat keeps the read mark: each move goes to the
  // action log, which holds a burst for a moment, sends the highest, and
  // keeps it across a lost connection or a restart.
  //
  // A chat on account sync puts its read mark at the server's id of the
  // newest message read, and the chat list shows the read at once (the
  // account's local changes), before the server has it. Read marks move
  // only while the chat can be seen: the app shown, the chat's page on top,
  // not a preview ([ChatReadGate]), and only up to rows the reader has seen
  // (the page-down's baseline follows the rows on screen). The baseline
  // the chat opens with is not a read: an unknown read mark is seeded with
  // the newest message as seen for the page-down's count, and sending it
  // would read the whole chat at its open.
  void _onPillBaselineChanged() {
    if (!mounted) return;
    final baseline = _pillLastSeenBaseline.value;
    if (baseline == null) {
      _readSent = null;
      return;
    }
    final sent = _readSent;
    if (sent == null) {
      _readSent = baseline;
      return;
    }
    if (baseline <= sent || _dataSource?.newestKnownId == null) return;
    if (!_readGate.value) return;
    final (upTo, read) = switch ((_dataSource, _outboxChat)) {
      (BackendChatDataSource(), _?) => (
        baseline,
        _readIncoming(sent, baseline, serverIdOf: (id) => id),
      ),
      (_, final chat?) when _onAccountSync => (
        chat.serverReadMarkAt(baseline),
        _readIncoming(sent, baseline, serverIdOf: chat.serverIdOf),
      ),
      _ => (null, const <int>{}),
    };
    if (upTo == null) return;
    _readSent = baseline;
    _outboxChat?.markRead(upTo);
    widget.dependencies.accountSync?.localChanges.put(
      CachedChatId(widget.chatId),
      ChatListLocalChange.readUpTo(upTo, read: read),
    );
    // The read's notifications go at once too, not when the server's read
    // comes back.
    widget.dependencies.notifications?.notifications.readHere(
      CachedChatId(widget.chatId),
      upTo,
    );
  }

  // The server ids of the incoming messages among the rows after [from] up
  // to [to] the chat holds: what a read from [from] to [to] took off the
  // chat's unread count.
  Set<int> _readIncoming(
    int from,
    int to, {
    required int Function(int id) serverIdOf,
  }) {
    final source = _dataSource;
    if (source == null) return const {};
    // A read that jumps far (to the tail of a long backlog) counts the
    // rows it can hold; the server's count corrects the rest.
    return {
      for (var id = math.max(from + 1, to - _readCountSpan); id <= to; id++)
        if (source.getMessage(id) case final message?
            when !_isSelfMessage(message))
          serverIdOf(id),
    };
  }

  // Account sync could not list what changed in the chat: the boundary
  // goes back to the first unread message after the read mark, found as
  // its row loads.
  void _onHistoryStale() {
    final from = switch (_pillLastSeenBaseline.value) {
      final mark? => mark + 1,
      null => _dataSource?.newestKnownId,
    };
    if (from != null) _unreadBoundary?.setPendingBoundary(from);
  }

  /// Opens the Logs screen on the events of the message with [messageId],
  /// the chat's capabilities at its top.
  /// An outgoing message's records follow its client message id, which
  /// stays the same while its row moves.
  void _openMessageLogs(int messageId) => unawaited(
    Navigator.of(context).push(
      JournalPage.route(
        journal: widget.dependencies.journal,
        filter: switch (_outboxChat?.clientMessageIdAt(messageId)) {
          final clientMessageId? => JournalFilter.ofOutgoing(clientMessageId),
          null => JournalFilter.ofMessage('$messageId'),
        },
        capabilities: _rights.capabilities,
      ),
    ),
  );

  /// Key of [source]'s chat in the per-chat stores, the center-band and the
  /// draft store (a key-value name), or `null` for a chat whose history does
  /// not survive a relaunch. Each demo chat of the list has its own
  /// ([demoChatKey]): its draft is its own and its row shows it.
  String? _chatKey(ChatDataSource source) => switch (source) {
    BackendChatDataSource(:final chatId) => 'backend.$chatId',
    CommentsDataSource() => WidgetChatScreen.demoChatKey(widget.chatId),
    _ => null,
  };

  /// Page-down goes to the unread boundary until its separator has been
  /// seen, pending boundaries included; afterwards it goes to the newest
  /// message.
  bool _pageDownToUnseenBoundary() {
    final fromId = _unreadBoundary?.unseenFromId;
    if (fromId == null) return false;
    unawaited(
      _controller.animateTo(
        fromId,
        alignment: ChatDataSourceX.unreadBoundaryAlignment,
        pixelOffset: ChatDataSourceX.unreadBoundaryPixelOffset,
        highlight: false,
      ),
    );
    return true;
  }

  static const String _demoSender = 'Hixie';

  /// Demo "signed-in user" — same predicate for viewport follow-tail and FAB.
  static bool _isSelfMessage(IChatMessage message) =>
      message.sender == _demoSender;

  /// The demo chat: the bundled comments, then the media messages as the
  /// newest.
  static Future<ChatDataSource> _loadDemoChat() =>
      CommentsDataSource.load(tailMedia: DemoMediaMessages.all);

  /// Sends [text] as one send of the chat: in slow mode the next send waits
  /// an interval, and this one is pending until it lands. [payload] is the
  /// rest of the message (its link preview, `invertMedia`).
  ///
  /// Every chat sends through the outbox, the backend's too: its row shows
  /// at once and the outbox's own checks hold a send slow mode refuses. A
  /// send before the chat is bound has nowhere to go.
  Future<void> _sendInChat(
    String text, {
    Map<String, Object?> payload = const {},
  }) async {
    if (_outboxChat case final chat?) {
      _sent(chat.sendText(text, extras: payload) != null);
    }
  }

  /// Sends the attach sheet's plan through the outbox, or each text as a
  /// message where the chat's backend sends (it takes text alone).
  void _sendPlanned(
    List<PlannedSend> sends, {
    required List<String> bodies,
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) {
    if (_outboxChat case final chat?
        when _dataSource is! BackendChatDataSource) {
      // An outbox row shows its items as media: its text is the caption.
      // The messages go in at the platform's pace, each once its previews
      // are read; the first accepted starts slow mode's wait.
      var started = false;
      unawaited(
        chat.sendPlannedInTurn(
          sends,
          bodies: [
            for (final send in sends) ChatAttachMessages.captionOf(send),
          ],
          prepared: prepared,
          sources: sources,
          origins: origins,
          onAccepted: (_) {
            if (started || !mounted) return;
            started = true;
            _sent(true);
          },
        ),
      );
      return;
    }
    unawaited(() async {
      for (final body in bodies) {
        await _sendInChat(body);
      }
    }());
  }

  // A send the outbox accepted starts slow mode's wait and clears the unread
  // boundary of the open it was sent from.
  void _sent(bool accepted) {
    if (!accepted) return;
    _presenceFeed?.messageSent();
    _rights.startInterval();
    _unreadBoundary?.clear();
    _reactionFlight.cancelAll();
  }

  /// Sends what the composer produced: its body, and its link preview and
  /// `invertMedia` as the message's payload, which the demo sources keep
  /// and the bubbles read as a received message's.
  Future<void> _sendComposed(ChatOutgoingMessage message) =>
      _sendInChat(message.body, payload: message.toJson()..remove('body'));

  // A chat the outbox sends for deletes through it: the server keeps the
  // delete, so the message stays gone after a restart.
  void _handleDeleteSelected(Iterable<int> ids) {
    final toDelete = ids.toList();
    switch (_outboxChat) {
      case final chat?:
        chat.deleteMessages(toDelete);
      case null:
        _dataSource?.removeMessages(toDelete);
    }
    _selection.clear();
  }

  // Takes [item] out of the album [messageId]; its other items and its
  // caption stay.
  void _deleteMediaItem(int messageId, MediaItem item) {
    if (_outboxChat case final chat?) {
      chat.removeItem(messageId, item.id);
      return;
    }
    final ds = _dataSource;
    if (ds?.getMessage(messageId) case final UserChatMessage message?) {
      final rest = [
        for (final kept in message.media)
          if (kept.id != item.id) kept,
      ];
      if (rest.isEmpty) {
        _handleDeleteSelected([messageId]);
        return;
      }
      ds!.updateMessage(
        message.copyWith(updatedAt: DateTime.now(), media: rest),
      );
    }
  }

  Future<void> _handleEditSelected(int messageId, String text) async {
    // The server keeps the edit of a chat the outbox sends for.
    if (_outboxChat case final chat?) {
      chat.edit(messageId, text);
      return;
    }
    final ds = _dataSource;
    if (ds?.getMessage(messageId) case final UserChatMessage message?) {
      ds!.updateMessage(
        message.copyWith(updatedAt: DateTime.now(), content: text),
      );
    }
  }

  /// Host message-menu seam for a primary tap and a secondary click (the
  /// request's gesture): the menu's policy says which of them open it on the
  /// running platform ([MessageMenuPolicy.outcomeOf]).
  Future<void> _presentMessageMenu(ChatMessageMenuRequest request) async {
    final menu = _messageMenu;
    // One menu at a time: a burst of taps on the error badge opens it once.
    if (menu == null || !mounted || menu.isPresenting) return;
    if (!menu.opensOn(context, request)) return;
    if (request.partId case DemoErrorBadgePart(:final pointerKind)) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.outbox,
        DemoOutgoingOp.badgeMenuOpened,
        correlation: ChatCorrelation(
          chatId: widget.chatId,
          clientMessageId: _outboxChat?.clientMessageIdAt(request.messageId),
          scrollId: '${request.messageId}',
        ),
        fields: () => {'pointer': pointerKind.name},
      );
    }
    await menu.present(context, request);
  }

  // A long press is the menu's where the platform says so (a failed
  // message), else the viewport's selection.
  bool _takesMessageLongPress(ChatMessageMenuRequest request) {
    final menu = _messageMenu;
    if (menu == null || !mounted) return false;
    if (menu.isPresenting) return true;
    return menu.takesLongPress(context, request);
  }

  // A send's start and end, spoken by assistive technology.
  void _announceOutgoing(String announcement) {
    if (!mounted) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        announcement,
        Directionality.of(context),
      ),
    );
  }

  // The file of an item whose upload source was lost, asked of the user
  // again for a retry.
  Future<SourceBytes?> _askForLostSource(MediaItemId item) async {
    final intake = await PlatformIntake.fileIntake();
    if (!mounted) return null;
    return SourceLostPrompt.ask(context, intake: intake);
  }

  /// Stable per-state tear-off — same reference for the widget's lifetime,
  /// so the viewport's skip-rebuild cache stays warm across parent rebuilds.
  /// Sender-run chrome comes from viewport [MessageRunLayout], not ad-hoc
  /// neighbor walks here.
  // In a preview a row takes no gesture (a tap, a long press, a double tap,
  // a link, a media cell): the viewport under it still scrolls, and the tap
  // goes to the preview's card.
  Widget _buildMessage(
    BuildContext context,
    int id,
    IChatMessage? message,
    ChatMessageStatus status,
    MessageRunLayout runLayout,
  ) => ValueListenableBuilder<bool>(
    valueListenable: _previewing,
    builder: (context, previewing, row) =>
        IgnorePointer(ignoring: previewing, child: row),
    child: buildDemoMessage(
      context,
      id,
      message,
      status,
      runLayout,
      selection: _selection,
      host: _bodies,
      outbox: _outboxChat,
      onAvatarTap: _onAvatarTap,
      onSenderTap: _onAvatarTap,
    ),
  );

  void _selectTextFromBar() {
    if (_selection.count != 1) return;
    _selection.enterTextSelection(_selection.selectedIds.first);
  }

  Widget _buildChunkError(
    BuildContext context,
    ChatChunkErrorDetails details,
  ) => DemoChunkErrorTile(
    firstId: details.firstId,
    lastId: details.lastId,
    attempt: details.attempt,
    onRetry: details.retry,
  );

  Widget _buildEmpty(BuildContext context) => const DemoEmptyState();

  Widget _buildUnreadSeparator(BuildContext context) => const UnreadSeparator();

  Widget _buildInitialSkeleton(BuildContext context) =>
      const DemoInitialSkeleton();

  // Whether the message may be edited: not a sticker or a GIF.
  bool _canEdit(int messageId) => switch (_dataSource?.getMessage(messageId)) {
    final message? => MessageEditability.canEdit(
      message,
      delivery: switch (_outboxChat) {
        final outbox? when outbox.isFailedAt(messageId) =>
          MessageMenuDelivery.failed,
        final outbox? when outbox.isSendingAt(messageId) =>
          MessageMenuDelivery.sending,
        _ => MessageMenuDelivery.sent,
      },
    ),
    null => false,
  };

  void _beginEdit(int messageId) {
    if (!_canEdit(messageId)) return;
    final message = _dataSource?.getMessage(messageId);
    final content = message?.text;
    if (message == null || content == null) return;
    _selection.clear();
    _input.beginEdit(
      messageId,
      content,
      caption: MessageEditability.editsCaption(message),
    );
  }

  /// Asks before the recent content of [kind] is cleared: the recent
  /// stickers in their own words, the emoji recents in theirs.
  Future<bool> _confirmClearRecents(SemanticKind kind) async {
    if (!mounted) return false;
    final panel = ChromeStringsScope.panelOf(context);
    final (title, message) = switch (kind) {
      SemanticKind.sticker => (
        panel.clearRecentStickersTitle,
        panel.clearRecentStickersMessage,
      ),
      _ => (panel.clearRecentsTitle, panel.clearRecentsMessage),
    };
    // Under a pointer the question is a box on a layer of its own, as a pack
    // removal's is; on touch the chrome alert.
    if (AppPlatformPolicy.current().asksInBoxes) {
      return ChatConfirmBox.open(
        context,
        ChatConfirmBox(
          title: title,
          question: message,
          confirm: panel.clearAction,
          cancel: panel.cancelAction,
        ),
      );
    }
    final confirmed = await ChromeAlert.show(
      context,
      title: title,
      message: message,
      confirm: panel.clearAction,
      cancel: panel.cancelAction,
    );
    return confirmed ?? false;
  }

  // A pack title in the panel, or "View pack" in its preview: the pack's
  // sheet, a sticker sheet or an emoji sheet by what the pack holds. Its
  // stickers are sent, and its emoji inserted, through the input set as a
  // pick from the panel is; stickers only where the chat allows them.
  Future<void> _openPack(PackId id, {ContentKey? previewEmoji}) async {
    final dependencies = widget.dependencies;
    final lookup = await dependencies.packs.lookup(id);
    if (!mounted) return;
    final kind = switch (lookup) {
      PackLookup$Found(:final pack) => pack.kind,
      // The sheet says the pack is not there.
      _ => PackKind.stickers,
    };
    final input = _input;
    final canPick = kind == PackKind.emoji || _stickersRight.value.isAllowed;
    await _overChat(
      ChatPackSheets.open(
        context,
        dependencies: dependencies,
        bulletins: _bulletins,
        pack: id,
        kind: kind,
        onPick: canPick
            ? (item) => input.pickContent(item.key, kind: item.semanticKind)
            : null,
        onCopy: (item) => input.copyContent(item.key),
        previewEmoji: previewEmoji,
      ),
    );
  }

  // The menu's "contains emoji from N packs": one emoji sheet of them all,
  // whose emoji insert into the composer as a pick from the panel does.
  Future<void> _openEmojiPacks(List<PackId> packs) {
    final input = _input;
    return _overChat(
      ChatPackSheets.openEmojiPacks(
        context,
        dependencies: widget.dependencies,
        bulletins: _bulletins,
        packs: packs,
        onPick: (item) => input.pickContent(item.key, kind: item.semanticKind),
        onCopy: (item) => input.copyContent(item.key),
      ),
    );
  }

  // Holds the chat's stickers while a pack sheet is over it: what is under
  // the sheets pauses while their own stickers play. The app's
  // route observer leaves the clock running for a pack sheet (it holds it
  // only while the sheet moves), so the chat is held on its own.
  Future<void> _overChat(Future<void> sheet) async {
    final claim = _input.holdChatPlayback();
    try {
      await sheet;
    } finally {
      claim.release();
    }
  }

  // A pack named by what was tapped in the chat, if any.
  void _openPackOf(PackId? id, {ContentKey? previewEmoji}) {
    if (id != null) unawaited(_openPack(id, previewEmoji: previewEmoji));
  }

  // A pack's edit asked by the panel: applied with its bulletin, a removal
  // or an archiving behind Undo.
  void _editPack(LibraryPackEdit edit) {
    if (!mounted) return;
    final dependencies = widget.dependencies;
    final pack = switch (dependencies.packs.peek(edit.id)) {
      PackLookup$Found(:final pack) => pack,
      _ => null,
    };
    if (pack == null) {
      ChatPackSheets.applyAlone(dependencies.library, edit);
      return;
    }
    final requests = [(edit: edit, pack: pack)];
    final strings = ChromeStringsScope.packSheetOf(context);
    void apply() => ChatPackSheets.apply(
      dependencies.library,
      requests,
      strings,
      _bulletins,
    );
    // Under a pointer a removal asks first; the panel it came from stays up
    // while it is asked.
    if (AppPlatformPolicy.current().confirmsPackRemovals &&
        ChatPackSheets.takesAway(requests)) {
      final hold = _input.presentation.holdAutoHide();
      unawaited(
        ChatConfirmBox.open(context, ChatPackSheets.confirmBoxOf(requests))
            .then((confirmed) {
              if (confirmed && mounted) apply();
            })
            .whenComplete(hold.release),
      );
      return;
    }
    apply();
  }

  // The demo sends no media: it shows what it would send, as a composer
  // shows pasted media before sending it. Cancelling pastes the text
  // that came with the media, if any.
  Future<bool> _onPastedMedia(List<PastedMedia> media) async {
    if (!mounted) return false;
    final send = await showPastedMediaSheet(context, media);
    if (send) {
      _showNotice(
        media.length == 1
            ? 'Would send 1 item'
            : 'Would send ${media.length} items',
      );
    }
    return send;
  }

  // A demo label: what the screen would do, where the demo does nothing.
  //
  // Raised from callbacks of whatever surface is up (the viewer's actions,
  // a menu's), with no context of theirs: on the topmost live surface.
  void _showNotice(String text) {
    if (!mounted) return;
    _surfaces.show(ChatBulletins.notice(text));
  }

  void _copySelected() {
    if (_selection.isTextSelectionActive) {
      unawaited(_selection.copyTextSelection());
      return;
    }
    final source = _dataSource;
    if (source == null) return;
    // A protected member refuses the copy; the facade reports it.
    if (_selection.refusesCopy(_selection.selectedIds)) return;
    final copied = ChatMessagesCopyFormat.forPolicy(
      _selection.selectionPolicy,
    ).compose(ChatCopiedMessage.of(_selection.selectedIds, source));
    if (copied.isEmpty) return;
    unawaited(widget.dependencies.clipboard.write(copied));
    ChatCopyFeedback.endSelection(_selection);
    _showCopied(ChatCopyKind.messages, copied.plain);
  }

  void _editSelectedFromBar() {
    if (_selection.count != 1) return;
    _beginEdit(_selection.selectedIds.first);
  }

  @override
  Widget build(BuildContext context) => BulletinSurfacesScope(
    // The chat's host registers on the screen's stack: the app's, or the
    // screen's own without one.
    surfaces: _surfaces,
    child: Builder(builder: _buildScreen),
  );

  Widget _buildScreen(BuildContext context) {
    final chat = _buildChat(context);
    final drop = _attach.dropSource;
    if (drop == null || _loading || _dataSource == null) return chat;
    // Desktop and web: files dragged over the chat open (or add to) the
    // confirm box, by the zone they are dropped in.
    return AttachDropOverlay(
      source: drop,
      policy: _attach.policy,
      boxOpen: _attach.boxOpen,
      maxFileBytes: _rights.value.limits.fileSize,
      onDrop: (files, {required asFiles}) =>
          unawaited(_attach.openBox(context, files, asFiles: asFiles)),
      child: chat,
    );
  }

  Widget _buildChat(BuildContext context) {
    if (_errorMessage != null) {
      return DemoBackendError(message: _errorMessage!, onRetry: _init);
    }
    if (_loading || _dataSource == null || _search == null) {
      // A chat read from the device is ready within the grace: its wallpaper
      // alone shows until the rows land, never a spinner.
      return Scaffold(
        body: DemoChatWallpaper(
          child: _loadingLong
              ? const Center(child: CircularProgressIndicator())
              : const SizedBox.expand(),
        ),
      );
    }
    final chatScrollTheme = ChatScrollTheme.of(context);
    final messageTheme = chatScrollTheme.message;
    final search = _search!;
    final mobilePanel = _input.panelInKeyboardPlace;

    return ControllerScope.value(
      search,
      // In a preview the back is the preview's own: the chat claims none
      // (it would see the list's route under the card).
      child: PopScope(
        canPop: _previewing.value,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop || _previewing.value) return;
          // A popup, a menu or a peek over the chat closes itself.
          if (ChromeBackClaim.isHeldOn(ModalRoute.of(this.context))) return;
          _runBack(ChatBackTrigger.system);
        },
        // The user's message corners (the settings), as they move.
        child: ValueListenableBuilder<double>(
          valueListenable: widget.dependencies.messageCorners.radius,
          builder: (context, radius, child) => ChatScrollTheme(
            data: chatScrollTheme.copyWith(
              message: (messageTheme ?? ChatMessageThemeData.fallback).copyWith(
                bubbleRadius: radius,
              ),
            ),
            child: child!,
          ),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarContrastEnforced: false,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.light,
              systemStatusBarContrastEnforced: false,
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: StateConsumer<ChatSearchController, ChatSearchState>(
                listener: _onSearchStateChanged,
                child: DemoChatSurface(
                  // Above the chat, the composer and the panel: the copy
                  // shortcut reaches here from any one's focus. The
                  // composer's own copy sits below and wins when it has a
                  // selection; otherwise its action is disabled and the
                  // intent comes up to this one.
                  child: Actions(
                    actions: <Type, Action<Intent>>{
                      CopySelectionTextIntent: _CopySelectedAction(
                        selection: _selection,
                        onCopy: _copySelected,
                      ),
                    },
                    // Every scroll key has an owner (ADR 012, desktop key
                    // routing): the field keeps those it edits with, the
                    // panel under the mouse takes the rest, else the chat.
                    // On a desktop nobody is left with the focus: the router
                    // takes it when the field is left.
                    // The field is that fallback, as the reference desktop
                    // client focuses its field when it shows a chat and
                    // keeps it there while the history is clicked; with
                    // messages selected the history holds the keys (the
                    // router's own node, under the copy action).
                    child: ViewportScrollRouter(
                      holdsFocus: switch (AppPlatformPolicy.current()) {
                        AppPlatformPolicy$Desktop() => true,
                        _ => false,
                      },
                      focusFallback: () =>
                          _previewing.value ||
                              _selection.isSelectionMode ||
                              _selection.isTextSelectionActive
                          ? null
                          : _input.composer.focusNode,
                      refocusOn: _selection,
                      child: _buildScreenBody(
                        search: search,
                        mobilePanel: mobilePanel,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The chat region with its bulletins, and the popup or docked panel over
  /// it.
  Widget _buildScreenBody({
    required ChatSearchController search,
    required bool mobilePanel,
  }) {
    final input = _input;
    final insets = input.insets;
    return GlassSourceScope(
      child: Stack(
        key: _presentationSpace,
        children: <Widget>[
          // A docked panel takes width from the chat region; the
          // popup and the dock draw above it.
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: insets.inlineEnd,
              builder: (context, inlineEnd, child) => Padding(
                padding: EdgeInsetsDirectional.only(end: inlineEnd),
                child: child,
              ),
              // The bulletins over the chat, above the
              // composer and its keyboard or panel. They sit
              // at the chat's bottom padding on the frame it
              // changes, so they move with the composer.
              child: ChromeIconScope(
                icons: const {
                  ...ChatBulletins.icons,
                  ...ChatSaveFeedback.icons,
                },
                child: BulletinHost(
                  controller: _bulletins,
                  obstruction: _bulletinObstruction,
                  tracksObstruction: true,
                  builders: _bulletinBuilders,
                  child: _buildChatRegion(
                    search: search,
                    mobilePanel: mobilePanel,
                  ),
                ),
              ),
            ),
          ),
          if (!mobilePanel)
            Positioned.fill(
              child: PanelPresentationView(controller: input.presentation),
            ),
        ],
      ),
    );
  }

  /// Where the chat shows its messages now, for the viewer's flight: the
  /// list's box less what it reserves for the header and the composer, in
  /// global coordinates as drawn (a viewer's zoom of the whole screen
  /// included). Null while the list is not laid out.
  Rect? _visibleBand() {
    final object = _history.currentContext?.findRenderObject();
    if (object case final RenderBox box when box.attached && box.hasSize) {
      final insets = _input.insets;
      final top = insets.topPadding.value;
      final bottom = box.size.height - insets.bottomPadding.value;
      final band = Rect.fromLTRB(
        0,
        top,
        box.size.width,
        bottom < top ? top : bottom,
      );
      return MatrixUtils.transformRect(box.getTransformTo(null), band);
    }
    return null;
  }

  /// On a desktop a click in the history is inside the composer's field for
  /// its focus, as in the reference desktop client, where the history never
  /// takes the focus from the field: typing goes on after it. A text or
  /// message selection the press starts moves the keys as the scroll
  /// router says (ADR 012, desktop key routing). On touch a tap on the
  /// history lets the field go, and the soft keyboard with it.
  Widget _historyKeepsField(Widget history) =>
      switch (AppPlatformPolicy.current()) {
        AppPlatformPolicy$Desktop() => TextFieldTapRegion(child: history),
        _ => history,
      };

  /// [history] with the media viewer's flight layer over it: in the glass
  /// source and under the bars, so the header and the composer cover the
  /// flying picture, their glass blurring it, as they cover the cell.
  Widget _withFlightLayer(Widget history) => Stack(
    fit: StackFit.expand,
    children: [
      history,
      ViewerFlightLayer(link: _flightLink),
    ],
  );

  /// The chat, its chrome and the composer, in the box the docked panel
  /// leaves.
  Widget _buildChatRegion({
    required ChatSearchController search,
    required bool mobilePanel,
  }) {
    final input = _input;
    final insets = input.insets;
    final previewing = _previewing.value;
    return Stack(
      children: <Widget>[
        // Chat fills the screen; the composer is stacked over its bottom.
        Positioned.fill(
          key: _history,
          child: ReactionFlightOverlay(
            flight: _reactionFlight,
            personBuilder: DemoReactorPeople(_bodies).picture,
            child: ValueListenableBuilder(
              valueListenable: widget.dependencies.quickReaction.control,
              builder: (context, shown, history) => QuickReactionLayer(
                controller: _quickReactionControl,
                set: _bodies.reactionSet,
                enabled: shown,
                covered: () => EdgeInsets.only(
                  top: insets.topPadding.value,
                  bottom: insets.bottomPadding.value,
                ),
                child: history!,
              ),
              child: GlassSource(
                child: _withFlightLayer(
                  DemoChatWallpaper(
                    child: MarkdownPainterCacheScope(
                      cache: _bodyPainters,
                      child: BodyPrefill(
                        cache: _bodyPainters,
                        controller: _controller,
                        dataSource: _dataSource!,
                        selection: _selection,
                        embedResolver: _bodies.embedResolver,
                        child: MessageMediaStateScope(
                          state: _mediaState,
                          child: _historyKeepsField(
                            ChatKeyboardShortcuts(
                              controller: _controller,
                              selectionController: _selection,
                              reverse: true,
                              preserveExternalFocus: true,
                              // A fresh outgoing row appears as its platform does.
                              child: DemoRowAppearanceScope(
                                atBottom: () => _controller.isAtTail.value,
                                // The list alone, under the bars: the part a
                                // viewer's policy may scale as content.
                                builder: (context, rowSlide) =>
                                    ViewerBackdropZoom(
                                      layer: ViewerBackdropLayer.content,
                                      child: ChatScrollView(
                                        reverse: true,
                                        rowSlide: rowSlide,
                                        dataSource: _dataSource!,
                                        controller: _controller,
                                        selectionController: _selection,
                                        onIdleMessageTap: previewing
                                            ? null
                                            : _presentMessageMenu,
                                        onSecondaryMessageTap: previewing
                                            ? null
                                            : _presentMessageMenu,
                                        onMessageLongPress: previewing
                                            ? null
                                            : _takesMessageLongPress,
                                        hasDoublePress: _hasDoublePress,
                                        onDoublePress: previewing
                                            ? null
                                            : _onDoublePress,
                                        isSelfMessage: _isSelfMessage,
                                        bottomPadding: insets.bottomPadding,
                                        topPadding: insets.topPadding,
                                        messageBuilder: _buildMessage,
                                        chunkErrorBuilder: _buildChunkError,
                                        emptyBuilder: _buildEmpty,
                                        loadingBuilder: _buildInitialSkeleton,
                                        scrollActivityTiming:
                                            const ChatScrollActivityTiming(),
                                        dayHeaderDelegate:
                                            const ChatPushingDayHeader(),
                                        dateSeparatorBuilder:
                                            (context, bucket, date) =>
                                                DateSeparator(date: date),
                                        unreadBoundary: _unreadBoundary,
                                        unreadSeparatorBuilder:
                                            _buildUnreadSeparator,
                                        senderRunLayout:
                                            switch (_unreadBoundary) {
                                              final boundary? =>
                                                UnreadBoundarySenderRunLayout(
                                                  boundary: boundary,
                                                ),
                                              null =>
                                                DefaultChatSenderRunLayout
                                                    .instance,
                                            },
                                      ),
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Side controls — page-down + search up/down share one stack.
        _ChatSideControlsHost(
          pageDownChromeVisible: _pageDownChromeVisible,
          unreadReactions: _unreadReactions,
          serverUnread: _serverUnread,
          previewing: _previewing,
          bottomInset: insets.bottomPadding,
          onSearchStep: _onSearchStep,
          pageDown: ChatScrollToBottomButton(
            embedded: true,
            controller: _controller,
            dataSource: _dataSource!,
            isSelfMessage: _isSelfMessage,
            lastSeenNewestId: _pillLastSeenBaseline,
            reading: _readGate,
            serverUnread: _serverUnread,
            interceptTap: _pageDownToUnseenBoundary,
            onChromeVisibleChanged: (visible) =>
                _pageDownChromeVisible.value = visible,
          ),
        ),
        // Soft fade over chat in the chrome zone. Under the composer so the
        // panel is not washed, and outside the glass source so the island
        // frosts the chat and not this wash. None in a preview: there is no
        // composer to fade under. Each slot keeps its place in the stack
        // (an empty positioned box in a preview: a box that is not
        // positioned would size the stack to itself), so expanding keeps
        // the others' state.
        if (previewing)
          const _EmptySlot()
        else
          ValueListenableBuilder<double>(
            valueListenable: insets.bottomPadding,
            builder: (context, zoneHeight, _) {
              if (zoneHeight <= 0) return const SizedBox.shrink();
              return Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: zoneHeight,
                child: ComposerBottomFade(
                  zoneHeight: zoneHeight,
                  color: ChromeThemeScope.composerOf(context).contentFade,
                ),
              );
            },
          ),
        // Bottom chrome. Insets math:
        //   bottomPadding = composer extent + presentation occupancy.bottom
        // The occupancy holds the live soft keyboard or the panel, whichever
        // is taller, bottom safe area included; the composer's own pad is
        // the part of the band the occupancy has not covered.
        // In a preview the composer is laid out offstage (not painted, no
        // input, no focus, no tickers) and the viewport keeps no room for
        // it (only the preview's gap): its extent is known, so the expand
        // reserves its true room in
        // the frame the card snaps, and no row moves a frame later.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Offstage(
            offstage: previewing,
            child: TickerMode(
              enabled: !previewing,
              child: ExcludeFocus(
                excluding: previewing,
                child: ChatBottomChrome(
                  input: input,
                  selection: _selection,
                  islandKey: _composerGlassKey,
                  anchorSpace: _presentationSpace,
                  bulletins: _bulletins,
                  onAttachPressed: () => unawaited(_attach.open(context)),
                  onVoicePressed: () => _showNotice('Voice is not in the demo'),
                  searching: search.select(
                    (s) => s.maybeMap(closed: (_) => false, orElse: () => true),
                  ),
                  searchPanel: const ChatSearchPanel(),
                ),
              ),
            ),
          ),
        ),
        // Soft fade over the chat under the header, in a preview too: the
        // header's band and one more, ramping out over its last 48.
        ValueListenableBuilder<double>(
          valueListenable: insets.topPadding,
          builder: (context, top, _) => Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 1,
            child: ChatTopFade(zoneHeight: top + 1),
          ),
        ),
        // The chat's header: back, the chat with its subtitle (the
        // connection's status while the app is not online), search and the
        // more-options menu; the search field while searching, the count
        // and the actions on them while messages are selected.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<ChatHeaderSelection>(
            valueListenable: _selectionActions,
            builder: (context, selected, _) => ValueListenableBuilder<bool>(
              valueListenable: search.select(
                (s) => s.maybeMap(closed: (_) => false, orElse: () => true),
              ),
              builder: (context, searchOpen, _) => previewing
                  ? ChatHeader.preview(
                      title: widget.title,
                      subtitle: _headerSubtitle,
                      subtitleBuilder: _presenceSubtitle(),
                      status: widget.dependencies.connection.status,
                      chat: widget.chatId,
                    )
                  : ChatHeader(
                      title: widget.title,
                      subtitle: _headerSubtitle,
                      subtitleBuilder: _presenceSubtitle(),
                      status: widget.dependencies.connection.status,
                      chat: widget.chatId,
                      onBack: _headerBack,
                      // A chat that was a preview is pushed over the list
                      // once the card's bounce is over, but it is the
                      // full chat from the expand's start: its back shows
                      // with the composer, not with the route.
                      backInChat:
                          _preview != null ||
                          (ModalRoute.of(context)?.impliesAppBarDismissal ??
                              false),
                      onSearch: search.open,
                      searchOpen: searchOpen,
                      searchField: const ChatSearchField(),
                      menu: _headerMenu(),
                      onMenuOpenChanged: (open) => _optionsMenuOpen = open,
                      selectionCount: selected.count,
                      selectionActions: selected.actions,
                      selectionCapHits: _selection.capHits,
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// What of the chat is open, for a back ([ChatBackPolicy]).
  ChatBackState get _backState => ChatBackState(
    optionsMenuOpen: _optionsMenuOpen,
    keyboardOpen: _input.keyboardUp,
    messageMenuOpen: _messageMenu?.isPresenting ?? false,
    textSelection: _selection.isTextSelectionActive,
    selection: _selection.isSelectionMode,
    panelOpen: _input.isPanelVisible,
    searchOpen: _search?.isOpen ?? false,
  );

  /// One back from [trigger]: closes the chat's innermost layer, or leaves
  /// the chat; returns whether it left.
  bool _runBack(ChatBackTrigger trigger) {
    switch (ChatBackPolicy.resolve(_backState, trigger)) {
      case ChatBackStep.closeOptionsMenu || ChatBackStep.messageMenu:
        // Their own surfaces take the back.
        return false;
      case ChatBackStep.closeKeyboard:
        FocusManager.instance.primaryFocus?.unfocus();
        unawaited(widget.softKeyboard.hide());
        return false;
      case ChatBackStep.clearTextSelection:
        _selection.clearTextSelection();
        return false;
      case ChatBackStep.clearSelection:
        _selection.clear();
        return false;
      case ChatBackStep.closePanel:
        unawaited(_input.handleBack());
        return false;
      case ChatBackStep.endSearch:
        // The field goes with the search, and the keyboard with the field;
        // the chat stays where the last result put it.
        FocusManager.instance.primaryFocus?.unfocus();
        _search?.close();
        return false;
      case ChatBackStep.leave:
        // `pop`, not `maybePop`: the chat's pop scope vetoes every pop to
        // close its own layers first, so `maybePop` would land here again.
        // Out of any route: a chat that was a preview, its card still
        // bouncing, not pushed yet. The navigator's top is another page.
        if (ModalRoute.of(context) == null) return false;
        final navigator = Navigator.of(context);
        if (!navigator.canPop()) return false;
        navigator.pop();
        return true;
    }
  }

  /// The header's back: ends the selection or the search it shows, or
  /// leaves.
  Future<bool> _headerBack() async => _runBack(ChatBackTrigger.header);

  /// What the header says under the chat's name while online: the demo has
  /// no presence or member counts of its own, so a line of its [ChatKind].
  String? get _headerSubtitle => switch (widget.kind) {
    ChatKind.privateChat => 'last seen recently',
    ChatKind.savedMessages => null,
    ChatKind.group => '${DemoPresence.membersOf(widget.chatId)} members',
    ChatKind.channel => '${widget.chatId.length * 113 + 9} subscribers',
  };

  DemoReactionPeers? _$reactionPeers;

  /// The demo peers' reactions in this chat, made on first use; null
  /// without the demo's update log.
  DemoReactionPeers? _reactionPeers() =>
      switch (widget.dependencies.accountSync?.log) {
        final log? => _$reactionPeers ??= DemoReactionPeers(
          log: log,
          chatId: widget.chatId,
          recent: _recentReactable,
          reactions: _bodies.reactionSet.order,
        ),
        null => null,
      };

  // The newest loaded messages the server stores, the newest first.
  List<DemoReactable> _recentReactable() {
    final source = _dataSource;
    final outbox = _outboxChat;
    final newest = source?.newestKnownId;
    if (source == null || outbox == null || newest == null) return const [];
    return [
      for (var id = newest; id > newest - _reactableReach && id >= 0; id--)
        if (source.getMessage(id) case final UserChatMessage message
            when !outbox.isSendingAt(id) && !outbox.isFailedAt(id))
          (id: outbox.serverIdOf(id), own: _isSelfMessage(message)),
    ];
  }

  static const int _reactableReach = 64;

  /// The chat's kind as the domain names it.
  model.ChatKind get _modelKind => switch (widget.kind) {
    ChatKind.privateChat || ChatKind.savedMessages => model.ChatKind.direct,
    ChatKind.group => model.ChatKind.group,
    ChatKind.channel => model.ChatKind.channel,
  };

  /// The header's subtitle over the account's presence: a send action, the
  /// peer's status, the group's members online; null without presence.
  Widget Function(TextStyle style)? _presenceSubtitle() {
    final presence = widget.dependencies.presence;
    if (presence == null) return null;
    final chat = CachedChatId(widget.chatId);
    return (style) => ChatPresenceSubtitle(
      presence: presence.presence,
      chat: chat,
      kind: _modelKind,
      peer: presence.peerOf(chat),
      saved: widget.kind == ChatKind.savedMessages,
      // A direct chat whose peer is not known yet says nothing rather
      // than a guess.
      fallback: switch (widget.kind) {
        ChatKind.privateChat => null,
        _ => _headerSubtitle,
      },
      connection: widget.dependencies.connection.status,
      motion: AppPlatformPolicy.current().statusLineMotion,
      style: style,
    );
  }

  /// The rows of the header's more-options menu.
  List<ChromeMenuEntry> _headerMenu() {
    final tools = _debugTools();
    final dependencies = widget.dependencies;
    return [
      if (tools.isNotEmpty)
        ChromeMenuEntry.action(
          id: 'debug',
          icon: const Icon(Icons.bug_report_outlined),
          label: 'Debug tools',
          onSelected: () => unawaited(_openDebugTools()),
        ),
      ChromeMenuEntry.action(
        id: 'settings',
        icon: const ChromeIcon(ChromeIconId.settings),
        label: 'Settings',
        onSelected: () => unawaited(
          Navigator.of(context).push(
            SettingsPage.route(
              lastSeen: dependencies.lastSeen,
              largeEmoji: dependencies.largeEmoji,
              quickReaction: dependencies.quickReaction,
              messageCorners: dependencies.messageCorners,
              clipboard: dependencies.clipboard,
              journal: dependencies.journal,
            ),
          ),
        ),
      ),
    ];
  }

  /// Opens the chat's debug tools; a tool opens once the sheet has gone.
  Future<void> _openDebugTools() =>
      ChatDebugSheet.show(context, tools: _debugTools());

  /// The tools of this chat's debug sheet: those its build has.
  List<ChatDebugTool> _debugTools() {
    final dependencies = widget.dependencies;
    return [
      if (kDebugMode && _outboxChat != null)
        ChatDebugTool(
          id: ChatDebugToolId.fakeServer,
          icon: Icons.dns_outlined,
          title: 'Fake server',
          description:
              "Script the server's next answer in this chat: a peer's "
              'message, a conflict, a reject or denial, a failed edit or '
              'delete.',
          open: () => DemoServerScriptSheet.show(
            context,
            server: dependencies.outbox.server,
            chatId: widget.chatId,
          ),
        ),
      if ((kDebugMode && _outboxChat != null, dependencies.debugActions) case (
        true,
        final actions?,
      ))
        ChatDebugTool(
          id: ChatDebugToolId.outbox,
          icon: Icons.outbox_outlined,
          title: 'Outbox',
          description:
              "The chat's outgoing messages, their jobs and logs; fail or "
              'slow the upload transport.',
          open: () => Navigator.of(context).push(
            OutboxDebugPanel.route(
              outbox: dependencies.outbox,
              chatId: widget.chatId,
              actions: actions,
              journal: dependencies.journal,
              transport: dependencies.uploadTransport,
              accountSync: dependencies.accountSync,
            ),
          ),
        ),
      if (dependencies.demoPresence case final presence?)
        ChatDebugTool(
          id: ChatDebugToolId.presence,
          icon: Icons.person_pin_circle_outlined,
          title: 'Presence',
          description:
              'Peers type, upload, choose stickers, come online and leave; '
              "the user's own heartbeat and actions as the server heard them.",
          open: () => PresenceDebugSheet.show(
            context,
            presence: presence,
            chatId: widget.chatId,
          ),
        ),
      if (kDebugMode && _outboxChat != null)
        ChatDebugTool(
          id: ChatDebugToolId.reaction,
          icon: Icons.favorite_border,
          title: 'Reactions',
          description:
              'Peers react to the last messages, by hand or on their own; '
              'the server refuses your next reaction; what the chat allows.',
          open: () => ReactionDebugSheet.show(
            context,
            rights: _rights,
            order: _bodies.reactionSet.order,
            peers: _reactionPeers(),
            onRefuseNext: () => dependencies.outbox.server.script(
              widget.chatId,
              DemoServerScript.rejectReaction,
            ),
          ),
        ),
      if (kDebugMode)
        ChatDebugTool(
          id: ChatDebugToolId.chatRights,
          icon: Icons.admin_panel_settings_outlined,
          title: 'Chat rights',
          description:
              'Switch what you may do here: member, read only, banned, '
              'slow mode.',
          open: () =>
              CapabilitiesSwitcherSheet.show(context, switcher: _switcher),
        ),
      if ((dependencies.notifications, dependencies.accountSync?.log) case (
        final notifications?,
        final log?,
      ))
        ChatDebugTool(
          id: ChatDebugToolId.notifications,
          icon: Icons.notifications_none_outlined,
          title: 'Notifications',
          description:
              'A peer writes in 5 s, a read or delete on another device, a '
              'mute elsewhere, a mention in a muted chat, a simulated push; '
              'the notices on show.',
          open: () => NotificationsDebugSheet.show(
            context,
            notifications: notifications,
            log: log,
            server: dependencies.outbox.server,
            chatId: widget.chatId,
          ),
        ),
      if (dependencies.saveDebug case final saveDebug?)
        ChatDebugTool(
          id: ChatDebugToolId.saves,
          icon: Icons.save_alt_outlined,
          title: 'Saves',
          description:
              'Saves to the device: their jobs, permission and failures.',
          open: () => Navigator.of(
            context,
          ).push(SaveDebugPanel.route(actions: saveDebug)),
        ),
    ];
  }

  void _onSearchStateChanged(
    BuildContext context,
    ChatSearchController controller,
    ChatSearchState previous,
    ChatSearchState current,
  ) {
    final prevPopulated = previous.mapOrNull(populated: (s) => s);
    final nextPopulated = current.mapOrNull(populated: (s) => s);
    if (nextPopulated == null) return;
    // Index-only commits from [_onSearchStep] keep the same hits list.
    // Re-animating here would double-fire after every accepted step.
    if (prevPopulated != null &&
        identical(prevPopulated.hits, nextPopulated.hits)) {
      return;
    }
    unawaited(
      _controller.animateTo(
        nextPopulated.hits[nextPopulated.index],
        highlight: true,
        alignment: 0.5,
        loadPolicy: AnimateToLoadPolicy.immediate,
        busyPolicy: AnimateToBusyPolicy.ignore,
      ),
    );
  }

  /// Search up/down: one step per in-flight animate under ignore.
  ///
  /// Commit the hit index only when the viewport can accept the navigation.
  /// Advancing first (old [ChatSearchController.goOlder]) races selection
  /// ahead of [AnimateToBusyPolicy.ignore] drops and kills bound-gated FABs.
  void _onSearchStep({required bool towardOlder}) {
    final search = _search;
    if (search == null) return;
    if (_controller.isAnimating) return;
    final step = towardOlder ? search.peekOlder() : search.peekNewer();
    if (step == null) return;
    search.selectIndex(step.index);
    unawaited(
      _controller.animateTo(
        step.id,
        highlight: true,
        alignment: 0.5,
        loadPolicy: AnimateToLoadPolicy.immediate,
        busyPolicy: AnimateToBusyPolicy.ignore,
      ),
    );
  }
}

/// Search up/down + page-down chrome driven by [ChatSearchController].
class _ChatSideControlsHost extends StatelessWidget {
  const _ChatSideControlsHost({
    required this.pageDownChromeVisible,
    required this.bottomInset,
    required this.pageDown,
    required this.onSearchStep,
    required this.previewing,
    this.unreadReactions,
    this.serverUnread,
  });

  final ValueListenable<bool> pageDownChromeVisible;
  final ValueListenable<double> bottomInset;
  final Widget pageDown;
  final void Function({required bool towardOlder}) onSearchStep;

  /// Hides the unread reactions: a preview reads nothing.
  final ValueListenable<bool> previewing;

  /// The chat's unread reactions; null for a chat without a count.
  final UnreadReactionsController? unreadReactions;

  /// The page-down's count.
  final ValueListenable<int?>? serverUnread;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([unreadReactions, serverUnread, previewing]),
    builder: (context, _) => _bar(context),
  );

  Widget _bar(BuildContext context) {
    final search = context.controllerOf<ChatSearchController>();
    return ValueListenableBuilder(
      valueListenable: search.select(
        (s) => (
          searching: s.maybeMap(closed: (_) => false, orElse: () => true),
          hitCount: s.maybeMap(
            populated: (p) => p.hits.length,
            orElse: () => 0,
          ),
          index: s.maybeMap(populated: (p) => p.index, orElse: () => 0),
        ),
        (prev, next) => prev != next,
      ),
      builder: (context, slice, _) => ValueListenableBuilder<bool>(
        valueListenable: pageDownChromeVisible,
        builder: (context, pageDownVisible, _) => ChatSideControlsBar(
          searching: slice.searching,
          pageDownHasBadge: (serverUnread?.value ?? 0) > 0,
          reactionsVisible:
              !previewing.value && (unreadReactions?.state.data.count ?? 0) > 0,
          reactions: switch (unreadReactions) {
            final reactions? => UnreadReactionsControl(
              controller: reactions,
              badgeColor: ChatSideControlCounter.background,
              badgeTextColor: ChatSideControlCounter.foreground,
              iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            null => null,
          },
          pageDownVisible: pageDownVisible,
          bottomInset: bottomInset,
          onSearchUp: () => onSearchStep(towardOlder: true),
          onSearchDown: () => onSearchStep(towardOlder: false),
          searchHitCount: slice.hitCount,
          searchUpEnabled: slice.index > 0,
          searchDownEnabled:
              slice.hitCount > 0 && slice.index < slice.hitCount - 1,
          // In a preview the page-down keeps its taps: a press on it
          // scrolls the chat, it does not open the chat fully.
          pageDown: PeekKeepsTap(child: pageDown),
        ),
      ),
    );
  }
}

/// The copy shortcut ([CopySelectionTextIntent]) over the chat: it copies
/// what is selected, the messages or the text range, through the same path as
/// the selection bar's Copy.
///
/// Disabled with nothing selected, so a focused field's own copy (or the
/// platform's) is left alone, and for a cut, which copies nothing out of a
/// chat.
class _CopySelectedAction extends Action<CopySelectionTextIntent> {
  _CopySelectedAction({required this.selection, required this.onCopy});

  final ChatSelectionController selection;
  final VoidCallback onCopy;

  @override
  bool isEnabled(CopySelectionTextIntent intent) =>
      !intent.collapseSelection &&
      (selection.isSelectionMode || selection.isTextSelectionActive);

  @override
  Object? invoke(CopySelectionTextIntent intent) {
    onCopy();
    return null;
  }
}

/// A slot of the chat region's stack that shows nothing (a preview's
/// composer and fade): positioned, so the stack keeps sizing to its box.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) =>
      const Positioned(left: 0, top: 0, child: SizedBox.shrink());
}
