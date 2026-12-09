import 'dart:async';

import 'package:chat_scroll_view/src/chat_list/chat_list_open_guard.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;
import 'package:flutter/foundation.dart' show ValueChanged, VoidCallback;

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

/// The host's handle on a chat list view: which folder it shows, which chat
/// opens on a tap, which chats are selected, and where the list is
/// scrolled. The chat list's counterpart of `ChatScrollController`; the
/// chats themselves are the `ChatListDataSource`'s.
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
/// ## Selection
///
/// [hold] is a row's long press: it selects the chat, which turns selection
/// on, and while selection is on flips it as a tap does; [toggle] flips one
/// chat, [clearSelection] ends it. Selection ends by
/// itself when its last chat is unselected.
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
/// | [addFolderListener] | the folder | [showFolder] changed it |
/// | [addSelectionListener] | the selected chats | the selection changed |
/// | [addJumpListener] | the offset | [jumpTo] to another offset |
/// | [addScrollToTopListener] | nothing | [scrollToTop] away from the top |
/// | [addScrollingListener] | whether the list moves | [reportScrolling] changed it |
///
/// A call that changes nothing (the folder shown, a jump to [offset], an
/// empty selection cleared) notifies no one. After [dispose] every call is
/// a silent no-op.
final class ChatListController {
  /// A controller showing [folder], opening chats with [onOpen] and the
  /// archive with [onOpenArchive], starting scrolled to [initialOffset].
  ChatListController({
    this.onOpen,
    this.onOpenArchive,
    ChatFolder folder = ChatFolder.main,
    double initialOffset = 0,
  }) : _$folder = folder,
       _$offset = initialOffset;

  /// Opens a chat; a future keeps other opens off until it completes. Null
  /// opens nothing (the open listeners still hear the tap).
  final FutureOr<void> Function(ChatSummary chat)? onOpen;

  /// Opens the archive; null for a list without an archive row.
  final FutureOr<void> Function()? onOpenArchive;

  final ChatListOpenGuard _$guard = ChatListOpenGuard();
  ChatFolder _$folder;
  Set<CachedChatId> _$selected = const {};
  double _$offset;
  bool _$scrolling = false;
  bool _$disposed = false;

  final List<ValueChanged<ChatSummary>> _$openListeners = [];
  final List<ValueChanged<ChatFolder>> _$folderListeners = [];
  final List<ValueChanged<Set<CachedChatId>>> _$selectionListeners = [];
  final List<ValueChanged<double>> _$jumpListeners = [];
  final List<VoidCallback> _$topListeners = [];
  final List<ValueChanged<bool>> _$scrollingListeners = [];

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  // --- Folder ---------------------------------------------------------------

  /// The folder shown.
  ChatFolder get folder => _$folder;

  /// Shows [folder]; a folder already shown changes nothing.
  void showFolder(ChatFolder folder) {
    if (_$disposed || folder == _$folder) return;
    _$folder = folder;
    _notify(_$folderListeners, folder);
  }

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
    if (_$disposed || selecting) return ChatListTapOutcome.ignored;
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

  // --- Selection ------------------------------------------------------------

  /// The selected chats.
  Set<CachedChatId> get selected => _$selected;

  /// Whether selection is on: some chat is selected.
  bool get selecting => _$selected.isNotEmpty;

  /// A row's long press on [chat]: selects it (turning selection on), or,
  /// while selection is on, flips it. True when the selection changed (the
  /// view plays the long press's feedback then); false after [dispose].
  bool hold(ChatSummary chat) {
    if (_$disposed) return false;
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

  /// Ends selection.
  void clearSelection() {
    if (_$disposed || _$selected.isEmpty) return;
    _select(const {});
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
    _$selectionListeners.clear();
    _$jumpListeners.clear();
    _$topListeners.clear();
    _$scrollingListeners.clear();
  }
}
