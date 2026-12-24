import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart'
    show AttachDropTargets, AttachSheetPolicy;
import 'package:bulletins/bulletins.dart'
    show
        Bulletin,
        BulletinAction,
        BulletinLeading,
        BulletinScope,
        BulletinSurface,
        BulletinSurfaces;
import 'package:chat_outbox/chat_outbox.dart'
    show OutgoingStatus, OutgoingStatus$Failed;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ArchivePullPolicy,
        ChatDeliveryMark,
        ChatFilterCounter,
        ChatListActionPolicy,
        ChatListActions,
        ChatListArchiveRow,
        ChatListBackStep,
        ChatListCommandResult$Done,
        ChatListCommandResult$FilterChatLimit,
        ChatListCommandResult$FilterLimit,
        ChatListCommandResult$PinLimit,
        ChatListCommands,
        ChatListController,
        ChatListFilterTabsEditing,
        ChatListLocalChanges,
        ChatListPages,
        ChatListScope,
        ChatListScope$Filter,
        ChatListScope$Folder,
        ChatListSwipePolicy,
        ChatListSwipeState,
        ChatSwipeActionOf,
        ChatSwipeForm,
        OptimisticChatListCommands,
        SyncChatListDataSource;
import 'package:chat_scroll_view_example/src/common/models/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_attach.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_drop_zones.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_dropped_files.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_drop_bulletins.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/chat_page_route.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/archive_hidden_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/archive_hint_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/chat_filter_writer.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/chat_list_action_log.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/swipe_action_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/view/chat_folders_page.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/widgets/chat_list_header.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/widgets/chat_list_tile.dart';
import 'package:chat_scroll_view_example/src/features/contacts/data/contact_writer.dart';
import 'package:chat_scroll_view_example/src/features/contacts/view/contacts_page.dart';
import 'package:chat_scroll_view_example/src/features/notifications/chat_open_requests.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notification_access.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notification_suggestion.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        ChatDeleteDialog,
        ChatDeletePrompt,
        ChatIdentityScope,
        ChatListArchiveHelp,
        ChatListFilterEmpty,
        ChatListFilterPager,
        ChatListFilterTabActions,
        ChatListFilterTabs,
        ChatListPresence,
        ChatListPreview,
        ChatListView,
        ChatPreviewAction,
        ChatPreviewMenu,
        ChatMuteChoices,
        ConnectionStatusLine,
        HeldOpen;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart'
    show
        CachedChatId,
        ChatFilter,
        ChatFilterId,
        ChatFilters,
        ChatFolder,
        ChatList,
        ChatMute,
        ChatSummary,
        ChatTopMessage,
        ConnectionStatus;
import 'package:content_model/content_model.dart' as model show ChatKind;
import 'package:flutter/foundation.dart'
    show TargetPlatform, ValueListenable, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:mpx_library/mpx_library.dart'
    show DropRefusal, DropSource, PlatformIntake;
import 'package:swipe_pager/swipe_pager.dart' show SwipePagerController;

/// The page a chat is opened from: a list of chats, each pushing [chat] with
/// a [ChatPageRoute].
///
/// With account sync ([chatList]) the rows are the chat list's own skin
/// (`ChatListView` over a `SyncChatListDataSource` and a
/// `ChatListController`): the chats the sync keeps,
/// in their order, with their counters, drafts, pinned marks and the marks
/// of the user's own top message (the outbox's clock or failed mark while
/// it holds an unsent message of the chat, [unsentStatusOf]; else sent or
/// read by the others' read mark). A row opens the demo entry of its chat
/// (its kind and rights), or, for a chat the demo has no entry of (a
/// backend's), an entry made from its summary. Without account sync the
/// rows are the demo [entries] as they are.
///
/// Every row opens the same demo chat as its entry's [ChatListEntry.kind]
/// (private, saved messages, group, channel), which weighs what its media
/// download by themselves and the marks of the user's messages
/// follow, and with its entry's [ChatListEntry.rights] (a channel is
/// read only; one group bans some sends, another is in slow mode); the list
/// exists so that a chat opens
/// the way it does in a product, slid in over a page that keeps painting,
/// with the wallpaper and glass scopes above the navigator.
///
/// A chat opens held ([HeldOpen]): it is built at the tap and slides in
/// with its first rows, and taps while one opens open nothing more.
///
/// A long press selects chats; the header then shows how many, a close and
/// the chat list's commands on them ([ChatListCommands] over [actionLog],
/// the outbox's action log, which the account's log carries to every
/// device): pin or unpin (refused past the pin limit, with a notice), mute
/// or unmute (one chat asks how long), delete (the question per kind of
/// chat, then an Undo notice; sent when the notice goes), and under more
/// options archive or unarchive (with Undo) and mark read or unread. Each
/// shows in the list at once, before the server has it. A tap on the title
/// scrolls the list to the top; opening a chat marked unread takes the mark
/// off.
///
/// A long press on a row's avatar shows the chat in a card over the list
/// ([ChatListPreview], one at a time through [peeks]): the chat as it
/// opens, read only and marking nothing read, the menu under it (read or
/// unread, pin, mute, delete; archive too on iOS). A row closes the card
/// and then does its command, with its notice on the list; a tap on the
/// card opens the same chat fully, as it is.
///
/// The archive row heads the list while the archive has chats; a tap opens
/// the archive as a page of its own (this screen over [ChatFolder.archive]:
/// a back, the archive's title, no archive row, the same commands, preview
/// and selection), which closes once an unarchive empties it, the Undo then
/// on this list. A long press on the row offers "mark all as read" and
/// "hide above the list" / "pin in the list"; the choice is kept on the
/// device ([archiveHidden]) and noticed on the list. Hidden, the archive
/// comes back with a pull on Android and iOS (and on the web on a touch
/// device at a compact width); on desktop and the web otherwise it moves to
/// the header's menu.
///
/// A row swipes aside from its end edge to run the list's one swipe action,
/// the user's choice kept on the device ([swipeAction], the settings' "Swipe
/// left in chat list"): archive (unarchive on the archive page) with an
/// Undo, pin or unpin (refused past the pin limit, with a notice), read or
/// unread, mute for good or unmute (with a notice), or delete (the delete's
/// question, then an Undo). The archive row's own swipe hides it or pins it
/// back. The first archive on the device ([archiveHint]) shows a notice
/// without Undo that tells how the archive row hides instead, and the
/// archive page, the first time it opens on a non-empty archive, its help
/// sheet ([ChatListArchiveHelp]).
///
/// Files dragged over a row light it up; held there they open the chat, and
/// let go they open it with its confirm box ([AttachDropTargets]). A chat the
/// user may not send files to stays dark and says so when they are let go.
///
/// With the user's folders (chat filters), the main page pages between
/// "All chats" and each folder ([ChatListPages] under a
/// [ChatListFilterPager]), with the folder tabs over the list
/// ([ChatListFilterTabs]): each folder its own list and offset, a back on
/// a folder goes to "All chats", a swipe pages where the swipe action
/// gives the drag to the pager (change folder anywhere, archive in a
/// folder). A tab's menu edits the folder (its name) or the folders (the
/// settings' folders page), mutes or reads all its chats, deletes it after
/// a question, or starts the tabs' edit mode, ended by "Done" in the
/// header or a back, which sends a changed order. The selection's "more"
/// adds the chats to a folder. An empty folder says so.
class ChatListScreen extends StatefulWidget {
  /// Lists [entries]; a tap pushes [chat].
  const ChatListScreen({
    required this.chat,
    this.entries = demoEntries,
    this.connection,
    this.settings,
    this.chatList,
    this.unsentStatusOf,
    this.unsentTops,
    this.unsentWasSent,
    this.unsentChanges,
    this.actionLog,
    this.localChanges,
    this.peeks,
    this.presence,
    this.archiveHidden,
    this.archiveHint,
    this.swipeAction,
    this.archivedEntries = archivedDemoEntries,
    this.folder = ChatFolder.main,
    this.filterWriter,
    this.contacts,
    this.opens,
    this.notificationSuggestion,
    this.dropSource,
    this.attachPolicy,
    super.key,
  });

  /// Where files dragged over the rows come from; null for the platform's.
  final DropSource? dropSource;

  /// Whether the rows take dragged files, and when one opens
  /// ([AttachSheetPolicy.dropTargets]); null for the platform's.
  final AttachSheetPolicy? attachPolicy;

  /// Chats to open from outside the list (a tapped notification, the
  /// in-app banner): each opens as its row does, over the list.
  final ChatOpenRequests? opens;

  /// The notification permission a suggestion row at the list's foot asks
  /// for from a click (the web); null shows no row.
  final NotificationAccessPort? notificationSuggestion;

  /// Where the user's contacts are added and removed; null leaves the
  /// contacts page out.
  final ContactWriter? contacts;

  /// Key of the header's "Done", which ends the tabs' edit mode.
  static const ValueKey<String> doneKey = ValueKey<String>(
    'chat-list-tabs-done',
  );

  /// Where the user's chat filters (folder tabs) are written; null keeps
  /// the filter commands off.
  final ChatFilterWriter? filterWriter;

  /// Whether the archive's one-time hints were shown on this device (the
  /// first archive's notice, the archive page's help sheet); null shows the
  /// notice on this screen's first archive and never the sheet.
  final ArchiveHintSetting? archiveHint;

  /// The user's one swipe action, kept on the device; null takes the
  /// platform's default for this screen's life.
  final SwipeActionSetting? swipeAction;

  /// The demo's archived rows: what a row of an archived chat opens.
  final List<ChatListEntry> archivedEntries;

  /// Whether the user hid the archive row, kept on the device; null keeps
  /// it pinned for this screen's life.
  final ArchiveHiddenSetting? archiveHidden;

  /// The folder the page lists: the main list, or the archive as its own
  /// page.
  final ChatFolder folder;

  /// Key of the header's menu button, shown while a hidden archive is in
  /// it (desktop and the web).
  static const ValueKey<String> headerMenuKey = ValueKey<String>(
    'chat-list-header-menu',
  );

  /// Key of the archive page's back button.
  static const ValueKey<String> archiveBackKey = ValueKey<String>(
    'chat-list-archive-back',
  );

  /// Who types in each chat and whether a direct chat's user is online,
  /// for the rows on screen; null shows neither.
  final ChatListPresence? presence;

  /// The user's changes to [chatList] the server has not confirmed, shared
  /// with the chats it opens (each puts the reads it makes); null keeps
  /// the list's own.
  final ChatListLocalChanges? localChanges;

  /// The app's peeks (one at a time, the one blur setting); null gives the
  /// list its own.
  final PeekController? peeks;

  /// Where the chat list's commands go (the outbox's action log); null
  /// shows no command on the selection.
  final ChatListActionLog? actionLog;

  /// Key of the selection's count.
  static const ValueKey<String> selectedCountKey = ValueKey<String>(
    'chat-list-selected-count',
  );

  /// Key of the selection's action [id] (`pin`, `mute`, `delete`, `more`).
  static ValueKey<String> actionKey(String id) =>
      ValueKey<String>('chat-list-action-$id');

  /// The chats as account sync keeps them; null shows the [entries] as
  /// they are.
  final ChatList? chatList;

  /// The status of an unsent message the outbox holds for a chat (by its
  /// id), for the mark of the chat's own top message; null for none.
  final OutgoingStatus? Function(String chatId)? unsentStatusOf;

  /// The newest message of each chat still on its way or failed (by chat
  /// id), shown as the chat's top message until the server has it; null
  /// for none.
  final Map<String, ChatTopMessage> Function()? unsentTops;

  /// Whether the last message of a chat (by its id) that stopped being
  /// unsent was sent (false: cancelled).
  final bool Function(String chatId)? unsentWasSent;

  /// Notifies when [unsentStatusOf] or [unsentTops] may answer otherwise.
  final Listenable? unsentChanges;

  /// Key of the settings button, for a test to tap.
  static const ValueKey<String> settingsKey = ValueKey<String>(
    'chat-list-settings',
  );

  /// Key of the search field in the band under the bar.
  static const ValueKey<String> searchFieldKey = ValueKey<String>(
    'chat-list-search-field',
  );

  /// Key of the bar's search cell, shown once the field has collapsed.
  static const ValueKey<String> searchKey = ValueKey<String>(
    'chat-list-search',
  );

  /// Key of the shadow under the header.
  static const ValueKey<String> shadowKey = ValueKey<String>(
    'chat-list-header-shadow',
  );

  /// The connection status the title gives way to while the app is not
  /// online; the title stays without one.
  final ValueListenable<ConnectionStatus>? connection;

  /// Makes the settings page the header's settings button opens, with the
  /// pages it links to ([ChatListSettingsLinks]); no button when null.
  final Route<void> Function(ChatListSettingsLinks links)? settings;

  /// Builds the chat a row opens, for the row's entry.
  final Widget Function(BuildContext context, ChatListEntry entry) chat;

  /// The rows.
  final List<ChatListEntry> entries;

  /// Key of the row at [index], for a test to tap.
  static ValueKey<String> tileKey(int index) =>
      ValueKey<String>('chat-list-tile-$index');

  /// Whether [chat] is the user's own saved chat: the demo's entry of that
  /// kind. The app tells every surface once ([ChatIdentityScope]).
  static bool isSavedChat(CachedChatId chat) => demoEntries.any(
    (entry) => entry.kind == ChatKind.savedMessages && entry.id == chat.value,
  );

  /// The rows the demo shows.
  static const List<ChatListEntry> demoEntries = [
    ChatListEntry(
      id: 'design-review',
      title: 'Design review',
      preview: 'The wallpaper moves on send now',
      time: '14:02',
    ),
    ChatListEntry(
      id: 'ada',
      title: 'Ada',
      preview: 'Sent a sticker',
      time: '13:47',
      kind: ChatKind.privateChat,
    ),
    ChatListEntry(
      id: 'saved',
      title: 'Saved Messages',
      preview: 'Notes to self',
      time: '13:31',
      kind: ChatKind.savedMessages,
    ),
    ChatListEntry(
      id: 'moderated',
      title: 'Moderated group',
      preview: 'Photos and stickers are off for you',
      time: '13:20',
      rights: DemoChatRights.banned,
    ),
    ChatListEntry(
      id: 'slow-lane',
      title: 'Slow lane',
      preview: 'One message every 30 seconds',
      time: '12:41',
      rights: DemoChatRights.slowMode,
    ),
    ChatListEntry(
      id: 'release-train',
      title: 'Release train',
      preview: 'Profile build is up on the device',
      time: '12:10',
      kind: ChatKind.channel,
    ),
    ChatListEntry(
      id: 'grace',
      title: 'Grace',
      preview: 'See you tomorrow',
      time: 'Yesterday',
      kind: ChatKind.privateChat,
    ),
    ChatListEntry(
      id: 'perf-notes',
      title: 'Perf notes',
      preview: 'p99 raster under budget on open',
      time: 'Mon',
      kind: ChatKind.channel,
    ),
    ChatListEntry(
      id: 'helper-bot',
      title: 'Helper Bot',
      preview: 'Send /help to see what I can do',
      time: 'Sun',
      kind: ChatKind.privateChat,
    ),
  ];

  /// The demo chats whose other user is a contact (the saved chat counts
  /// as one), for the chat filters' kinds.
  static const Set<String> demoContacts = {'ada', 'saved'};

  /// The demo chats whose other user is a bot.
  static const Set<String> demoBots = {'helper-bot'};

  /// The demo's chats that start in the archive (with account sync), older
  /// than [demoEntries]; [archivedUnreadDemoEntry] starts marked unread.
  static const List<ChatListEntry> archivedDemoEntries = [
    ChatListEntry(
      id: 'weekly-digest',
      title: 'Weekly digest',
      preview: 'Issue 42: scroll physics, from fling to settle',
      time: 'Sun',
      kind: ChatKind.channel,
    ),
    ChatListEntry(
      id: 'old-project',
      title: 'Old project',
      preview: 'Wrapping up, thanks everyone',
      time: 'Sat',
    ),
    ChatListEntry(
      id: 'linus',
      title: 'Linus',
      preview: 'Talk next week',
      time: 'Fri',
      kind: ChatKind.privateChat,
    ),
  ];

  /// The id of the archived demo chat that starts unread.
  static const String archivedUnreadDemoEntry = 'weekly-digest';

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen>
    with TickerProviderStateMixin {
  /// The chats this list opens, one at a time.
  final HeldOpen _opens = HeldOpen();

  /// One page from the header at a time.
  final HeaderTapGuard _guard = HeaderTapGuard();

  /// The header's band, shadow, selection and edit mode over time.
  late final ChatListHeaderMotion _header = ChatListHeaderMotion(vsync: this);

  /// How far each page's rows are scrolled past its top: the band follows
  /// the page shown.
  final Map<ChatListScope, double> _scrolledOf = {};

  /// The chat list's data and its pages, a controller each, with account
  /// sync: "All chats" and each folder on the main page, the archive alone
  /// on its own.
  SyncChatListDataSource? _data;
  ChatListPages? _pages;

  /// The controller of the page shown.
  ChatListController? get _controller => _pages?.controller;

  /// The pager between the folders, and the tabs' edit mode.
  final SwipePagerController _pager = SwipePagerController();
  final ChatListFilterTabsEditing _editing = ChatListFilterTabsEditing();

  /// The user's changes shown before the server has them: the account's
  /// (an open chat's reads among them), else the list's own.
  late final ChatListLocalChanges _local =
      widget.localChanges ?? (_ownLocal = ChatListLocalChanges());
  ChatListLocalChanges? _ownLocal;

  /// The commands on whole chats; null without an action log.
  ChatListCommands? _commands;
  void Function()? _stopSettling;

  /// A command asking its question (a delete, a mute's duration): the
  /// selection's actions do nothing more until it is answered.
  bool _asking = false;

  /// The list's own peeks when the app gives none.
  PeekController? _ownPeeks;

  /// The chat preview from a row's avatar; with account sync only.
  ChatListPreview? _preview;

  /// Whether this page is the archive's.
  bool get _isArchive => widget.folder == ChatFolder.archive;

  /// The archive row's state as last heard, for its notices.
  ChatListArchiveRow _archiveRow = ChatListArchiveRow.pinned;

  /// The chats an unarchive on this archive page took out, closing it
  /// once the archive is empty.
  Set<CachedChatId>? _closeWhenEmpty;

  /// Under the list's notices: where a notice the screen raises by itself
  /// (the archive hidden or pinned) shows.
  final GlobalKey _surfaceKey = GlobalKey();
  void Function()? _stopOpens;

  @override
  void initState() {
    super.initState();
    if (widget.chatList case final list?) {
      final data = _data = SyncChatListDataSource(list, local: _local)
        ..addChatsListener(_onChats);
      _archiveRow = (widget.archiveHidden?.hidden.value ?? false)
          ? ChatListArchiveRow.hidden
          : ChatListArchiveRow.pinned;
      _pages =
          ChatListPages(
              create: _newController,
              first: _isArchive ? ChatListScope.archive : ChatListScope.main,
              filters: data.filters,
            )
            ..addCurrentListener(_onPage)
            ..addScopesListener(_onPages);
      data.addFiltersListener(_onFilters);
      _editing.addEditListener(_onEdit);
      if (widget.actionLog case final log?) {
        _commands = OptimisticChatListCommands(
          data: data,
          local: _local,
          write: log.write,
          writePinnedOrder: log.writePinnedOrder,
          writeFilter: switch (widget.filterWriter) {
            final writer? => ChatFilterWriter.settling(writer, _local),
            null => null,
          },
          policy: _policy,
        );
        // The archive page shares the main list's local changes, which the
        // main list under it settles; following them twice would settle
        // each answer twice.
        if (!_isArchive) _stopSettling = log.follow(_local);
      }
      _preview = ChatListPreview(
        peeks: widget.peeks ?? (_ownPeeks = PeekController()),
        menu: defaultTargetPlatform == TargetPlatform.iOS
            ? ChatPreviewMenu.$IOS
            : ChatPreviewMenu.$Android,
        chat: (context, summary) => widget.chat(context, _entryOf(summary)),
        onAction: _onPreviewAction,
        onExpand: (summary, screen) async {
          _commands?.clearUnreadMark(summary.chat);
          await Navigator.of(
            context,
          ).push(ChatPageRoute<void>.expanded(builder: (_) => screen));
        },
      );
      widget.swipeAction?.action.addListener(_onSwipeAction);
      unawaited(data.load());
      widget.unsentChanges?.addListener(_syncOutgoing);
      _syncOutgoing();
    }
    _stopOpens = widget.opens?.listen(_openRequested);
  }

  // A chat a notification opens: over the list, whatever was over it
  // closed first, so back returns to the list.
  void _openRequested(CachedChatId chat) {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    final summary = widget.chatList?.value.firstWhereOrNull(
      (summary) => summary.chat == chat,
    );
    final entry = switch (summary) {
      final summary? => _entryOf(summary),
      null => widget.entries.firstWhereOrNull(
        (entry) => entry.id == chat.value,
      ),
    };
    if (entry == null) return;
    if (summary != null) _commands?.clearUnreadMark(summary.chat);
    unawaited(_open(entry));
  }

  bool _helpAsked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isArchive && !_helpAsked) {
      _helpAsked = true;
      _helpOnceShown();
    }
  }

  // The archive page, once fully shown the first time on the device over a
  // non-empty archive: the help sheet says what the archive is.
  void _helpOnceShown() {
    final animation = ModalRoute.of(context)?.animation;
    void show() {
      final hint = widget.archiveHint;
      final data = _data;
      if (!mounted || hint == null || hint.helpShown || data == null) return;
      if (data.chatsIn(ChatFolder.archive).isEmpty) return;
      unawaited(hint.markHelpShown());
      unawaited(ChatListArchiveHelp.show(context));
    }

    if (animation == null || animation.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => show());
      return;
    }
    void onStatus(AnimationStatus status) {
      if (status != AnimationStatus.completed) return;
      animation.removeStatusListener(onStatus);
      show();
    }

    animation.addStatusListener(onStatus);
  }

  /// The chats whose message on its way shows as their top message.
  final Set<String> _outgoing = {};

  // Each chat's newest message on its way shown in its row's top message's
  // place; one that left is settled (sent: until the server's copy shows)
  // or withdrawn (cancelled: at once).
  void _syncOutgoing() {
    final tops = widget.unsentTops?.call() ?? const {};
    for (final MapEntry(key: chat, value: top) in tops.entries) {
      _local.putOutgoing(CachedChatId(chat), top);
    }
    for (final chat in _outgoing.difference(tops.keys.toSet())) {
      if (widget.unsentWasSent?.call(chat) ?? false) {
        _local.settleOutgoing(CachedChatId(chat));
      } else {
        _local.withdrawOutgoing(CachedChatId(chat));
      }
    }
    _outgoing
      ..clear()
      ..addAll(tops.keys);
  }

  /// The account's rules: the saved chat is the one the app names
  /// ([ChatIdentityScope], from [isSavedChat]).
  late final ChatListActionPolicy _policy = ChatListActionPolicy(
    isSaved: (summary) => ChatIdentityScope.isSavedIn(context, summary.chat),
  );

  void _onSelection(Set<CachedChatId> _) {
    _header.selecting = _controller?.selecting ?? false;
    setState(() {});
  }

  // A page's rows scrolled: the band follows the page shown.
  void _onScrolled(ChatListScope scope, double scrolled) {
    _scrolledOf[scope] = scrolled;
    if (scope == _pages?.current) _header.scrolled(scrolled);
  }

  // A page's controller: every page opens, swipes and reorders alike, for
  // its own scope; only the main list has the archive row.
  ChatListController _newController(ChatListScope scope) {
    final main = scope == ChatListScope.main;
    final controller = ChatListController(
      scope: scope,
      archiveHidden: main && _archiveRow.isHidden,
      swipeAction: widget.swipeAction?.action.value,
      onSwipe: _onSwipe,
      onOpen: (summary) {
        // Opened, a chat marked unread is not any more.
        _commands?.clearUnreadMark(summary.chat);
        return _open(_entryOf(summary));
      },
      onOpenArchive: main ? _openArchive : null,
      onReorderPinned: (order) => _commands?.reorderPinned(order, scope: scope),
    )..addSelectionListener(_onSelection);
    if (main) controller.addArchiveListener(_onArchiveRow);
    return controller;
  }

  // The folders changed: their pages follow (the tabs show or hide).
  void _onFilters(ChatFilters filters) {
    _pages?.showFilters(filters);
    if (mounted) setState(() {});
  }

  void _onPage(ChatListScope scope) {
    _header
      ..scrolled(_scrolledOf[scope] ?? 0)
      ..selecting = _controller?.selecting ?? false;
    if (mounted) setState(() {});
  }

  void _onPages(List<ChatListScope> _) {
    if (mounted) setState(() {});
  }

  void _onEdit(Object? _) {
    _header.editing = _editing.editing;
    if (mounted) setState(() {});
  }

  // Ends the tabs' edit mode; a changed order goes to the server.
  void _endEditing() {
    if (_editing.finish() case final order?) {
      _commands?.reorderFilters(order);
    }
  }

  // The system's back: the edit mode ends first, then a folder goes back to
  // "All chats"; a selection is the list's own.
  void _onBack() {
    if (_editing.editing) {
      _endEditing();
      return;
    }
    final pages = _pages;
    if (pages == null || pages.controller.selecting) return;
    pages.back();
  }

  bool get _canPop =>
      !_editing.editing &&
      (_pages?.backStep ?? ChatListBackStep.leave) != ChatListBackStep.allChats;

  // The chats changed: the header's archive entry follows them, and an
  // archive page emptied by the user's unarchive closes.
  void _onChats(List<ChatSummary> _) {
    if (!mounted) return;
    if (_closeIfEmptied()) return;
    setState(() {});
  }

  // Closes the archive page once the user's unarchive left it empty,
  // handing the unarchived chats to the list below for its Undo.
  bool _closeIfEmptied() {
    final unarchived = _closeWhenEmpty;
    final data = _data;
    if (unarchived == null ||
        data == null ||
        data.chatsIn(ChatFolder.archive).isNotEmpty) {
      return false;
    }
    _closeWhenEmpty = null;
    // This page, once: a close already under way leaves it inactive.
    final page = ModalRoute.of(context);
    if (page == null || !page.isActive) return true;
    if (page.isCurrent) {
      Navigator.of(context).pop(unarchived);
    } else {
      Navigator.of(context).removeRoute(page, unarchived);
    }
    return true;
  }

  // Opens the archive as a page of its own over the same chats and
  // commands; an unarchive that emptied it shows its Undo here.
  Future<void> _openArchive() async {
    final unarchived = await Navigator.of(context).push(
      ChatPageRoute<Set<CachedChatId>>(
        settings: const RouteSettings(name: 'archive'),
        builder: (context) => ChatListScreen(
          folder: ChatFolder.archive,
          chat: widget.chat,
          entries: widget.entries,
          archivedEntries: widget.archivedEntries,
          archiveHint: widget.archiveHint,
          swipeAction: widget.swipeAction,
          connection: widget.connection,
          chatList: widget.chatList,
          unsentStatusOf: widget.unsentStatusOf,
          unsentTops: widget.unsentTops,
          unsentWasSent: widget.unsentWasSent,
          unsentChanges: widget.unsentChanges,
          actionLog: widget.actionLog,
          filterWriter: widget.filterWriter,
          localChanges: _local,
          peeks: widget.peeks ?? _ownPeeks,
          presence: widget.presence,
        ),
      ),
    );
    final commands = _commands;
    final surface = _surfaceKey.currentContext;
    if (unarchived == null || commands == null || surface == null) return;
    if (!mounted || !surface.mounted) return;
    _archiveNotice(surface, commands, unarchived, archive: false);
  }

  // The archive row hidden or pinned (its menu, a pull): kept on the
  // device, and noticed on the list.
  void _onArchiveRow(ChatListArchiveRow row) {
    final was = _archiveRow;
    _archiveRow = row;
    unawaited(widget.archiveHidden?.set(hidden: row.isHidden));
    final surface = _surfaceKey.currentContext;
    if (surface != null) {
      final strings = ChromeStringsScope.chatListOf(surface).archive;
      final bulletins = BulletinScope.of(surface);
      if (was == ChatListArchiveRow.pinned &&
          row == ChatListArchiveRow.hidden) {
        bulletins.show(
          Bulletin(
            title: strings.hidden,
            message: _pullOf(surface).pulls
                ? strings.hiddenHint
                : strings.hiddenInMenu,
            leading: const BulletinLeading.icon(ChromeIconId.archive),
          ),
        );
      } else if (was.isHidden && row == ChatListArchiveRow.pinned) {
        bulletins.show(
          Bulletin(
            message: strings.pinned,
            leading: const BulletinLeading.icon(ChatBulletins.infoIcon),
          ),
        );
      }
    }
    setState(() {});
  }

  // How a hidden archive comes back here: Android's pull, iOS's reveal,
  // none on desktop; the web by its live input and width.
  ArchivePullPolicy _pullOf(BuildContext context) =>
      ArchivePullPolicy.forPlatform(
        defaultTargetPlatform,
        isWeb: kIsWeb,
        touch: ChromeInputClass.of(context).isTouch,
        compact: ChromeWidthClass.of(context).isCompact,
      );

  // The user picked another swipe action: the next touch takes it, and the
  // pager takes the drag or gives it up by it.
  void _onSwipeAction() {
    _pages?.swipeAction = widget.swipeAction?.action.value;
    if (mounted) setState(() {});
  }

  // How rows swipe here: by the platform, on the web by its live input and
  // width (the list's own rule, given to it so the notices agree).
  ChatListSwipePolicy _swipePolicyOf(BuildContext context) =>
      ChatListSwipePolicy.forPlatform(
        defaultTargetPlatform,
        web: kIsWeb,
        compact: ChromeWidthClass.of(context).isCompact,
        touch: ChromeInputClass.of(context).isTouch,
      );

  // A row's committed swipe: its command, with the notice the selection's
  // command gives, on this list. The archive row's own swipe (hide, pin)
  // the controller ran already; its listener notices it.
  void _onSwipe(ChatListSwipeState swipe) {
    final commands = _commands;
    final surface = _surfaceKey.currentContext;
    final summary = switch (swipe.chat) {
      final chat? => _data?.chatOf(chat),
      null => null,
    };
    if (commands == null || surface == null || summary == null || !mounted) {
      return;
    }
    final strings = ChromeStringsScope.chatListOf(surface).actions;
    final bulletins = BulletinScope.of(surface);
    final chats = {summary.chat};
    switch (swipe.offer.form) {
      case ChatSwipeForm.archive || ChatSwipeForm.unarchive:
        _archive(
          surface,
          commands,
          chats,
          archive: swipe.offer.form == ChatSwipeForm.archive,
        );
      case ChatSwipeForm.pin || ChatSwipeForm.unpin:
        final pin = swipe.offer.form == ChatSwipeForm.pin;
        // Only the limit's refusal is noticed: the row shows the pin.
        if (commands.setPinned(chats, pinned: pin)
            case ChatListCommandResult$PinLimit()) {
          bulletins.show(ChatBulletins.notice(strings.pinLimitReached));
        }
      case ChatSwipeForm.read:
        commands.markRead(chats);
      case ChatSwipeForm.unread:
        commands.markUnread(chats);
      case ChatSwipeForm.mute || ChatSwipeForm.unmute:
        // A swipe mutes for good, without asking for how long.
        final mute = swipe.offer.form == ChatSwipeForm.mute;
        commands.setMuted(
          chats,
          mute ? ChatMute.forever : const ChatMute.off(),
        );
        bulletins.show(
          ChatBulletins.notice(
            mute ? strings.notificationsMuted : strings.notificationsUnmuted,
          ),
        );
      case ChatSwipeForm.delete:
        unawaited(_delete(surface, commands, [summary]));
      case ChatSwipeForm.hideArchive || ChatSwipeForm.pinArchive:
        break;
    }
  }

  @override
  void dispose() {
    widget.swipeAction?.action.removeListener(_onSwipeAction);
    _stopOpens?.call();
    widget.unsentChanges?.removeListener(_syncOutgoing);
    _stopSettling?.call();
    _data
      ?..removeChatsListener(_onChats)
      ..removeFiltersListener(_onFilters);
    _ownPeeks?.dispose();
    _editing.dispose();
    _pages?.dispose();
    _pager.dispose();
    _data?.dispose();
    _ownLocal?.dispose();
    _opens.dispose();
    _header.dispose();
    super.dispose();
  }

  Future<void>? _open(ChatListEntry entry, {ChatDroppedFiles? dropped}) =>
      _opens.push(
        Navigator.of(context),
        ChatPageRoute<void>(
          builder: (context) => switch (dropped) {
            final dropped? => ChatDroppedFilesScope(
              files: dropped,
              child: widget.chat(context, entry),
            ),
            null => widget.chat(context, entry),
          },
        ),
      );

  // --- Files dragged over the rows ---

  late final AttachSheetPolicy _attachPolicy =
      widget.attachPolicy ?? AttachSheetPolicy.current();

  // Each list its own: a source tells of the drags over one region.
  final Map<ChatListScope, DropSource?> _dropSources = {};

  // The way for files into each chat a drag opened, while it is open.
  final Map<CachedChatId, ChatDroppedFiles> _dropped = {};

  DropSource? _dropSourceOf(ChatListScope scope) =>
      _attachPolicy.dropTargets.takesDrops
      ? _dropSources[scope] ??=
            widget.dropSource ??
            PlatformIntake.dropSource(directory: ChatAttach.workDirectory)
      : null;

  bool _takesFiles(CachedChatId chat) => switch (_data?.chatOf(chat)) {
    final summary? => ChatDropZones.takesFiles(
      _entryOf(summary).rights.resolve(DateTime.now()),
    ),
    null => false,
  };

  // Opens the chat a drag rests on or was let go on, with the way for its
  // files. Let go where it rested, the drag still tells of the row under the
  // chat it opened: that chat takes the files.
  void _openDropped(CachedChatId chat) {
    final summary = _data?.chatOf(chat);
    if (summary == null || !mounted || _dropped.containsKey(chat)) return;
    final dropped = ChatDroppedFiles();
    final open = _open(_entryOf(summary), dropped: dropped);
    if (open == null) return;
    _commands?.clearUnreadMark(chat);
    _dropped[chat] = dropped;
    unawaited(open.whenComplete(() => _dropped.remove(chat)));
  }

  void _onDropRefused(DropRefusal reason) {
    final notice = ChatDropBulletins.refused(reason, ChatDropStrings.demo);
    // The chat may be open by the time a file turns out unreadable.
    if (BulletinSurfaces.maybeOf(context) case final surfaces?) {
      surfaces.show(notice);
    } else if (_surfaceKey.currentContext case final surface?) {
      BulletinScope.of(surface).show(notice);
    }
  }

  Widget _dropTargets(
    ChatListScope scope,
    ChatListController controller,
    Widget list,
  ) => Builder(
    key: ValueKey<ChatListScope>(scope),
    builder: (context) => AttachDropTargets<CachedChatId>(
      source: _dropSourceOf(scope),
      policy: _attachPolicy,
      targetAt: (position) => switch (context.findRenderObject()) {
        final RenderBox box => controller.chatAt(box.localToGlobal(position)),
        _ => null,
      },
      takes: _takesFiles,
      onLit: controller.lightDropTarget,
      onOpen: _openDropped,
      onRelease: _openDropped,
      onDrop: (files, chat) => _dropped[chat]?.add(files),
      maxFileBytes: DemoChatRights.limits.fileSize,
      onRefused: (reason, _) => _onDropRefused(reason),
      child: list,
    ),
  );

  // The demo entry of [summary]'s chat, or one made from the summary.
  ChatListEntry _entryOf(ChatSummary summary) =>
      [
        ...widget.entries,
        ...widget.archivedEntries,
      ].firstWhereOrNull((entry) => entry.id == summary.chat.value) ??
      ChatListEntry.ofSummary(summary);

  EdgeInsets _padding(BuildContext context, {bool tabs = false}) =>
      EdgeInsets.only(
        top:
            MediaQuery.viewPaddingOf(context).top +
            ChatListHeaderMetrics.barHeightOf(context) +
            ChatListHeaderMetrics.band +
            (tabs ? ChatListHeaderMetrics.tabsRoom : 0),
        bottom: MediaQuery.viewPaddingOf(context).bottom,
      );

  Widget _entries(BuildContext context) =>
      NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) {
            _header.scrolled(notification.metrics.pixels);
          }
          return false;
        },
        child: ListView.builder(
          padding: _padding(context),
          itemCount: widget.entries.length,
          itemBuilder: (context, index) => ChatListTile(
            key: ChatListScreen.tileKey(index),
            entry: widget.entries[index],
            onTap: () => unawaited(_open(widget.entries[index])),
          ),
        ),
      );

  Widget _synced(
    BuildContext context,
    SyncChatListDataSource data,
    ChatListPages pages,
  ) => ListenableBuilder(
    listenable: widget.unsentChanges ?? const _Silent(),
    builder: (context, _) => pages.paged
        ? ChatListFilterPager(
            pages: pages,
            controller: _pager,
            editing: _editing,
            swipePolicy: _swipePolicyOf(context),
            pageBuilder: (context, scope, controller) => _dropTargets(
              scope,
              controller,
              _listOf(context, data, scope, controller, tabs: true),
            ),
          )
        : _dropTargets(
            pages.first,
            pages.controller,
            _listOf(context, data, pages.first, pages.controller),
          ),
  );

  // One page's list: [scope]'s chats under [controller].
  Widget _listOf(
    BuildContext context,
    SyncChatListDataSource data,
    ChatListScope scope,
    ChatListController controller, {
    bool tabs = false,
  }) => ChatListView(
    key: ValueKey<ChatListScope>(scope),
    dataSource: data,
    controller: controller,
    presence: widget.presence,
    padding: _padding(context, tabs: tabs),
    onScrolled: (scrolled) => _onScrolled(scope, scrolled),
    // The search band collapses with the rows: a short list still scrolls
    // it away, and a fling to the top over a hidden archive stops with it
    // collapsed.
    collapseExtent: ChatListHeaderMetrics.band,
    emptyBuilder: switch (scope) {
      ChatListScope$Filter() => (_) => const ChatListFilterEmpty(),
      ChatListScope$Folder() => null,
    },
    preview: _commands == null ? null : _preview,
    actionPolicy: _policy,
    swipePolicy: _swipePolicyOf(context),
    archivePull: _pullOf(context),
    onMarkArchiveRead: switch (_commands) {
      final commands? => commands.markRead,
      null => null,
    },
    deliveryOf: switch (widget.unsentStatusOf) {
      final unsentOf? => (summary) => switch (unsentOf(summary.chat.value)) {
        OutgoingStatus$Failed() => ChatDeliveryMark.failed,
        null => null,
        _ => ChatDeliveryMark.sending,
      },
      null => null,
    },
  );

  @override
  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final data = _data;
    final list = switch ((data, pages)) {
      (final data?, final pages?) => _synced(context, data, pages),
      _ => _entries(context),
    };
    final tabs = switch ((data, pages)) {
      (final data?, final pages?) when !_isArchive => _tabsOf(
        context,
        data,
        pages,
      ),
      _ => null,
    };
    return PopScope<Object?>(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        // The list's own notices (a delete's Undo, a mute), over the list.
        body: BulletinSurface(
          child: ChromeTextRoot(
            key: _surfaceKey,
            child: ListenableBuilder(
              listenable: _header,
              builder: (context, list) => _layers(context, list!, tabs),
              child: list,
            ),
          ),
        ),
      ),
    );
  }

  // The list under the header's parts, laid out by the header's motion:
  // the band (its colour, the search field) collapsing with the rows, the
  // tabs riding on its bottom, the bar over all of it, and the shadow
  // under the bar once the rows have scrolled away.
  Widget _layers(BuildContext context, Widget list, Widget? tabs) {
    final header = _header;
    final top =
        MediaQuery.viewPaddingOf(context).top +
        ChatListHeaderMetrics.barHeightOf(context);
    final background = ChromeThemeScope.chatListOf(context).background;
    final field = header.fieldOpacity;
    // The header's words stay within a bar's height at the largest text
    // sizes; the rows keep the app's scale.
    Widget clamped(Widget child) => MediaQuery.withClampedTextScaling(
      maxScaleFactor: GlassHeaderMetrics.maxTextScale,
      child: child,
    );
    return Stack(
      children: [
        // The rows rise with the band as the selection takes the bar
        // over; the list grows by as much, so its bottom stays.
        Positioned(
          top: -header.listShift,
          left: 0,
          right: 0,
          bottom: 0,
          child: list,
        ),
        // The band: the list's colour from the top to its bottom, so the
        // rows never show under it.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + header.bandShown,
          child: ColoredBox(color: background),
        ),
        if (field > 0)
          Positioned(
            top: top + ChatListHeaderMetrics.fieldTop - header.fieldShift,
            left: ChatListHeaderMetrics.fieldSide,
            right: ChatListHeaderMetrics.fieldSide,
            height: ChatListHeaderMetrics.fieldHeight,
            child: IgnorePointer(
              // A field mostly faded takes no taps.
              ignoring: field < 0.25,
              child: Opacity(
                opacity: field,
                child: clamped(
                  ChatListSearchField(
                    key: ChatListScreen.searchFieldKey,
                    hint: ChromeStringsScope.chatListOf(context).header.search,
                  ),
                ),
              ),
            ),
          ),
        if (tabs != null)
          Positioned(top: top + header.tabsTop, left: 0, right: 0, child: tabs),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ColoredBox(color: background, child: clamped(_bar(context))),
        ),
        Positioned(
          top: top + header.bandShown,
          left: 0,
          right: 0,
          child: ChromeHeaderShadow(
            key: ChatListScreen.shadowKey,
            opacity: header.shadow,
          ),
        ),
        if (widget.notificationSuggestion case final access?)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: NotificationSuggestion(access: access),
          ),
      ],
    );
  }

  // The bar: the selection's while chats are selected, the title's
  // fading back in as the selection ends.
  Widget _bar(BuildContext context) {
    final selection = _header.selection;
    final titleBar = _titleBar(context);
    return switch (_controller) {
      final controller? when controller.selecting => Stack(
        children: [
          if (selection < 1)
            IgnorePointer(
              child: Opacity(opacity: 1 - selection, child: titleBar),
            ),
          Opacity(opacity: selection, child: _selectionBar(controller)),
        ],
      ),
      _ => Opacity(opacity: 1 - selection, child: titleBar),
    };
  }

  // The folder tabs over the list, their menu on the commands.
  Widget _tabsOf(
    BuildContext context,
    SyncChatListDataSource data,
    ChatListPages pages,
  ) {
    final commands = _commands;
    return ChatListFilterTabs(
      pages: pages,
      pager: _pager,
      dataSource: data,
      counter: const ChatFilterCounter(),
      editing: commands == null ? null : _editing,
      actions: switch (commands) {
        final commands? => ChatListFilterTabActions(
          onEdit: (id) => _editFolder(data, commands, id),
          onMuteAll: (chats, {required mute}) {
            commands.setMuted({
              for (final chat in chats) chat.chat,
            }, mute ? ChatMute.forever : const ChatMute.off());
            final strings = ChromeStringsScope.chatListOf(context).actions;
            if (_surfaceKey.currentContext case final surface?) {
              BulletinScope.of(surface).show(
                ChatBulletins.notice(
                  mute
                      ? strings.notificationsMuted
                      : strings.notificationsUnmuted,
                ),
              );
            }
          },
          onMarkRead: (scope) => commands.markRead({
            for (final chat in data.chatsOf(scope))
              if (ChatFilterCounter.isUnread(chat)) chat.chat,
          }),
          onDelete: commands.deleteFilter,
        ),
        null => const ChatListFilterTabActions(),
      },
    );
  }

  // A tab's "Edit folder" (its name) or "All chats"' "Edit folders" (the
  // folders' page).
  void _editFolder(
    SyncChatListDataSource data,
    ChatListCommands commands,
    ChatFilterId? id,
  ) {
    final filter = switch (id) {
      final id? => data.filters.byId(id),
      null => null,
    };
    _guard.run(
      () => Navigator.of(context).push(switch (filter) {
        final filter? => ChatPageRoute<void>(
          settings: const RouteSettings(name: 'folder-name'),
          builder: (context) =>
              ChatFolderNamePage(filter: filter, commands: commands),
        ),
        null => _foldersRoute(data, commands),
      }),
    );
  }

  Route<void> _foldersRoute(
    SyncChatListDataSource data,
    ChatListCommands commands,
  ) => ChatFoldersPage.route(
    data: data,
    commands: commands,
    contactsPage: _contactsPage(data),
  );

  Route<void> Function()? _contactsPage(SyncChatListDataSource data) =>
      switch (widget.contacts) {
        final writer? => () => ContactsPage.route(data: data, writer: writer),
        null => null,
      };

  // What the settings link to: the folders' page with the commands, the
  // contacts.
  ChatListSettingsLinks _settingsLinks() {
    final data = _data;
    final commands = _commands;
    return ChatListSettingsLinks(
      folders: !(data?.filters.isEmpty ?? true),
      foldersPage: switch ((data, commands)) {
        (final data?, final commands?) when widget.filterWriter != null =>
          () => _foldersRoute(data, commands),
        _ => null,
      },
      contactsPage: switch (data) {
        final data? => _contactsPage(data),
        null => null,
      },
    );
  }

  // The header while chats are selected: the close, their count, and the
  // commands on them in the form that applies to all of them
  // ([ChatListActions]).
  Widget _selectionBar(ChatListController controller) {
    final selected = controller.selected;
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final header = ChromeStringsScope.chatListOf(context).header;
    final commands = _commands;
    final summaries = _selectedSummaries(controller);
    final actions = ChatListActions.of(summaries, policy: _policy);
    // The commands grow in from a tenth of their height as the selection
    // starts.
    Widget grown(Widget cell) => Transform(
      alignment: Alignment.center,
      transform: Matrix4.diagonal3Values(1, _header.selectionCells, 1),
      child: cell,
    );
    return Builder(
      builder: (context) => ChatListHeaderBar(
        leading: ChatListHeaderCell(
          label: strings.clearSelection,
          icon: const ChromeIcon(ChromeIconId.close),
          extent: ChatListHeaderMetrics.backExtent,
          // The same as the system's back: the list's back ends the
          // selection.
          onPressed: controller.back,
        ),
        // The count rolls digit by digit as it changes, down as it grows
        // and up as it shrinks; it shows still as the selection starts
        // (this bar is built anew then).
        title: ChromeNumberText(
          key: ChatListScreen.selectedCountKey,
          number: selected.length,
          style: _titleStyle(context, ChatListHeaderMetrics.countSize),
        ),
        actions: [
          if (commands != null) ...[
            grown(
              ChatListHeaderCell(
                key: ChatListScreen.actionKey('pin'),
                label: actions.pin ? strings.pin : strings.unpin,
                icon: const ChromeIcon(ChromeIconId.pin),
                onPressed: () => _pin(context, commands, controller, actions),
              ),
            ),
            grown(
              ChatListHeaderCell(
                key: ChatListScreen.actionKey('mute'),
                label: actions.mute ? strings.mute : strings.unmute,
                icon: ChromeIcon(
                  actions.mute ? ChromeIconId.mute : ChromeIconId.unmute,
                ),
                onPressed: () =>
                    unawaited(_mute(context, commands, controller, actions)),
              ),
            ),
            grown(
              ChatListHeaderCell(
                key: ChatListScreen.actionKey('delete'),
                label: strings.delete,
                icon: const ChromeIcon(ChromeIconId.delete),
                onPressed: () => unawaited(
                  _delete(
                    context,
                    commands,
                    summaries,
                    onConfirmed: controller.clearSelection,
                  ),
                ),
              ),
            ),
            ChromeMenuAnchor(
              look: const GlassMenuLook(),
              entries: () => [
                if (actions.archive case final archive?)
                  ChromeMenuEntry.action(
                    id: 'archive',
                    icon: ChromeIcon(
                      archive ? ChromeIconId.archive : ChromeIconId.unarchive,
                    ),
                    label: archive ? strings.archive : strings.unarchive,
                    onSelected: () {
                      final chats = {...controller.selected};
                      controller.clearSelection();
                      _archive(context, commands, chats, archive: archive);
                    },
                  ),
                ?_addToFolder(context, commands, controller),
                ChromeMenuEntry.action(
                  id: 'read',
                  icon: ChromeIcon(
                    actions.markRead
                        ? ChromeIconId.markRead
                        : ChromeIconId.markUnread,
                  ),
                  label: actions.markRead
                      ? strings.markAsRead
                      : strings.markAsUnread,
                  onSelected: () {
                    final chats = controller.selected;
                    if (actions.markRead) {
                      commands.markRead(chats);
                    } else {
                      commands.markUnread(chats);
                    }
                    controller.clearSelection();
                  },
                ),
              ],
              child: ChromeMenuTrigger(
                child: Builder(
                  builder: (context) => grown(
                    ChatListHeaderCell(
                      key: ChatListScreen.actionKey('more'),
                      label: header.moreOptions,
                      icon: const ChromeIcon(ChromeIconId.more),
                      onPressed: () =>
                          unawaited(ChromeMenuAnchor.of(context).open()),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // "Add to folder": a page of the user's folders; the chats go into the
  // one picked, with a notice (or the limit's). None without folders.
  ChromeMenuEntry? _addToFolder(
    BuildContext context,
    ChatListCommands commands,
    ChatListController controller,
  ) {
    final filters = _data?.filters ?? ChatFilters.empty;
    if (filters.isEmpty || widget.filterWriter == null) return null;
    final strings = ChromeStringsScope.chatListOf(context);
    return ChromeMenuEntry.page(
      id: 'add-to-folder',
      icon: const ChromeIcon(ChromeIconId.folder),
      label: strings.folders.addToFolder,
      backLabel: 'Back',
      entries: [
        for (final ChatFilter(:id, :title) in filters.all)
          ChromeMenuEntry.action(
            id: 'folder-${id.value}',
            label: title,
            onSelected: () {
              final chats = {...controller.selected};
              final notice = switch (commands.addToFilter(chats, id)) {
                ChatListCommandResult$Done() => strings.folders.addedTo(
                  chats.length,
                  title,
                ),
                ChatListCommandResult$FilterChatLimit() =>
                  strings.folders.chatLimit,
                ChatListCommandResult$FilterLimit() =>
                  strings.folders.folderLimit,
                ChatListCommandResult$PinLimit() =>
                  strings.actions.pinLimitReached,
              };
              controller.clearSelection();
              BulletinScope.of(context).show(ChatBulletins.notice(notice));
            },
          ),
      ],
    );
  }

  // A preview's menu row, after the card started to go: the command on
  // its chat, its notice on the list (as the selection's).
  void _onPreviewAction(
    BuildContext context,
    ChatSummary chat,
    ChatPreviewAction action,
  ) {
    final commands = _commands;
    if (commands == null || !mounted) return;
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final bulletins = BulletinScope.of(context);
    final chats = {chat.chat};
    switch (action) {
      case ChatPreviewAction.markRead:
        commands.markRead(chats);
      case ChatPreviewAction.markUnread:
        commands.markUnread(chats);
      case ChatPreviewAction.pin || ChatPreviewAction.unpin:
        final pin = action == ChatPreviewAction.pin;
        bulletins.show(
          ChatBulletins.notice(switch (commands.setPinned(
            chats,
            pinned: pin,
            scope: _controller?.scope,
          )) {
            ChatListCommandResult$PinLimit() ||
            ChatListCommandResult$FilterLimit() ||
            ChatListCommandResult$FilterChatLimit() => strings.pinLimitReached,
            ChatListCommandResult$Done() =>
              pin ? strings.pinned(1) : strings.unpinned(1),
          }),
        );
      case ChatPreviewAction.mute || ChatPreviewAction.unmute:
        final mute = action == ChatPreviewAction.mute;
        commands.setMuted(
          chats,
          mute ? ChatMute.forever : const ChatMute.off(),
        );
        bulletins.show(
          ChatBulletins.notice(
            mute ? strings.notificationsMuted : strings.notificationsUnmuted,
          ),
        );
      case ChatPreviewAction.archive || ChatPreviewAction.unarchive:
        _archive(
          context,
          commands,
          chats,
          archive: action == ChatPreviewAction.archive,
        );
      case ChatPreviewAction.delete:
        unawaited(_delete(context, commands, [chat]));
    }
  }

  List<ChatSummary> _selectedSummaries(ChatListController controller) => [
    for (final chat in controller.selected) ?_data?.chatOf(chat),
  ];

  // Pins or unpins the selection; past the folder's limit nothing is
  // pinned and a notice says so, the selection kept.
  void _pin(
    BuildContext context,
    ChatListCommands commands,
    ChatListController controller,
    ChatListActions actions,
  ) {
    final result = commands.setPinned(
      controller.selected,
      pinned: actions.pin,
      scope: controller.scope,
    );
    switch (result) {
      case ChatListCommandResult$PinLimit() ||
          ChatListCommandResult$FilterLimit() ||
          ChatListCommandResult$FilterChatLimit():
        BulletinScope.of(context).show(
          ChatBulletins.notice(
            ChromeStringsScope.chatListOf(context).actions.pinLimitReached,
          ),
        );
      case ChatListCommandResult$Done():
        controller.clearSelection();
    }
  }

  // Mutes (one chat: for how long it asks; several: for good) or unmutes
  // the selection, with a notice.
  Future<void> _mute(
    BuildContext context,
    ChatListCommands commands,
    ChatListController controller,
    ChatListActions actions,
  ) async {
    if (_asking) return;
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final chats = {...controller.selected};
    final bulletins = BulletinScope.of(context);
    final ChatMute mute;
    if (!actions.mute) {
      mute = const ChatMute.off();
    } else if (chats.length == 1) {
      _asking = true;
      final picked = await ChatMuteChoices.show(context);
      _asking = false;
      if (picked == null || !mounted) return;
      mute = picked;
    } else {
      mute = ChatMute.forever;
    }
    commands.setMuted(chats, mute);
    controller.clearSelection();
    final now = DateTime.now();
    bulletins.show(
      ChatBulletins.notice(switch (mute.until) {
        null => strings.notificationsUnmuted,
        _ when mute.isForever => strings.notificationsMuted,
        final until => strings.notificationsMutedFor(
          ChatMuteChoices.wordsOf(
            strings,
            Duration(hours: (until.difference(now).inMinutes / 60).round()),
            asDuration: true,
          ),
        ),
      }),
    );
  }

  // Archives or unarchives [chats], with an Undo. On the archive page an
  // unarchive that empties it closes it, the Undo then on the list below.
  void _archive(
    BuildContext context,
    ChatListCommands commands,
    Set<CachedChatId> chats, {
    required bool archive,
  }) {
    // Named before the command: the list follows it at once, and its
    // listener closes an emptied page with every chat taken out.
    if (_isArchive && !archive) {
      _closeWhenEmpty = {...?_closeWhenEmpty, ...chats};
    }
    commands.setArchived(chats, archived: archive);
    if (_isArchive && !archive) {
      if (_closeWhenEmpty == null || _closeIfEmptied()) return;
    }
    _archiveNotice(context, commands, chats, archive: archive);
  }

  // The notice of an archive or unarchive of [chats], with its Undo; the
  // first archive on the device, while the archive row is not hidden, the
  // hint instead.
  void _archiveNotice(
    BuildContext context,
    ChatListCommands commands,
    Set<CachedChatId> chats, {
    required bool archive,
  }) {
    final strings = ChromeStringsScope.chatListOf(context).actions;
    if (archive && _takeArchiveHint()) {
      final archived = strings.archived(chats.length);
      BulletinScope.of(context).show(
        _archiveRowSwipes(context)
            ? Bulletin(
                title: archived,
                message: ChromeStringsScope.chatListOf(
                  context,
                ).archive.swipeToHide,
              )
            : Bulletin(message: archived),
      );
      return;
    }
    BulletinScope.of(context).show(
      Bulletin(
        message: archive
            ? strings.archived(chats.length)
            : strings.unarchived(chats.length),
        action: BulletinAction.undo(
          onUndo: () => commands.setArchived(chats, archived: !archive),
        ),
      ),
    );
  }

  // Whether the first archive's hint is due: never shown on the device and
  // the archive row not hidden already. Due, it is marked shown.
  bool _takeArchiveHint() {
    final hint = widget.archiveHint;
    if (hint == null || hint.shown || _archiveRow.isHidden) return false;
    unawaited(hint.markShown());
    return true;
  }

  // Whether the archive row hides by its swipe here: the hint's line says
  // so only then (no folders yet: the account's folders would page).
  bool _archiveRowSwipes(BuildContext context) {
    final controller = _controller;
    if (controller == null) return false;
    return ChatSwipeActionOf.archiveRow(
          action: controller.swipeActionUnder(
            _swipePolicyOf(context),
            filters: !(_data?.filters.isEmpty ?? true),
          ),
          hidden: false,
          filters: !(_data?.filters.isEmpty ?? true),
        ) !=
        null;
  }

  // Asks the delete's question per kind of chat; confirmed, the chats leave
  // the list at once and an Undo shows; the delete is sent when the notice
  // goes without an undo.
  Future<void> _delete(
    BuildContext context,
    ChatListCommands commands,
    List<ChatSummary> summaries, {
    VoidCallback? onConfirmed,
  }) async {
    if (_asking || summaries.isEmpty) return;
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final bulletins = BulletinScope.of(context);
    _asking = true;
    final answer = await ChatDeleteDialog.show(
      context,
      ChatDeletePrompt.of(summaries, isSaved: _policy.isSaved),
    );
    _asking = false;
    if (answer == null || !mounted) return;
    onConfirmed?.call();
    final deletions = [
      for (final MapEntry(key: chat, value: how) in answer.entries)
        commands.deleteChat(chat.chat, how),
    ];
    bulletins.show(
      Bulletin(
        message: switch (answer.entries.toList()) {
          [MapEntry(key: ChatSummary(kind: model.ChatKind.group))] =>
            strings.leftGroup,
          [MapEntry(key: ChatSummary(kind: model.ChatKind.channel))] =>
            strings.leftChannel,
          [_] => strings.chatDeleted,
          _ => strings.chatsDeleted,
        },
        action: BulletinAction.undo(
          onUndo: () {
            for (final deletion in deletions) {
              deletion.undo();
            }
          },
          onCommit: () {
            for (final deletion in deletions) {
              deletion.commit();
            }
          },
        ),
      ),
    );
  }

  // The header's menu while a hidden archive has moved into it (no pull
  // here): the archive, with its unread chats.
  Widget? _headerMenu() {
    final controller = _pages?.controllerOf(ChatListScope.main);
    final data = _data;
    if (_isArchive ||
        controller == null ||
        data == null ||
        !controller.archiveRow.isHidden ||
        _pullOf(context).pulls) {
      return null;
    }
    final archived = data.chatsIn(ChatFolder.archive);
    if (archived.isEmpty) return null;
    final unread = archived
        .where((chat) => chat.unreadCount > 0 || chat.markedUnread)
        .length;
    final strings = ChromeStringsScope.chatListOf(context);
    return ChromeMenuAnchor(
      look: const GlassMenuLook(),
      entries: () => [
        ChromeMenuEntry.action(
          id: 'archive',
          icon: const ChromeIcon(ChromeIconId.archive),
          label: strings.archivedChats,
          detail: unread > 0 ? '$unread' : null,
          onSelected: controller.openArchive,
        ),
        ChromeMenuEntry.action(
          id: 'archive-pin',
          icon: const ChromeIcon(ChromeIconId.pin),
          label: strings.archive.pin,
          onSelected: controller.pinArchive,
        ),
      ],
      child: ChromeMenuTrigger(
        child: Builder(
          builder: (context) => ChatListHeaderCell(
            key: ChatListScreen.headerMenuKey,
            label: strings.header.moreOptions,
            icon: const ChromeIcon(ChromeIconId.more),
            shown: _header.cells,
            onPressed: () => unawaited(ChromeMenuAnchor.of(context).open()),
          ),
        ),
      ),
    );
  }

  // The title's words: 20 medium (the selection's count 18) in the text
  // colour.
  TextStyle _titleStyle(BuildContext context, double size) =>
      ChromeTypography.of(context).copyWith(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: ChromeThemeScope.paletteOf(context).onSurface,
      );

  // The bar with the title: a back on the archive's page, the title (or
  // the connection's state in its place), a tap on it scrolling the list
  // to the top; at the end the search cell once the field has gone, the
  // hidden archive's menu and the settings. The tabs' edit mode trades
  // them for "Done".
  Widget _titleBar(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final style = _titleStyle(context, ChatListHeaderMetrics.titleSize);
    final title = Text(
      _isArchive ? strings.archivedChats : strings.header.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final header = _header;
    final menu = header.cells > 0 ? _headerMenu() : null;
    return Builder(
      builder: (context) => ChatListHeaderBar(
        leading: _isArchive
            ? ChatListHeaderCell(
                key: ChatListScreen.archiveBackKey,
                label: 'Back',
                icon: const HeaderBackArrow(),
                extent: ChatListHeaderMetrics.backExtent,
                onPressed: () => _guard.run(
                  () => Navigator.of(context).maybePop(),
                  leaves: true,
                ),
              )
            : null,
        title: ChatListTitleTap(
          onTap: _controller?.scrollToTop,
          child: DefaultTextStyle.merge(
            style: style,
            child: switch (widget.connection) {
              final status? => ConnectionStatusLine(
                status: status,
                // The title's style, for the status as for the title.
                style: style,
                child: title,
              ),
              null => title,
            },
          ),
        ),
        actions: [
          if (header.searchCell > 0)
            ChatListHeaderCell(
              key: ChatListScreen.searchKey,
              label: strings.header.search,
              icon: const ChromeIcon(ChromeIconId.search),
              shown: header.searchCell,
              // No chat search yet: the cell holds its place, inert.
              onPressed: null,
            ),
          if (widget.settings case final settings?
              when !_isArchive && header.cells > 0)
            ChatListHeaderCell(
              key: ChatListScreen.settingsKey,
              label: strings.header.settings,
              icon: const ChromeIcon(ChromeIconId.settings),
              shown: header.cells,
              onPressed: () => _guard.run(
                () => Navigator.of(context).push(settings(_settingsLinks())),
              ),
            ),
          // The overflow is the bar's last cell.
          ?menu,
        ],
        overlay: header.done > 0
            ? ChatListHeaderDone(
                key: ChatListScreen.doneKey,
                label: strings.folders.done,
                opacity: header.done,
                onPressed: _endEditing,
              )
            : null,
      ),
    );
  }
}

/// A tap on the header's title, which scrolls the chat list to the top.
class ChatListTitleTap extends StatelessWidget {
  /// [child], calling [onTap] on a tap.
  const ChatListTitleTap({required this.child, this.onTap, super.key});

  /// The header.
  final Widget child;

  /// What the tap does.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: onTap,
    child: child,
  );
}

// A listenable that never notifies, for a list without an outbox to follow.
final class _Silent implements Listenable {
  const _Silent();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

/// What the settings page links to from the chat list: whether the account
/// has folders (the swipe's "change folder"), the folders' page and the
/// contacts' page (null: not offered).
@immutable
final class ChatListSettingsLinks {
  /// The links.
  const ChatListSettingsLinks({
    this.folders = false,
    this.foldersPage,
    this.contactsPage,
  });

  /// Whether the account has folders.
  final bool folders;

  /// Makes the folders' page; null without the folder commands.
  final Route<void> Function()? foldersPage;

  /// Makes the contacts' page; null without a contacts writer.
  final Route<void> Function()? contactsPage;
}
