import 'dart:async';
import 'dart:ui' show Offset;

import 'package:chat_scroll_view/src/chat_list/chat_list_actions.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_archive.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_open_guard.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_scope.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_swipe.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_swipe_policy.dart';
import 'package:chat_scroll_view/src/chat_list/chat_swipe_action.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;
import 'package:flutter/foundation.dart'
    show ValueChanged, VoidCallback, immutable, listEquals;

/// A pinned chat lifted to move among its folder's pinned chats
/// ([ChatListController.lift]): the [chat] and the pinned chats' [order] as
/// they stand now, the lifted one in its new place.
@immutable
final class ChatListReorder {
  /// [chat] lifted, the pinned chats in [order], which began as [initial].
  ChatListReorder({
    required this.chat,
    required List<CachedChatId> order,
    required List<CachedChatId> initial,
  }) : order = List.unmodifiable(order),
       initial = List.unmodifiable(initial);

  /// The lifted chat.
  final CachedChatId chat;

  /// The folder's pinned chats in their order now.
  final List<CachedChatId> order;

  /// Their order when the chat was lifted.
  final List<CachedChatId> initial;

  /// Where the lifted chat is in [order].
  int get index => order.indexOf(chat);

  /// Whether the order differs from [initial].
  bool get moved => !listEquals(order, initial);

  @override
  bool operator ==(Object other) =>
      other is ChatListReorder &&
      other.chat == chat &&
      listEquals(other.order, order) &&
      listEquals(other.initial, initial);

  @override
  int get hashCode =>
      Object.hash(chat, Object.hashAll(order), Object.hashAll(initial));

  @override
  String toString() => 'ChatListReorder($chat at $index)';
}

/// What a back does to a chat list ([ChatListController.backStep]).
enum ChatListBackStep {
  /// Ends the selection (a lifted chat is dropped where it is first); the
  /// page stays.
  endSelection,

  /// Shows "All chats" ([ChatListScope.main]) in place of a filter: a back
  /// on a folder tab other than the first goes to the first.
  allChats,

  /// Nothing of the list's: the back goes on to the page.
  leave,
}

/// What [ChatListController.activate] did with a row's tap.
enum ChatListTapOutcome {
  /// The chat is opening.
  opened,

  /// Selection is on: the chat was selected or unselected.
  toggled,

  /// An open is running; the tap was ignored (the input guard).
  busy,

  /// The controller is disposed.
  ignored,
}

/// The host's handle on a chat list view: what it shows (its scope: a
/// folder or a chat filter), which chat
/// opens on a tap, which chats are selected, and where the list is
/// scrolled. The chat list's counterpart of `ChatScrollController`; the
/// chats themselves are the `ChatListDataSource`'s.
///
/// ## Scope
///
/// [scope] is what the list shows: a folder ([ChatListScope.folder], the
/// main list or the archive) or one of the user's chat filters
/// ([ChatListScope.filter], a folder tab). [showScope] changes it;
/// [showFolder] is its shorthand for a folder. [folder] is the scope's
/// folder, the main list for a filter (a filter's chats come from every
/// folder, and its rows behave as the main list's).
///
/// ## Opening
///
/// [activate] is a row's tap: with selection on it toggles the chat, else it
/// opens it through [onOpen], one at a time ([ChatListOpenGuard]: a tap
/// while an open runs is ignored; an open answering a future keeps the
/// guard until it completes, one answering at once until the end of the
/// frame). [openWith] opens a chat another way under the same guard (a
/// preview expanding). [openArchive] opens the archive through [onOpenArchive] under the
/// same guard.
///
/// ## The archive row
///
/// [archiveRow] is where the main list's archive row stands
/// ([ChatListArchiveRow]): [hideArchive] keeps it above the list's top,
/// [pinArchive] puts it back on top; the view's archive pull
/// [revealArchive]s a hidden row and [concealArchive]s it again once it is
/// scrolled fully away. The host keeps whether the archive is hidden
/// ([ChatListArchiveRow.isHidden]) across launches and gives it back as
/// `archiveHidden`.
///
/// | From | [hideArchive] | [pinArchive] | [revealArchive] | [concealArchive] |
/// | --- | --- | --- | --- | --- |
/// | pinned | hidden | — | — | — |
/// | hidden | — | pinned | shown | — |
/// | shown | hidden | pinned | — | hidden |
///
/// ## Selection
///
/// [hold] is a row's long press: it selects the chat, which turns selection
/// on, and while selection is on flips it as a tap does; [toggle] flips one
/// chat, [clearSelection] ends it. Selection ends by
/// itself when its last chat is unselected.
///
/// ## Moving pinned chats
///
/// While selection is on, a long press on a pinned chat [lift]s it instead
/// of flipping it; the view [moveLifted]s it as the finger goes, within
/// its folder's pinned chats, and [drop]s it when the finger lifts: an
/// order that changed goes to [onReorderPinned] (the host's
/// `ChatListCommands.reorderPinned`). [cancelLift] puts it back. One chat
/// is lifted at a time; a lift while one is lifted, while nothing is
/// selected, while an open runs, or of a chat not pinned is refused.
///
/// | Trigger | Lifted | Selection |
/// | --- | --- | --- |
/// | [lift], selecting, a pinned chat | the chat, its folder's pinned order | kept |
/// | [moveLifted] | moved within the pinned chats (clamped) | kept |
/// | [drop] | none; [onReorderPinned] hears a changed order | kept |
/// | [cancelLift] | none; the order as it was | kept |
/// | [clearSelection], [back] | dropped where it is first | ended |
///
/// ## Swiping a row
///
/// [swipeAction] is the user's one swipe action for the whole list (null:
/// the policy's default). [swipeOf] is what a row offers
/// ([ChatSwipeActionOf]) and [canSwipe] whether it may swipe now: rows
/// swipe one at a time, never while chats are selected or an open runs.
/// The view runs each touch's [ChatListSwipe] session and reports it here:
/// [startSwipe] as the row takes the drag (refused while another swipe
/// runs), [reportSwipe] at each phase, [commitSwipe] when the action is
/// to run (the host's [onSwipe]), and [reportSwipe] with
/// [ChatListSwipePhase.settled] at the end. While a row follows the finger
/// a long press neither selects, lifts nor previews.
///
/// ## Back
///
/// [backStep] is what a back does: with selection on it ends the
/// selection; on a filter it shows "All chats"; else it is the page's. [back] carries it out; a host's page
/// asks it before it pops (the system's back and the selection's close
/// alike).
///
/// ## Scrolling
///
/// [offset] is where the list is scrolled, kept by the view through
/// [correctOffset] (silent: no listener hears it) so that a view built
/// again (the page coming back, the folder switched back) starts where the
/// user left it. [jumpTo] and [scrollToTop] are the host's requests, which
/// the view carries out. [scrolling] is whether the list is moving under
/// the user's finger or a fling, reported by the view ([reportScrolling]):
/// a skin pauses what plays in its rows meanwhile.
///
/// ## Listeners
///
/// Typed channels: registering the same callback twice is a no-op; each is
/// notified from a snapshot, so a listener may add or remove listeners.
///
/// | Channel | Payload | When |
/// | --- | --- | --- |
/// | [addOpenListener] | the chat | an open starts |
/// | [addFolderListener] | the folder | [showFolder] or [showScope] changed [folder] |
/// | [addScopeListener] | the scope | [showScope] or [showFolder] changed it |
/// | [addSelectionListener] | the selected chats | the selection changed |
/// | [addJumpListener] | the offset | [jumpTo] to another offset |
/// | [addScrollToTopListener] | nothing | [scrollToTop] away from the top |
/// | [addScrollingListener] | whether the list moves | [reportScrolling] changed it |
/// | [addReorderListener] | the lifted chat and the order, or null | [lift], [moveLifted] to another place, [drop], [cancelLift] |
/// | [addArchiveListener] | the archive row's state | [hideArchive], [pinArchive], [revealArchive], [concealArchive] changed it |
/// | [addSwipeListener] | the row's swipe, or null | [startSwipe], [reportSwipe] of another phase, its end |
///
/// A call that changes nothing (the folder shown, a jump to [offset], an
/// empty selection cleared) notifies no one. After [dispose] every call is
/// a silent no-op.
final class ChatListController {
  /// A controller showing [folder] (or [scope], which wins when given),
  /// opening chats with [onOpen] and the archive with [onOpenArchive],
  /// starting scrolled to [initialOffset], with the archive row hidden when
  /// [archiveHidden].
  ChatListController({
    this.onOpen,
    this.onOpenArchive,
    this.onReorderPinned,
    this.onSwipe,
    ChatFolder folder = ChatFolder.main,
    ChatListScope? scope,
    double initialOffset = 0,
    bool archiveHidden = false,
    ChatSwipeAction? swipeAction,
  }) : _$scope = scope ?? ChatListScope.folder(folder),
       _$offset = initialOffset,
       _$archiveRow = archiveHidden
           ? ChatListArchiveRow.hidden
           : ChatListArchiveRow.pinned,
       _$swipeAction = swipeAction;

  /// Runs a row's committed swipe: its chat (null for the archive row) and
  /// what it does. Null runs nothing (the swipe listeners still hear it).
  final void Function(ChatListSwipeState swipe)? onSwipe;

  /// Takes a dropped chat's new pinned order (the whole folder's pinned
  /// chats); null for a list whose pinned chats do not move.
  final void Function(List<CachedChatId> order)? onReorderPinned;

  /// Opens a chat; a future keeps other opens off until it completes. Null
  /// opens nothing (the open listeners still hear the tap).
  final FutureOr<void> Function(ChatSummary chat)? onOpen;

  /// Opens the archive; null for a list without an archive row.
  final FutureOr<void> Function()? onOpenArchive;

  final ChatListOpenGuard _$guard = ChatListOpenGuard();
  ChatListScope _$scope;
  final List<ValueChanged<ChatListScope>> _$scopeListeners = [];
  Set<CachedChatId> _$selected = const {};
  double _$offset;
  bool _$scrolling = false;
  bool _$disposed = false;
  ChatListReorder? _$reorder;
  final List<ValueChanged<ChatListReorder?>> _$reorderListeners = [];
  final List<ValueChanged<CachedChatId?>> _$dropTargetListeners = [];

  final List<ValueChanged<ChatSummary>> _$openListeners = [];
  final List<ValueChanged<ChatFolder>> _$folderListeners = [];
  final List<ValueChanged<Set<CachedChatId>>> _$selectionListeners = [];
  final List<ValueChanged<double>> _$jumpListeners = [];
  final List<VoidCallback> _$topListeners = [];
  final List<ValueChanged<bool>> _$scrollingListeners = [];
  ChatListArchiveRow _$archiveRow;
  final List<ValueChanged<ChatListArchiveRow>> _$archiveListeners = [];
  ChatSwipeAction? _$swipeAction;
  ChatListSwipeState? _$swipe;
  final List<ValueChanged<ChatListSwipeState?>> _$swipeListeners = [];

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  // --- Scope ----------------------------------------------------------------

  /// What the list shows.
  ChatListScope get scope => _$scope;

  /// The scope's folder: the main list for a filter.
  ChatFolder get folder => _folderOf(_$scope);

  static ChatFolder _folderOf(ChatListScope scope) => switch (scope) {
    ChatListScope$Folder(:final folder) => folder,
    ChatListScope$Filter() => ChatFolder.main,
  };

  /// Shows [folder]; a folder already shown changes nothing.
  void showFolder(ChatFolder folder) => showScope(ChatListScope.folder(folder));

  /// Shows [scope]; the scope already shown changes nothing. The folder
  /// listeners hear it too when [folder] changes.
  void showScope(ChatListScope scope) {
    if (_$disposed || scope == _$scope) return;
    final before = folder;
    _$scope = scope;
    _notify(_$scopeListeners, scope);
    if (folder != before) _notify(_$folderListeners, folder);
  }

  /// Hears each change of [scope].
  void addScopeListener(ValueChanged<ChatListScope> listener) =>
      _add(_$scopeListeners, listener);

  /// Stops [listener] hearing [scope].
  void removeScopeListener(ValueChanged<ChatListScope> listener) =>
      _$scopeListeners.remove(listener);

  // --- Opening --------------------------------------------------------------

  /// Whether an open runs: taps open nothing until it ends.
  bool get opening => _$guard.busy;

  /// A row's tap on [chat]: toggles it while selection is on, else opens
  /// it (see the class docs).
  ChatListTapOutcome activate(ChatSummary chat) {
    if (_$disposed) return ChatListTapOutcome.ignored;
    if (selecting) {
      toggle(chat.chat);
      return ChatListTapOutcome.toggled;
    }
    final ran = _$guard.run(() {
      _notify(_$openListeners, chat);
      return onOpen?.call(chat);
    });
    return ran ? ChatListTapOutcome.opened : ChatListTapOutcome.busy;
  }

  /// Opens [chat] by [open] in place of [onOpen], under the same guard and
  /// heard by the same open listeners: a chat preview expanding into the
  /// full chat is the one open in flight. Nothing while an open runs
  /// ([ChatListTapOutcome.busy]) or selection is on
  /// ([ChatListTapOutcome.ignored]).
  ChatListTapOutcome openWith(
    ChatSummary chat,
    FutureOr<void> Function() open,
  ) {
    if (_$disposed || selecting || swiping) {
      return ChatListTapOutcome.ignored;
    }
    final ran = _$guard.run(() {
      _notify(_$openListeners, chat);
      return open();
    });
    return ran ? ChatListTapOutcome.opened : ChatListTapOutcome.busy;
  }

  /// The archive row's tap: opens the archive under the same guard as the
  /// chats; answers whether it opened. Nothing while selection is on.
  bool openArchive() {
    final open = onOpenArchive;
    if (_$disposed || open == null || selecting) return false;
    return _$guard.run(open);
  }

  // --- Archive row ----------------------------------------------------------

  /// Where the archive row stands.
  ChatListArchiveRow get archiveRow => _$archiveRow;

  /// Keeps the archive row above the list's top; true when it was pinned
  /// or shown.
  bool hideArchive() => _setArchiveRow(
    ChatListArchiveRow.hidden,
    from: const {ChatListArchiveRow.pinned, ChatListArchiveRow.shown},
  );

  /// Puts the archive row back on top of the list; true when it was hidden
  /// or shown.
  bool pinArchive() => _setArchiveRow(
    ChatListArchiveRow.pinned,
    from: const {ChatListArchiveRow.hidden, ChatListArchiveRow.shown},
  );

  /// A pull revealed the hidden row; true when it was hidden.
  bool revealArchive() => _setArchiveRow(
    ChatListArchiveRow.shown,
    from: const {ChatListArchiveRow.hidden},
  );

  /// The shown row went fully out of view: hidden again; true when it was
  /// shown.
  bool concealArchive() => _setArchiveRow(
    ChatListArchiveRow.hidden,
    from: const {ChatListArchiveRow.shown},
  );

  bool _setArchiveRow(
    ChatListArchiveRow next, {
    required Set<ChatListArchiveRow> from,
  }) {
    if (_$disposed || !from.contains(_$archiveRow)) return false;
    _$archiveRow = next;
    _notify(_$archiveListeners, next);
    return true;
  }

  /// Hears each change of [archiveRow].
  void addArchiveListener(ValueChanged<ChatListArchiveRow> listener) =>
      _add(_$archiveListeners, listener);

  /// Stops [listener] hearing [archiveRow].
  void removeArchiveListener(ValueChanged<ChatListArchiveRow> listener) =>
      _$archiveListeners.remove(listener);

  // --- Selection ------------------------------------------------------------

  /// The selected chats.
  Set<CachedChatId> get selected => _$selected;

  /// Whether selection is on: some chat is selected.
  bool get selecting => _$selected.isNotEmpty;

  /// A row's long press on [chat]: selects it (turning selection on), or,
  /// while selection is on, flips it. True when the selection changed (the
  /// view plays the long press's feedback then); false after [dispose].
  bool hold(ChatSummary chat) {
    if (_$disposed || swiping) return false;
    toggle(chat.chat);
    return true;
  }

  /// Selects [chat] when it is not selected, else unselects it.
  void toggle(CachedChatId chat) {
    if (_$disposed) return;
    _select(
      _$selected.contains(chat)
          ? {..._$selected}.difference({chat})
          : {..._$selected, chat},
    );
  }

  /// Keeps only the selected chats in [present] (the list's chats, after
  /// some left it).
  void retainSelected(Set<CachedChatId> present) {
    if (_$disposed) return;
    final kept = _$selected.intersection(present);
    if (kept.length != _$selected.length) _select(kept);
  }

  /// Ends selection; a lifted chat is dropped where it is first.
  void clearSelection() {
    if (_$disposed || _$selected.isEmpty) return;
    drop();
    _select(const {});
  }

  // --- Moving pinned chats --------------------------------------------------

  /// The lifted chat and the pinned order, or null.
  ChatListReorder? get reorder => _$reorder;

  /// A long press on [chat] while selecting: lifts it among [pinned], its
  /// folder's pinned chats in order, when it is one of them. False when
  /// refused (see the class docs); the view plays the lift's feedback on
  /// true.
  bool lift(CachedChatId chat, List<CachedChatId> pinned) {
    if (_$disposed ||
        !selecting ||
        swiping ||
        _$reorder != null ||
        opening ||
        !pinned.contains(chat)) {
      return false;
    }
    _setReorder(ChatListReorder(chat: chat, order: pinned, initial: pinned));
    return true;
  }

  /// Moves the lifted chat to [index] among the pinned chats, clamped to
  /// them; a place it holds already changes nothing.
  void moveLifted(int index) {
    final reorder = _$reorder;
    if (_$disposed || reorder == null) return;
    final to = index.clamp(0, reorder.order.length - 1);
    if (to == reorder.index) return;
    final order = [...reorder.order]
      ..remove(reorder.chat)
      ..insert(to, reorder.chat);
    _setReorder(
      ChatListReorder(
        chat: reorder.chat,
        order: order,
        initial: reorder.initial,
      ),
    );
  }

  /// Drops the lifted chat where it is: a changed order goes to
  /// [onReorderPinned] and is answered; null when nothing was lifted or
  /// nothing moved.
  List<CachedChatId>? drop() {
    final reorder = _$reorder;
    if (_$disposed || reorder == null) return null;
    // The order goes to the host before the lift ends, so the list shows
    // it from the host's change on and never the old order in between.
    if (reorder.moved) onReorderPinned?.call(reorder.order);
    _setReorder(null);
    return reorder.moved ? reorder.order : null;
  }

  /// Puts the lifted chat back: the order as it was when lifted.
  void cancelLift() {
    if (_$disposed || _$reorder == null) return;
    _setReorder(null);
  }

  void _setReorder(ChatListReorder? next) {
    _$reorder = next;
    _notify(_$reorderListeners, next);
  }

  /// Hears each change of [reorder].
  void addReorderListener(ValueChanged<ChatListReorder?> listener) =>
      _add(_$reorderListeners, listener);

  /// Stops [listener] hearing [reorder].
  void removeReorderListener(ValueChanged<ChatListReorder?> listener) =>
      _$reorderListeners.remove(listener);

  // --- Files dragged over the rows ------------------------------------------

  CachedChatId? _$dropTarget;
  CachedChatId? Function(Offset position)? _$rowAt;

  /// The chat whose row is lit because files dragged over it may be let go
  /// there; null for none.
  CachedChatId? get dropTarget => _$dropTarget;

  /// Lights [chat]'s row, and it alone; null for none.
  void lightDropTarget(CachedChatId? chat) {
    if (_$disposed || chat == _$dropTarget) return;
    _$dropTarget = chat;
    _notify(_$dropTargetListeners, chat);
  }

  /// Hears each change of [dropTarget].
  void addDropTargetListener(ValueChanged<CachedChatId?> listener) =>
      _add(_$dropTargetListeners, listener);

  /// Stops [listener] hearing [dropTarget].
  void removeDropTargetListener(ValueChanged<CachedChatId?> listener) =>
      _$dropTargetListeners.remove(listener);

  /// The chat whose row is at [position] (global) on the screen; null for the
  /// archive row, past the rows, and while no list shows them.
  CachedChatId? chatAt(Offset position) => _$rowAt?.call(position);

  /// Called by the list's skin, which knows where its rows are: [chatAt] asks
  /// [rowAt] until [detachRows].
  void attachRows(CachedChatId? Function(Offset position) rowAt) {
    if (_$disposed) return;
    _$rowAt = rowAt;
  }

  /// Called by the list's skin as it goes, with what it gave [attachRows].
  void detachRows(CachedChatId? Function(Offset position) rowAt) {
    if (_$rowAt == rowAt) _$rowAt = null;
  }

  // --- Swiping a row -------------------------------------------------------

  /// The user's swipe action for the list; null for the policy's default.
  ChatSwipeAction? get swipeAction => _$swipeAction;

  /// Sets the user's swipe action (the host's setting); a row's swipe
  /// already running keeps what it offered.
  set swipeAction(ChatSwipeAction? action) {
    if (_$disposed) return;
    _$swipeAction = action;
  }

  /// The action the list takes under [policy]: the user's, else the
  /// policy's default for an account with or without [filters].
  ChatSwipeAction swipeActionUnder(
    ChatListSwipePolicy policy, {
    bool filters = false,
  }) {
    if (!policy.swipes) return ChatSwipeAction.none;
    return _$swipeAction ?? policy.defaultAction(filters: filters);
  }

  /// What [chat]'s row offers a swipe under [policy] ([ChatSwipeActionOf]);
  /// [place] defaults to the [folder] shown, [filters] says the account has
  /// folders, [actionPolicy] names the saved chat. Null: it does not swipe.
  ChatSwipeOffer? swipeOf(
    ChatSummary chat, {
    required ChatListSwipePolicy policy,
    ChatSwipePlace? place,
    bool filters = false,
    ChatListActionPolicy actionPolicy = const ChatListActionPolicy(),
  }) => ChatSwipeActionOf.chat(
    chat,
    action: swipeActionUnder(policy, filters: filters),
    place:
        place ??
        switch (_$scope) {
          ChatListScope$Filter() => ChatSwipePlace.filter,
          ChatListScope$Folder(folder: ChatFolder.archive) =>
            ChatSwipePlace.archive,
          ChatListScope$Folder() => ChatSwipePlace.main,
        },
    filters: filters,
    policy: actionPolicy,
  );

  /// Why no row may start a swipe now, as far as the controller knows:
  /// chats selected, an open running, a swipe still running.
  Set<ChatListSwipeBlock> get swipeBlocks => {
    if (selecting || _$reorder != null) ChatListSwipeBlock.selecting,
    if (opening) ChatListSwipeBlock.opening,
    if (_$swipe != null) ChatListSwipeBlock.swipeBusy,
  };

  /// Whether [chat]'s row may start a swipe now: it offers one and nothing
  /// blocks it (see [swipeOf] for the arguments).
  bool canSwipe(
    ChatSummary chat, {
    required ChatListSwipePolicy policy,
    ChatSwipePlace? place,
    bool filters = false,
    ChatListActionPolicy actionPolicy = const ChatListActionPolicy(),
  }) =>
      !_$disposed &&
      swipeBlocks.isEmpty &&
      swipeOf(
            chat,
            policy: policy,
            place: place,
            filters: filters,
            actionPolicy: actionPolicy,
          ) !=
          null;

  /// The row's swipe running, or null.
  ChatListSwipeState? get swipe => _$swipe;

  /// Whether a row follows the finger.
  bool get swiping => switch (_$swipe?.phase) {
    ChatListSwipePhase.tracking || ChatListSwipePhase.armed => true,
    _ => false,
  };

  /// [chat]'s row (null: the archive row) took the drag, offering
  /// [offer]: the swipe runs from now, one at a time. False when refused
  /// ([swipeBlocks] not empty); the view then lets the row rest.
  bool startSwipe(CachedChatId? chat, ChatSwipeOffer offer) {
    if (_$disposed || swipeBlocks.isNotEmpty) return false;
    _setSwipe(
      ChatListSwipeState(
        chat: chat,
        offer: offer,
        phase: ChatListSwipePhase.tracking,
      ),
    );
    return true;
  }

  /// The view's report of the running swipe's [phase];
  /// [ChatListSwipePhase.settled] ends it. Nothing without a swipe.
  void reportSwipe(ChatListSwipePhase phase) {
    final swipe = _$swipe;
    if (_$disposed || swipe == null || swipe.phase == phase) return;
    _setSwipe(phase == ChatListSwipePhase.settled ? null : swipe.at(phase));
  }

  /// The running swipe's action is to run: hands it to [onSwipe]. The
  /// archive row's own forms run here first ([hideArchive],
  /// [pinArchive]): the row's state is the controller's. Answers whether
  /// there was a swipe to commit.
  bool commitSwipe() {
    final swipe = _$swipe;
    if (_$disposed || swipe == null) return false;
    if (swipe.chat == null) {
      switch (swipe.offer.form) {
        case ChatSwipeForm.hideArchive:
          hideArchive();
        case ChatSwipeForm.pinArchive:
          pinArchive();
        default:
          break;
      }
    }
    onSwipe?.call(swipe);
    return true;
  }

  void _setSwipe(ChatListSwipeState? next) {
    _$swipe = next;
    _notify(_$swipeListeners, next);
  }

  /// Hears each change of [swipe].
  void addSwipeListener(ValueChanged<ChatListSwipeState?> listener) =>
      _add(_$swipeListeners, listener);

  /// Stops [listener] hearing [swipe].
  void removeSwipeListener(ValueChanged<ChatListSwipeState?> listener) =>
      _$swipeListeners.remove(listener);

  // --- Back -----------------------------------------------------------------

  /// What a back does now.
  ChatListBackStep get backStep => switch (_$scope) {
    _ when selecting => ChatListBackStep.endSelection,
    ChatListScope$Filter() => ChatListBackStep.allChats,
    ChatListScope$Folder() => ChatListBackStep.leave,
  };

  /// Takes a back: carries out [backStep] and answers whether the list
  /// took it (false: the page's to handle).
  bool back() {
    if (_$disposed) return false;
    switch (backStep) {
      case ChatListBackStep.endSelection:
        clearSelection();
        return true;
      case ChatListBackStep.allChats:
        showScope(ChatListScope.main);
        return true;
      case ChatListBackStep.leave:
        return false;
    }
  }

  void _select(Set<CachedChatId> next) {
    _$selected = Set.unmodifiable(next);
    _notify(_$selectionListeners, _$selected);
  }

  // --- Scrolling ------------------------------------------------------------

  /// Where the list is scrolled, in pixels from the top.
  double get offset => _$offset;

  /// Asks the view to show the list at [pixels]; the offset already held
  /// changes nothing.
  void jumpTo(double pixels) {
    if (_$disposed || pixels == _$offset) return;
    _$offset = pixels;
    _notify(_$jumpListeners, pixels);
  }

  /// Asks the view to scroll to the top, animated; nothing when it is
  /// there.
  void scrollToTop() {
    if (_$disposed || _$offset <= 0) return;
    for (final listener in List.of(_$topListeners, growable: false)) {
      listener();
    }
  }

  /// Keeps the view's own offset, silently: no listener hears it. Only the
  /// view calls it, as the user scrolls; a host MUST NOT use it to move the
  /// list.
  void correctOffset(double pixels) {
    if (_$disposed) return;
    _$offset = pixels;
  }

  /// Whether the list moves under the user's finger or a fling.
  bool get scrolling => _$scrolling;

  /// The view's report that the list started or stopped moving.
  void reportScrolling({required bool scrolling}) {
    if (_$disposed || scrolling == _$scrolling) return;
    _$scrolling = scrolling;
    _notify(_$scrollingListeners, scrolling);
  }

  // --- Listeners ------------------------------------------------------------

  /// Hears each open as it starts.
  void addOpenListener(ValueChanged<ChatSummary> listener) =>
      _add(_$openListeners, listener);

  /// Stops [listener] hearing opens.
  void removeOpenListener(ValueChanged<ChatSummary> listener) =>
      _$openListeners.remove(listener);

  /// Hears each change of [folder].
  void addFolderListener(ValueChanged<ChatFolder> listener) =>
      _add(_$folderListeners, listener);

  /// Stops [listener] hearing [folder].
  void removeFolderListener(ValueChanged<ChatFolder> listener) =>
      _$folderListeners.remove(listener);

  /// Hears each change of [selected].
  void addSelectionListener(ValueChanged<Set<CachedChatId>> listener) =>
      _add(_$selectionListeners, listener);

  /// Stops [listener] hearing [selected].
  void removeSelectionListener(ValueChanged<Set<CachedChatId>> listener) =>
      _$selectionListeners.remove(listener);

  /// Hears each [jumpTo].
  void addJumpListener(ValueChanged<double> listener) =>
      _add(_$jumpListeners, listener);

  /// Stops [listener] hearing [jumpTo].
  void removeJumpListener(ValueChanged<double> listener) =>
      _$jumpListeners.remove(listener);

  /// Hears each [scrollToTop].
  void addScrollToTopListener(VoidCallback listener) =>
      _add(_$topListeners, listener);

  /// Stops [listener] hearing [scrollToTop].
  void removeScrollToTopListener(VoidCallback listener) =>
      _$topListeners.remove(listener);

  /// Hears each change of [scrolling].
  void addScrollingListener(ValueChanged<bool> listener) =>
      _add(_$scrollingListeners, listener);

  /// Stops [listener] hearing [scrolling].
  void removeScrollingListener(ValueChanged<bool> listener) =>
      _$scrollingListeners.remove(listener);

  void _add<T>(List<T> listeners, T listener) {
    if (_$disposed || listeners.contains(listener)) return;
    listeners.add(listener);
  }

  void _notify<T>(List<ValueChanged<T>> listeners, T value) {
    for (final listener in List.of(listeners, growable: false)) {
      listener(value);
    }
  }

  /// Drops every listener; later calls are silent no-ops. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$openListeners.clear();
    _$folderListeners.clear();
    _$scopeListeners.clear();
    _$selectionListeners.clear();
    _$jumpListeners.clear();
    _$topListeners.clear();
    _$scrollingListeners.clear();
    _$reorderListeners.clear();
    _$archiveListeners.clear();
    _$swipeListeners.clear();
    _$dropTargetListeners.clear();
    _$rowAt = null;
    _$dropTarget = null;
    _$reorder = null;
    _$swipe = null;
  }
}
