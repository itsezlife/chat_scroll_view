import 'dart:async';

import 'package:chat_ui/src/chat_list/chat_list_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// The chat list a screen shows: one folder of the headless [ChatList], the
/// archive the main folder sums up in its archive row, and the paging and
/// its failures.
///
/// The chats themselves are the [ChatList]'s: the controller projects the
/// folder shown into [ChatListStateEntity.chats] whenever the list changes
/// (an update the sync applied, a page, the device's copy read), and never
/// orders or patches a chat itself.
///
/// | Call | Phase while it runs | After |
/// | --- | --- | --- |
/// | [load] | processing: the device's copy is read, then a first page when the folder is empty and the server may have more | idle, or failed |
/// | [loadMore] | processing: a page from the server | idle, or failed (asking again is the retry) |
/// | [showFolder] | none: the projection switches | idle |
///
/// One page at a time: a [loadMore] while one runs is dropped. A change of
/// the list while a page runs keeps the phase and updates the data.
///
/// The controller does not own the [ChatList]; the host disposes it after
/// the controller.
final class ChatListController extends StateController<ChatListState> {
  /// The controller of [list], showing [folder].
  ChatListController({
    required ChatList list,
    ChatFolder folder = ChatFolder.main,
  }) : _list = list,
       _archive = ValueListenableBridge(list.folder(ChatFolder.archive)),
       _shown = ValueListenableBridge(list.folder(folder)),
       super(
         initialState: ChatListState.initial(
           data: ChatListStateEntity(folder: folder, hasMore: list.hasMore),
           message: 'Chat list of folder ${folder.value}',
         ),
       ) {
    _shown.addListener(_onChats);
    _archive.addListener(_onChats);
    _onChats();
  }

  final ChatList _list;
  final ValueListenable<List<ChatSummary>> _archive;
  ValueListenable<List<ChatSummary>> _shown;
  final Mutex _pages = Mutex();

  // --- Reading --------------------------------------------------------------

  /// Reads the chat list kept on the device, then a first page from the
  /// server when the folder has no chat and the server may have more.
  Future<void> load() => handle(
    () async {
      setState(
        ChatListState.processing(
          data: state.data,
          message: 'Reading the chat list kept on the device',
        ),
      );
      await _list.load();
      setState(
        ChatListState.processing(
          data: state.data.copyWith(loaded: true, hasMore: _list.hasMore),
          message: 'Chat list read from the device',
        ),
      );
      if (state.data.chats.isEmpty && _list.hasMore) {
        await _page();
      }
      setState(
        ChatListState.idle(
          data: state.data.copyWith(hasMore: _list.hasMore),
          message: 'Chat list loaded: ${state.data.chats.length} chats',
        ),
      );
    },
    error: (error, stackTrace) async {
      setState(
        ChatListState.failed(
          data: state.data.copyWith(loaded: true, hasMore: _list.hasMore),
          message: 'Failed to load the chat list',
          error: error,
        ),
      );
    },
    name: 'load',
  );

  /// Reads the server's next page; dropped while one runs or when the
  /// server has no more. After a failure, calling it again is the retry.
  Future<void> loadMore() {
    if (_pages.locked || !state.data.hasMore) return Future.value();
    return _pages.synchronize(
      () => handle(
        () async {
          setState(
            ChatListState.processing(
              data: state.data,
              message: 'Loading more chats',
            ),
          );
          final added = await _page();
          setState(
            ChatListState.idle(
              data: state.data.copyWith(hasMore: _list.hasMore),
              message: 'Loaded $added more chats',
            ),
          );
        },
        error: (error, stackTrace) async {
          setState(
            ChatListState.failed(
              data: state.data.copyWith(hasMore: _list.hasMore),
              message: 'Failed to load more chats',
              error: error,
            ),
          );
        },
        name: 'loadMore',
      ),
    );
  }

  // The list's own paging is single-flight; the lock above keeps the phase
  // honest for a caller that asks twice.
  Future<int> _page() => _list.loadMore();

  // --- Folders --------------------------------------------------------------

  /// Shows [folder]'s chats in place of the folder shown.
  void showFolder(ChatFolder folder) {
    if (folder == state.data.folder) return;
    _shown.removeListener(_onChats);
    _shown = ValueListenableBridge(_list.folder(folder));
    _shown.addListener(_onChats);
    _commit(
      state.data.copyWith(folder: folder, chats: _shown.value),
      'Showing folder ${folder.value}',
    );
  }

  // --- Projection -----------------------------------------------------------

  void _onChats() => _commit(
    state.data.copyWith(
      chats: _shown.value,
      archived: _archive.value,
      hasMore: _list.hasMore,
    ),
    'Chat list changed',
  );

  // A push keeps a running operation's phase: its own end settles it.
  void _commit(ChatListStateEntity data, String message) {
    if (data == state.data) return;
    setState(
      state.map(
        idle: (_) => ChatListState.idle(data: data, message: message),
        processing: (s) =>
            ChatListState.processing(data: data, message: s.message),
        failed: (s) => ChatListState.failed(
          data: data,
          message: s.message,
          error: s.error,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _shown.removeListener(_onChats);
    _archive.removeListener(_onChats);
    super.dispose();
  }
}
