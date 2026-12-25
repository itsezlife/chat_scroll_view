import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListActionPolicy,
        ChatListArchiveRow,
        ChatListBackStep,
        ChatListCommands,
        ChatListController,
        ChatListFilterTabsEditing,
        ChatListPages,
        ChatListPaging,
        ChatListPaging$Loading,
        ChatListScope,
        OptimisticChatListCommands,
        SyncChatListDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_filter_writes.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;
import 'package:flutter/foundation.dart' show ValueChanged, VoidCallback;

/// Where a [ChatListSession] sends the user: the pages its own page opens
/// and leaves.
abstract interface class ChatListNavigation {
  /// Opens [chat] over the list; completes once it has gone, null when
  /// another is opening.
  Future<void>? openChat(ChatSummary chat);

  /// Closes whatever is over the list.
  void returnToList();

  /// Opens the archive's page; answers the chats whose unarchive emptied
  /// and closed it, null when it closed another way.
  Future<Set<CachedChatId>?> openArchive();

  /// Closes this archive page, answering [unarchived] to the list below.
  void closeArchive(Set<CachedChatId> unarchived);
}

/// One page of the chat list, headless: the main list with its folders, or
/// the archive's own page ([ChatFolder.archive]) over the same
/// [ChatListDependencies].
///
/// ## What it composes
///
/// Made in this order, freed in the reverse:
///
/// 1. [data], the account's chats with the user's unconfirmed changes over
///    them;
/// 2. [pages], "All chats" and each folder, a controller each (the archive
///    alone on its own page);
/// 3. [editing], the folder tabs' edit mode;
/// 4. [commands], shown at once and written to the action log;
/// 5. what it follows: the user's swipe action, the action log's ends, the
///    outbox's unsent messages, and the requests to open a chat.
///
/// The [ChatListDependencies] are the host's and outlive it.
///
/// ## Processes
///
/// | Process | Page | Starts | Ends |
/// | --- | --- | --- | --- |
/// | a chat asked for from outside | main | [followOpens] | opened over the list; one not listed yet waits for the read in flight, and is dropped with it or when the user opens another |
/// | unsent messages as top messages | both | [start] | each settled (sent) or withdrawn (cancelled) as it leaves the outbox |
/// | the action log settling the changes | main | the constructor | [dispose]; the archive's page shares the changes, which must settle once |
/// | the archive's help | archive | [takeArchiveHelp] | shown once on the device, never over an empty archive |
/// | the archive closing | archive | the user's unarchive ([unarchive]) | the archive is empty: closed, the chats handed to the list below |
///
/// ## Listeners
///
/// Typed channels, each notified from a snapshot; adding a callback twice
/// is a no-op, and after [dispose] no one is notified.
///
/// | Channel | When |
/// | --- | --- |
/// | [addChangeListener] | what the page draws from here changed (chats, folders, the page shown, selection, edit mode, archive row, swipe action) |
/// | [addOutcomeListener] | a command no caller waits for ended: a row's swipe, the archive row moved, the archive page closed itself, a folder change the server did not take |
final class ChatListSession {
  /// The page of [folder] over [dependencies], sending the user through
  /// [navigation].
  ChatListSession(
    this.dependencies, {
    required ChatListNavigation navigation,
    this.folder = ChatFolder.main,
  }) : _navigation = navigation,
       _$archiveRow =
           folder == ChatFolder.main && dependencies.archiveHidden.value.value
           ? ChatListArchiveRow.hidden
           : ChatListArchiveRow.pinned {
    final ChatListDependencies(:localChanges, :actionLog, :accountCommands) =
        dependencies;
    data = SyncChatListDataSource(dependencies.chatList, local: localChanges)
      ..addChatsListener(_onChats)
      ..addFiltersListener(_onFilters);
    pages =
        ChatListPages(
            create: _newController,
            first: isArchive ? ChatListScope.archive : ChatListScope.main,
            filters: data.filters,
          )
          ..addCurrentListener(_onChange)
          ..addScopesListener(_onChange);
    editing.addEditListener(_onChange);
    filterWrites = ChatListFilterWrites(accountCommands, localChanges)
      ..addNotTakenListener(_onFolderWriteNotTaken);
    commands = OptimisticChatListCommands(
      data: data,
      local: localChanges,
      write: actionLog.write,
      writePinnedOrder: actionLog.writePinnedOrder,
      writeFilter: filterWrites.write,
      policy: policy,
    );
    if (!isArchive) _$stopSettling = actionLog.follow(localChanges);
    dependencies.swipeAction.value.addListener(_onSwipeAction);
  }

  /// The host's parts.
  final ChatListDependencies dependencies;

  /// The folder of the page: the main list, or the archive.
  final ChatFolder folder;

  final ChatListNavigation _navigation;

  /// The chats and the folders as shown.
  late final SyncChatListDataSource data;

  /// The pages, a controller each.
  late final ChatListPages pages;

  /// The folder tabs' edit mode.
  final ChatListFilterTabsEditing editing = ChatListFilterTabsEditing();

  /// The folders' changes on their way to the server; a page over this one
  /// that changes them too hears of those not taken in its place.
  late final ChatListFilterWrites filterWrites;

  /// The commands on whole chats and folders.
  late final ChatListCommands commands;

  /// The user's commands, with what each came to.
  late final ChatListActions actions = ChatListActions(this);

  /// The account's rules.
  late final ChatListActionPolicy policy = ChatListActionPolicy(
    isSaved: (summary) => dependencies.isSaved(summary.chat),
  );

  final List<VoidCallback> _$changeListeners = [];
  final List<ValueChanged<ChatListOutcome>> _$outcomeListeners = [];
  void Function()? _$stopSettling;
  void Function()? _$stopOpens;
  bool _$disposed = false;

  /// Whether this is the archive's own page.
  bool get isArchive => folder == ChatFolder.archive;

  /// The controller of the page shown.
  ChatListController get controller => pages.controller;

  /// Whether the account has folders.
  bool get hasFolders => !data.filters.isEmpty;

  /// Starts reading the chats and following the outbox.
  void start() {
    unawaited(data.load());
    dependencies.unsent.changes.addListener(_syncOutgoing);
    _syncOutgoing();
  }

  /// Frees everything it made, the last first.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$changeListeners.clear();
    _$outcomeListeners.clear();
    _$stopOpens?.call();
    dependencies.unsent.changes.removeListener(_syncOutgoing);
    dependencies.swipeAction.value.removeListener(_onSwipeAction);
    _$stopSettling?.call();
    filterWrites.removeNotTakenListener(_onFolderWriteNotTaken);
    editing.dispose();
    pages.dispose();
    data.dispose();
  }

  // --- Listeners -------------------------------------------------------------

  /// Hears that what the page draws changed.
  void addChangeListener(VoidCallback listener) =>
      _add(_$changeListeners, listener);

  /// Stops [listener] hearing the changes.
  void removeChangeListener(VoidCallback listener) =>
      _$changeListeners.remove(listener);

  /// Hears the outcomes of the commands no caller waits for.
  void addOutcomeListener(ValueChanged<ChatListOutcome> listener) =>
      _add(_$outcomeListeners, listener);

  /// Stops [listener] hearing the outcomes.
  void removeOutcomeListener(ValueChanged<ChatListOutcome> listener) =>
      _$outcomeListeners.remove(listener);

  void _add<T>(List<T> listeners, T listener) {
    if (_$disposed || listeners.contains(listener)) return;
    listeners.add(listener);
  }

  void _onChange(Object? _) => _changed();

  void _changed() {
    for (final listener in List.of(_$changeListeners, growable: false)) {
      listener();
    }
  }

  void _ended(ChatListOutcome outcome) {
    for (final listener in List.of(_$outcomeListeners, growable: false)) {
      listener(outcome);
    }
  }

  // --- The pages -------------------------------------------------------------

  // Every page opens, swipes and reorders alike, for its own scope; only the
  // main list has the archive row.
  ChatListController _newController(ChatListScope scope) {
    final main = scope == ChatListScope.main;
    final controller = ChatListController(
      scope: scope,
      archiveHidden: main && _$archiveRow.isHidden,
      swipeAction: dependencies.swipeAction.value.value,
      onSwipe: (swipe) => _ended(actions.swipe(swipe)),
      onOpen: (summary) {
        opened(summary.chat);
        return _navigation.openChat(summary);
      },
      onOpenArchive: main ? _openArchive : null,
      onReorderPinned: (order) => commands.reorderPinned(order, scope: scope),
    )..addSelectionListener(_onChange);
    if (main) controller.addArchiveListener(_onArchiveRow);
    return controller;
  }

  // The next touch takes the action picked, and the pager takes the drag or
  // gives it up by it.
  void _onSwipeAction() {
    pages.swipeAction = dependencies.swipeAction.value.value;
    _changed();
  }

  void _onFilters(Object? _) {
    pages.showFilters(data.filters);
    _changed();
  }

  void _onFolderWriteNotTaken(AccountCommandOutcome _) =>
      _ended(const ChatListOutcome.denied(ChatListDenial.foldersNotChanged));

  void _onChats(List<ChatSummary> _) {
    if (_closeIfEmptied()) return;
    _changed();
    _openRequested();
  }

  /// Whether a back is the page's own to leave by.
  bool get canLeave =>
      !editing.editing && pages.backStep != ChatListBackStep.allChats;

  /// The system's back: the edit mode ends first, then a folder goes back to
  /// "All chats"; a selection is the list's own.
  void back() {
    if (editing.editing) {
      endEditing();
    } else if (!controller.selecting) {
      pages.back();
    }
  }

  /// Ends the tabs' edit mode; a changed order goes to the server.
  void endEditing() {
    if (editing.finish() case final order?) commands.reorderFilters(order);
  }

  // --- Opening ---------------------------------------------------------------

  /// The chat asked for from outside while the list does not have it yet.
  CachedChatId? _$requested;

  /// [chat] opens, by its row, its preview or a request: marked unread, it
  /// is not any more.
  void opened(CachedChatId chat) {
    _$requested = null;
    commands.clearUnreadMark(chat);
  }

  /// Opens the chats asked for from outside from now on, one asked for
  /// before the list was there first. Once the page is up: a request may
  /// push a page at once.
  void followOpens() {
    if (_$disposed || isArchive || _$stopOpens != null) return;
    data.addPagingListener(_onPaging);
    _$stopOpens = dependencies.opens.listen((chat) {
      _$requested = chat;
      _openRequested();
    });
  }

  void _onPaging(ChatListPaging _) => _openRequested();

  // Over the list: whatever was over it closes first, so back returns to
  // the list.
  void _openRequested() {
    final chat = _$requested;
    if (chat == null) return;
    // As the server has it: a chat the user just deleted still opens.
    final summary = dependencies.chatList.value.firstWhereOrNull(
      (summary) => summary.chat == chat,
    );
    if (summary == null) {
      if (data.paging case ChatListPaging$Loading()) return;
    }
    _$requested = null;
    _navigation.returnToList();
    if (summary == null) return;
    opened(chat);
    unawaited(_navigation.openChat(summary));
  }

  // --- The archive -----------------------------------------------------------

  /// Where the main list's archive row stands.
  ChatListArchiveRow get archiveRow => _$archiveRow;
  ChatListArchiveRow _$archiveRow;

  // Hidden or pinned by its menu, its swipe or a pull: kept on the device.
  void _onArchiveRow(ChatListArchiveRow row) {
    final was = _$archiveRow;
    _$archiveRow = row;
    unawaited(dependencies.archiveHidden.set(row.isHidden));
    _changed();
    if (was == ChatListArchiveRow.pinned && row == ChatListArchiveRow.hidden) {
      _ended(
        const ChatListOutcome.done(ChatListNotice.archiveRow(hidden: true)),
      );
    } else if (was.isHidden && row == ChatListArchiveRow.pinned) {
      _ended(
        const ChatListOutcome.done(ChatListNotice.archiveRow(hidden: false)),
      );
    }
  }

  Future<void> _openArchive() async {
    final unarchived = await _navigation.openArchive();
    if (_$disposed || unarchived == null) return;
    _ended(actions.archived(unarchived, archived: false));
  }

  /// The chats the user took out of the archive on its page.
  final Set<CachedChatId> _$unarchived = {};

  /// Whether the archive's page closed itself: it closes once.
  bool _$closed = false;

  /// Takes [chats] out of the archive on its own page; answers whether that
  /// emptied and closed the page.
  bool unarchive(Set<CachedChatId> chats) {
    // Named before the command: the list follows it at once, and its
    // listener closes an emptied page with every chat taken out.
    _$unarchived.addAll(chats);
    commands.setArchived(chats, archived: false);
    return _closeIfEmptied();
  }

  // An archive emptied by another device stays: the user did not empty it.
  bool _closeIfEmptied() {
    if (_$closed) return true;
    if (_$unarchived.isEmpty || data.chatsIn(ChatFolder.archive).isNotEmpty) {
      return false;
    }
    _$closed = true;
    _navigation.closeArchive({..._$unarchived});
    return true;
  }

  /// Whether the archive's help is due on this page: never shown on the
  /// device, and there are chats to explain. Due, it is marked shown.
  bool takeArchiveHelp() {
    final shown = dependencies.archiveHelpShown;
    if (_$disposed ||
        !isArchive ||
        shown.value.value ||
        data.chatsIn(ChatFolder.archive).isEmpty) {
      return false;
    }
    unawaited(shown.set(true));
    return true;
  }

  // --- Unsent messages -------------------------------------------------------

  /// The chats whose message on its way shows as their top message.
  final Set<ChatId> _$outgoing = {};

  // Each chat's newest message on its way shown in its row's top message's
  // place; one that left is settled (sent: until the server's copy shows)
  // or withdrawn (cancelled: at once).
  void _syncOutgoing() {
    final ChatListDependencies(:unsent, :localChanges) = dependencies;
    final tops = unsent.tops();
    for (final MapEntry(key: chat, value: top) in tops.entries) {
      localChanges.putOutgoing(chat, top);
    }
    for (final chat in _$outgoing.difference(tops.keys.toSet())) {
      if (unsent.wasSent(chat)) {
        localChanges.settleOutgoing(chat);
      } else {
        localChanges.withdrawOutgoing(chat);
      }
    }
    _$outgoing
      ..clear()
      ..addAll(tops.keys);
  }
}
