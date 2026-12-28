import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart'
    show AttachDropTargets, AttachSheetPolicy;
import 'package:bulletins/bulletins.dart' show BulletinScope, BulletinSurface;
import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_outbox/chat_outbox.dart' show OutgoingStatus$Failed;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ArchivePullPolicy,
        ChatDeliveryMark,
        ChatFilterCounter,
        ChatListController,
        ChatListScope,
        ChatListScope$Filter,
        ChatListScope$Folder,
        ChatListSwipePolicy,
        ChatSwipeActionOf;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/common/widget/command_notice.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_bars.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_bars.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_header_layout.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_notices.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_routes.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_drop_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_drop_zones.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_dropped_files.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_suggestion.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        ChatDeleteDialog,
        ChatDeletePrompt,
        ChatListArchiveHelp,
        ChatListFilterEmpty,
        ChatListFilterPager,
        ChatListFilterTabActions,
        ChatListFilterTabs,
        ChatListPreview,
        ChatListTopFade,
        ChatListView,
        ChatMuteChoices,
        ChatPreviewMenu,
        HeldOpen;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFilterId, ChatFolder, ChatSummary;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart'
    show DropRefusal, DropSource, PlatformIntake;
import 'package:swipe_pager/swipe_pager.dart' show SwipePagerController;

/// The page a chat is opened from: the account's chats, each pushing [chat]
/// with an [AppPageRoute].
///
/// The rows are the chat list's own skin (`ChatListView`) over a
/// [ChatListSession]: the chats account sync keeps, in their order, with their
/// counters, drafts, pinned marks and the marks of the user's own top message
/// (the outbox's clock or failed mark while it holds an unsent message of the
/// chat; else sent or read by the others' read mark). What the page does is
/// the session's; this widget lays it out, opens its pages and surfaces, and
/// says what each command came to in a notice.
///
/// A row opens its chat as the [ChatListEntry] of it: its id, its title and
/// its kind (private, saved messages, group, channel), which weighs what its
/// media download by themselves and which the marks of the user's messages
/// follow. The chat slides in over a page that keeps painting, with the
/// wallpaper and glass scopes above the navigator.
///
/// A chat opens held ([HeldOpen]): it is built at the tap and slides in with
/// its first rows, and taps while one opens open nothing more.
///
/// A long press selects chats; the header then shows how many, a close and the
/// chat list's commands on them ([ChatListActions], sent through the outbox's
/// action log, which the account's log carries to every device): pin or unpin
/// (refused past the pin limit, with a notice), mute or unmute (one chat asks
/// how long), delete (the question per kind of chat, then an Undo notice; sent
/// when the notice goes), and under more options archive or unarchive (with
/// Undo) and mark read or unread. Each shows in the list at once, before the
/// server has it. A tap on the title scrolls the list to the top; opening a
/// chat marked unread takes the mark off.
///
/// A long press on a row's avatar shows the chat in a card over the list
/// ([ChatListPreview], one at a time across the app): the chat as it opens,
/// read only and marking nothing read, the menu under it (read or unread, pin,
/// mute, delete; archive too on iOS). A row closes the card and then does its
/// command, with its notice on the list; a tap on the card opens the same chat
/// fully, as it is.
///
/// The archive row heads the list while the archive has chats; a tap opens the
/// archive as a page of its own (this screen over [ChatFolder.archive]: a
/// back, the archive's title, no archive row, the same commands, preview and
/// selection), which closes once an unarchive empties it, the Undo then on
/// this list. A long press on the row offers "mark all as read" and "hide
/// above the list" / "pin in the list"; the choice is kept on the device and
/// noticed on the list. Hidden, the archive comes back with a pull on Android
/// and iOS (and on the web on a touch device at a compact width); on desktop
/// and the web otherwise it moves to the header's menu.
///
/// A row swipes aside from its end edge to run the list's one swipe action,
/// the user's choice kept on the device (the settings' "Swipe left in chat
/// list"): archive (unarchive on the archive page) with an Undo, pin or unpin
/// (refused past the pin limit, with a notice), read or unread, mute for good
/// or unmute (with a notice), or delete (the delete's question, then an Undo).
/// The archive row's own swipe hides it or pins it back. The first archive on
/// the device shows a notice without Undo that tells how the archive row hides
/// instead, and the archive page, the first time it opens on a non-empty
/// archive, its help sheet ([ChatListArchiveHelp]).
///
/// With the user's folders (chat filters), the main page pages between "All
/// chats" and each folder ([ChatListPages] under a [ChatListFilterPager]),
/// with the folder tabs over the list ([ChatListFilterTabs]): each folder its
/// own list and offset, a back on a folder goes to "All chats", a swipe pages
/// where the swipe action gives the drag to the pager (change folder anywhere,
/// archive in a folder). A tab's menu edits the folder (its name) or the
/// folders (the settings' folders page), mutes or reads all its chats, deletes
/// it after a question, or starts the tabs' edit mode, ended by "Done" in the
/// header or a back, which sends a changed order. The selection's "more" adds
/// the chats to a folder. An empty folder says so.
class ChatListScreen extends StatelessWidget {
  /// The chats of [dependencies]; a row opens [chat].
  const ChatListScreen({
    required this.dependencies,
    required this.chat,
    this.settings,
    this.folder = ChatFolder.main,
    this.dropSource,
    this.attachPolicy,
    super.key,
  });

  /// What the list reads and writes; the same for the page's life.
  final ChatListDependencies dependencies;

  /// Builds the chat a row opens, for the row's entry.
  final Widget Function(BuildContext context, ChatListEntry entry) chat;

  /// Makes the settings page the header's settings button opens, for the
  /// page it opens from (its folders and contacts are [ChatListRoutes]);
  /// no button when null.
  final Route<void> Function(ChatListSession session)? settings;

  /// The folder the page lists: the main list, or the archive as its own
  /// page.
  final ChatFolder folder;

  /// Where files dragged over the rows come from; null for the platform's.
  final DropSource? dropSource;

  /// Whether the rows take dragged files, and when one opens
  /// ([AttachSheetPolicy.dropTargets]); null for the platform's.
  final AttachSheetPolicy? attachPolicy;

  /// Key of the header's "Done", which ends the tabs' edit mode.
  static const ValueKey<String> doneKey = ValueKey<String>(
    'chat-list-tabs-done',
  );

  /// Key of the header's menu button, shown while a hidden archive is in
  /// it (desktop and the web).
  static const ValueKey<String> headerMenuKey = ValueKey<String>(
    'chat-list-header-menu',
  );

  /// Key of the archive page's back button.
  static const ValueKey<String> archiveBackKey = ValueKey<String>(
    'chat-list-archive-back',
  );

  /// Key of the selection's count.
  static const ValueKey<String> selectedCountKey = ValueKey<String>(
    'chat-list-selected-count',
  );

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

  /// Key of the selection's action [id] (`pin`, `mute`, `delete`, `more`).
  static ValueKey<String> actionKey(String id) =>
      ValueKey<String>('chat-list-action-$id');

  // The list's own notices (a delete's Undo, a mute) over the list. Their
  // surface is above the page's state, so the state reaches it from its own
  // context, a notice it raises by itself (the archive hidden) included.
  @override
  Widget build(BuildContext context) => Scaffold(
    body: BulletinSurface(
      child: _ChatListPage(
        dependencies: dependencies,
        chat: chat,
        settings: settings,
        folder: folder,
        dropSource: dropSource,
        attachPolicy: attachPolicy,
      ),
    ),
  );
}

// The page itself, under its notices' surface.
class _ChatListPage extends StatefulWidget {
  const _ChatListPage({
    required this.dependencies,
    required this.chat,
    required this.settings,
    required this.folder,
    required this.dropSource,
    required this.attachPolicy,
  });

  final ChatListDependencies dependencies;
  final Widget Function(BuildContext context, ChatListEntry entry) chat;
  final Route<void> Function(ChatListSession session)? settings;
  final ChatFolder folder;
  final DropSource? dropSource;
  final AttachSheetPolicy? attachPolicy;

  @override
  State<_ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<_ChatListPage>
    with TickerProviderStateMixin
    implements ChatListNavigation {
  /// What the page does.
  late final ChatListSession _session = ChatListSession(
    widget.dependencies,
    navigation: this,
    folder: widget.folder,
  );

  /// The chats this list opens, one at a time.
  final HeldOpen _opens = HeldOpen();

  /// The header's band, shadow, selection and edit mode over time.
  late final ChatListHeaderMotion _header = ChatListHeaderMotion(vsync: this);

  /// How far each page's rows are scrolled past its top: the band follows
  /// the page shown.
  final Map<ChatListScope, double> _scrolledOf = {};

  /// The pager between the folders.
  final SwipePagerController _pager = SwipePagerController();

  /// The chat preview from a row's avatar.
  late final ChatListPreview _preview = ChatListPreview(
    peeks: widget.dependencies.peeks,
    menu: defaultTargetPlatform == TargetPlatform.iOS
        ? ChatPreviewMenu.$IOS
        : ChatPreviewMenu.$Android,
    chat: (context, summary) => widget.chat(context, _entryOf(summary)),
    // After the card started to go: its notice is the list's.
    onAction: (_, chat, action) =>
        _show(_session.actions.preview(chat, action)),
    onExpand: (summary, screen) async {
      _session.opened(summary.chat);
      // The card is the page already: nothing may drop it.
      await AppNavigator.raise(
        Navigator.of(context),
        AppPageRoute<void>.expanded(builder: (_) => screen),
      );
    },
  );

  /// Each page's list keeps its state (its scroll, a peek held over it) as
  /// the folders come or go and the pages with them.
  final Map<ChatListScope, GlobalKey> _listKeys = {};

  @override
  void initState() {
    super.initState();
    _session
      ..addChangeListener(_onChange)
      ..addOutcomeListener(_show)
      ..start();
    _header.showTabs(shown: _tabbed, animate: false);
    // The archive's help waits for the page's transition, there once the
    // page is built.
    if (_session.isArchive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _helpOnceShown();
      });
    }
  }

  @override
  void dispose() {
    _session.dispose();
    _pager.dispose();
    _opens.dispose();
    _header.dispose();
    super.dispose();
  }

  // Whether the folders show as tabs: never on the archive's own page.
  bool get _tabbed => !_session.isArchive && _session.pages.paged;

  void _onChange() {
    _header
      ..scrolled(_scrolledOf[_session.pages.current] ?? 0)
      ..selecting = _session.controller.selecting
      ..editing = _session.editing.editing
      ..showTabs(shown: _tabbed);
    if (mounted) setState(() {});
  }

  // A page's rows scrolled: the band follows the page shown.
  void _onScrolled(ChatListScope scope, double scrolled) {
    _scrolledOf[scope] = scrolled;
    if (scope == _session.pages.current) _header.scrolled(scrolled);
  }

  // --- Pages -----------------------------------------------------------------

  // What opens [summary]'s chat.
  ChatListEntry _entryOf(ChatSummary summary) =>
      ChatListEntry.ofSummary(summary);

  @override
  Future<void>? openChat(ChatSummary chat) => _open(chat);

  Future<void>? _open(ChatSummary chat, {ChatDroppedFiles? dropped}) =>
      _opens.push(
        Navigator.of(context),
        AppPageRoute<void>(
          builder: (context) => switch (dropped) {
            final dropped? => ChatDroppedFilesScope(
              files: dropped,
              child: widget.chat(context, _entryOf(chat)),
            ),
            null => widget.chat(context, _entryOf(chat)),
          },
        ),
      );

  // --- Files dragged over the rows -------------------------------------------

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

  bool _takesFiles(CachedChatId chat) => switch (_session.data.chatOf(chat)) {
    final summary? => ChatDropZones.takesFiles(_rightsIn(summary)),
    null => false,
  };

  ChatCapabilities _rightsIn(ChatSummary summary) =>
      widget.dependencies.capabilitiesOf(_entryOf(summary));

  // Opens the chat a drag rests on or was let go on, with the way for its
  // files. Let go where it rested, the drag still tells of the row under the
  // chat it opened: that chat takes the files.
  void _openDropped(CachedChatId chat) {
    final summary = _session.data.chatOf(chat);
    if (summary == null || !mounted || _dropped.containsKey(chat)) return;
    final dropped = ChatDroppedFiles();
    final open = _open(summary, dropped: dropped);
    if (open == null) return;
    _session.opened(chat);
    _dropped[chat] = dropped;
    unawaited(open.whenComplete(() => _dropped.remove(chat)));
  }

  // One that turns out unreadable is told in the chat its drop opened.
  void _onDropRefused(DropRefusal reason) {
    if (_dropped.values.lastOrNull case final dropped?) {
      dropped.refuse(reason);
    } else {
      BulletinScope.of(context).show(
        ChatDropBulletins.refused(reason, ChatDropStrings.of(context.l10n)),
      );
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
      onRefused: (reason, _) => _onDropRefused(reason),
      child: list,
    ),
  );

  @override
  Future<Set<CachedChatId>?> openArchive() => AppNavigator.push(
    context,
    AppPageRoute<Set<CachedChatId>>(
      settings: const RouteSettings(name: 'archive'),
      builder: (context) => ChatListScreen(
        dependencies: widget.dependencies,
        chat: widget.chat,
        folder: ChatFolder.archive,
      ),
    ),
  );

  @override
  void closeArchive(Set<CachedChatId> unarchived) {
    if (!mounted) return;
    // This page, once: a close already under way leaves it inactive.
    final page = ModalRoute.of(context);
    if (page == null || !page.isActive) return;
    if (page.isCurrent) {
      Navigator.of(context).pop(unarchived);
    } else {
      Navigator.of(context).removeRoute(page, unarchived);
    }
  }

  // The archive page, once fully shown: the help sheet says what the archive
  // is. A page busy with something the user opened meanwhile shows it the
  // next time instead: it is taken only as it opens.
  void _helpOnceShown() {
    void show() {
      if (!mounted) return;
      unawaited(
        AppNavigator.open<void>(
          context,
          () async => _session.takeArchiveHelp()
              ? await ChatListArchiveHelp.show(context)
              : null,
        ),
      );
    }

    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) {
      show();
      return;
    }
    void onStatus(AnimationStatus status) {
      if (status != AnimationStatus.completed) return;
      animation.removeStatusListener(onStatus);
      show();
    }

    animation.addStatusListener(onStatus);
  }

  // A tab's "Edit folder" (its name) or "All chats"' "Edit folders" (the
  // folders' page).
  void _editFolder(ChatFilterId? id) => unawaited(
    AppNavigator.push(context, ChatListRoutes.folder(_session, id)),
  );

  // --- Outcomes --------------------------------------------------------------

  // Shows what a command came to on this list: its notice, its refusal, or
  // the question it asks first.
  void _show(ChatListOutcome outcome) {
    if (!mounted) return;
    final strings = ChromeStringsScope.chatListOf(context);
    switch (outcome) {
      case ChatListOutcome$Quiet():
        break;
      case final ChatListOutcome$Done done:
        BulletinScope.of(context).show(
          ChatListNotices.of(
            done,
            strings,
            archivePulls: _pullOf(context).pulls,
            archiveSwipes: _archiveRowSwipes(context),
          ),
        );
      case ChatListOutcome$Refused(:final refusal):
        CommandNotice.show(
          context,
          refusal,
          (refusal) =>
              ChatListNotices.refusedWords(refusal, strings, context.l10n),
        );
      case ChatListOutcome$AsksMute(:final chats):
        unawaited(_askMute(chats));
      case ChatListOutcome$AsksDelete(:final chats):
        unawaited(_askDelete(chats));
    }
  }

  Future<void> _askMute(Set<CachedChatId> chats) async {
    final mute = await AppNavigator.open(
      context,
      () => ChatMuteChoices.show(context),
    );
    if (mute == null || !mounted) return;
    _show(_session.actions.mute(chats, mute));
  }

  Future<void> _askDelete(List<ChatSummary> chats) async {
    final answer = await AppNavigator.open(
      context,
      () => ChatDeleteDialog.show(
        context,
        ChatDeletePrompt.of(chats, isSaved: _session.policy.isSaved),
      ),
    );
    if (answer == null || !mounted) return;
    _show(_session.actions.delete(answer));
  }

  // --- Policies --------------------------------------------------------------

  // How a hidden archive comes back here: Android's pull, iOS's reveal,
  // none on desktop; the web by its live input and width.
  ArchivePullPolicy _pullOf(BuildContext context) =>
      ArchivePullPolicy.forPlatform(
        defaultTargetPlatform,
        isWeb: kIsWeb,
        touch: ChromeInputClass.of(context).isTouch,
        compact: ChromeWidthClass.of(context).isCompact,
      );

  // How rows swipe here: by the platform, on the web by its live input and
  // width (the list's own rule, given to it so the notices agree).
  ChatListSwipePolicy _swipePolicyOf(BuildContext context) =>
      ChatListSwipePolicy.forPlatform(
        defaultTargetPlatform,
        web: kIsWeb,
        compact: ChromeWidthClass.of(context).isCompact,
        touch: ChromeInputClass.of(context).isTouch,
      );

  // Whether the archive row hides by its swipe here: the first archive's
  // hint says so only then.
  bool _archiveRowSwipes(BuildContext context) {
    final folders = _session.hasFolders;
    return ChatSwipeActionOf.archiveRow(
          action: _session.controller.swipeActionUnder(
            _swipePolicyOf(context),
            filters: folders,
          ),
          hidden: false,
          filters: folders,
        ) !=
        null;
  }

  // --- Layout ----------------------------------------------------------------

  // How the header's parts look and stand here.
  final ChatListHeaderForm _form = ChatListHeaderForm.forPlatform(
    defaultTargetPlatform,
  );

  EdgeInsets _padding(BuildContext context) => EdgeInsets.only(
    top:
        MediaQuery.viewPaddingOf(context).top +
        ChatListHeaderMetrics.barHeightOf(context) +
        ChatListHeaderRoom.of(context),
    bottom: MediaQuery.viewPaddingOf(context).bottom,
  );

  Widget _lists(BuildContext context) => ListenableBuilder(
    listenable: widget.dependencies.unsent.changes,
    builder: (context, _) {
      final pages = _session.pages;
      return pages.paged
          ? ChatListFilterPager(
              pages: pages,
              controller: _pager,
              editing: _session.editing,
              swipePolicy: _swipePolicyOf(context),
              slide: _form.tabs.slide,
              pageBuilder: (context, scope, controller) =>
                  _dropTargets(scope, controller, _listOf(scope, controller)),
            )
          : _dropTargets(
              pages.first,
              pages.controller,
              _listOf(pages.first, pages.controller),
            );
    },
  );

  // One page's list: [scope]'s chats under [controller].
  Widget _listOf(ChatListScope scope, ChatListController controller) => Builder(
    builder: (context) => ChatListView(
      key: _listKeys[scope] ??= GlobalKey(),
      dataSource: _session.data,
      controller: controller,
      presence: widget.dependencies.presence,
      padding: _padding(context),
      onScrolled: (scrolled) => _onScrolled(scope, scrolled),
      // The search band collapses with the rows: a short list still scrolls
      // it away, and a fling to the top over a hidden archive stops with it
      // collapsed.
      collapseExtent: ChatListHeaderMetrics.band,
      emptyBuilder: switch (scope) {
        ChatListScope$Filter() => (_) => const ChatListFilterEmpty(),
        ChatListScope$Folder() => null,
      },
      preview: _preview,
      actionPolicy: _session.policy,
      swipePolicy: _swipePolicyOf(context),
      archivePull: _pullOf(context),
      onMarkArchiveRead: _session.commands.markRead,
      deliveryOf: (summary) => switch (widget.dependencies.unsent.statusOf(
        ChatId.ofAccount(summary.chat),
      )) {
        OutgoingStatus$Failed() => ChatDeliveryMark.failed,
        null => null,
        _ => ChatDeliveryMark.sending,
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final onCard = _form.panels == ChatListPanelsPlace.withTabs;
    // Built here, not as the header moves.
    final tabs = onCard || _session.isArchive
        ? null
        : _tabs(visibility: _header.tabs);
    return PopScope<Object?>(
      canPop: _session.canLeave,
      onPopInvokedWithResult: (didPop, _) {
        // A menu or a peek over the list closes itself.
        if (didPop || ChromeBackClaim.isHeldOn(ModalRoute.of(this.context))) {
          return;
        }
        _session.back();
      },
      child: ChromeTextRoot(
        child: SoundBars(
          playback: widget.dependencies.playback,
          policy: _form.policy,
          style: _form.panelStyle,
          rows: [if (onCard && _tabbed) _tabsRow],
          builder: (context, panels, stack) => ListenableBuilder(
            listenable: Listenable.merge([_header, panels]),
            builder: (context, list) => _layers(
              context,
              list!,
              tabs: tabs,
              panels: panels,
              panelStack: stack,
            ),
            child: _lists(context),
          ),
        ),
      ),
    );
  }

  // The tabs as the first row of the panels' card, which moves them.
  late final HeaderPanelRow _tabsRow = HeaderPanelRow(
    id: #tabs,
    kind: HeaderPanelKind.tabs,
    extent: _form.tabs.height,
    builder: (_) => _tabs(visibility: kAlwaysCompleteAnimation),
  );

  // The list under the header's parts, where the header's one layout puts
  // them: the band (its colour, the search field) collapsing with the rows,
  // the tabs and the panels riding on its bottom, the bar over all of it,
  // and the shadow once the rows have scrolled away.
  Widget _layers(
    BuildContext context,
    Widget list, {
    required Widget? tabs,
    required HeaderPanelController panels,
    required Widget panelStack,
  }) {
    final header = _header;
    final top =
        MediaQuery.viewPaddingOf(context).top +
        ChatListHeaderMetrics.barHeightOf(context);
    final background = ChromeThemeScope.chatListOf(context).background;
    final field = header.fieldOpacity;
    final layout = ChatListHeaderLayout.of(
      _form,
      bandShown: header.bandShown,
      fieldOpacity: field,
      listShift: header.listShift,
      tabs: tabs == null ? 0 : header.tabs.value,
      panels: (
        height: panels.rowsHeight,
        presence: panels.presence,
        room: panels.rowsRoom,
      ),
    );
    // The header's words stay within a bar's height at the largest text
    // sizes; the rows keep the app's scale.
    Widget clamped(Widget child) => MediaQuery.withClampedTextScaling(
      maxScaleFactor: GlassHeaderMetrics.maxTextScale,
      child: child,
    );
    return Stack(
      children: [
        Positioned(
          top: -layout.listShift,
          left: 0,
          right: 0,
          bottom: 0,
          child: ChatListHeaderRoom(inset: layout.listInset, child: list),
        ),
        if (layout.fadeOpacity > 0)
          Positioned(
            top: top + layout.fadeTop,
            left: 0,
            right: 0,
            child: Opacity(
              opacity: layout.fadeOpacity,
              child: ChatListTopFade(
                color: background,
                solid: layout.fadeSolid,
                height: layout.fadeHeight,
              ),
            ),
          ),
        // The band: the list's colour from the top to its bottom, so the
        // rows never show under it.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + layout.bandBottom,
          child: ColoredBox(color: background),
        ),
        if (field > 0)
          Positioned(
            top:
                top +
                layout.bandTop +
                ChatListHeaderMetrics.fieldTop -
                header.fieldShift,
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
          Positioned(top: top + layout.tabsTop, left: 0, right: 0, child: tabs),
        // Over a field that collapses under it, where it stands over the
        // band.
        Positioned(
          top: top + layout.panelsTop,
          left: 0,
          right: 0,
          child: layout.bandTop > 0
              ? ColoredBox(color: background, child: panelStack)
              : panelStack,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ColoredBox(color: background, child: clamped(_bar(context))),
        ),
        Positioned(
          top: top + layout.shadowTop,
          left: 0,
          right: 0,
          child: ChromeHeaderShadow(
            key: ChatListScreen.shadowKey,
            opacity: header.shadow,
          ),
        ),
        if (widget.dependencies.notificationSuggestion case final access?
            when !_session.isArchive)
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
    final settings = _session.isArchive ? null : widget.settings;
    final titleBar = ChatListTitleBar(
      session: _session,
      motion: _header,
      archivePulls: _pullOf(context).pulls,
      onSettings: switch (settings) {
        final settings? => () => unawaited(
          AppNavigator.push(context, settings(_session)),
        ),
        null => null,
      },
    );
    if (!_session.controller.selecting) {
      return Opacity(opacity: 1 - selection, child: titleBar);
    }
    return Stack(
      children: [
        if (selection < 1)
          IgnorePointer(
            child: Opacity(opacity: 1 - selection, child: titleBar),
          ),
        Opacity(
          opacity: selection,
          child: ChatListSelectionBar(
            session: _session,
            motion: _header,
            onOutcome: _show,
          ),
        ),
      ],
    );
  }

  // The folder tabs over the list, their menu on the commands, there as
  // [visibility] says; what is behind them is the header's.
  Widget _tabs({required Animation<double> visibility}) {
    final actions = _session.actions;
    return ChatListFilterTabs(
      pages: _session.pages,
      pager: _pager,
      dataSource: _session.data,
      counter: const ChatFilterCounter(),
      editing: _session.editing,
      style: _form.tabs,
      visibility: visibility,
      drawsBackdrop: _form.panels == ChatListPanelsPlace.overBand,
      actions: ChatListFilterTabActions(
        onEdit: _editFolder,
        onMuteAll: (chats, {required mute}) =>
            _show(actions.muteAll(chats, muted: mute)),
        onMarkRead: (scope) => _show(actions.markAllRead(scope)),
        onDelete: _session.commands.deleteFilter,
      ),
    );
  }
}
