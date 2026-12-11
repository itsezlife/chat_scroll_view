import 'dart:async';

import 'package:chat_scroll_view/src/chat_list/chat_list_local_changes.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_scope.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFilters, ChatFolder, ChatList, ChatSummary;
import 'package:flutter/foundation.dart' show ValueChanged, listEquals;
import 'package:meta/meta.dart';

/// How far a [ChatListDataSource] has read the server's chat list.
@immutable
sealed class ChatListPaging {
  const ChatListPaging._();

  /// Nothing being read; asking for more may bring more.
  const factory ChatListPaging.idle() = ChatListPaging$Idle;

  /// The device's copy or a page is being read.
  const factory ChatListPaging.loading() = ChatListPaging$Loading;

  /// The last read failed with [error]; asking again is the retry.
  const factory ChatListPaging.failed(Object error) = ChatListPaging$Failed;
}

/// See [ChatListPaging.idle].
final class ChatListPaging$Idle extends ChatListPaging {
  /// See [ChatListPaging.idle].
  const ChatListPaging$Idle() : super._();

  @override
  bool operator ==(Object other) => other is ChatListPaging$Idle;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'ChatListPaging.idle';
}

/// See [ChatListPaging.loading].
final class ChatListPaging$Loading extends ChatListPaging {
  /// See [ChatListPaging.loading].
  const ChatListPaging$Loading() : super._();

  @override
  bool operator ==(Object other) => other is ChatListPaging$Loading;

  @override
  int get hashCode => 1;

  @override
  String toString() => 'ChatListPaging.loading';
}

/// See [ChatListPaging.failed].
final class ChatListPaging$Failed extends ChatListPaging {
  /// See [ChatListPaging.failed].
  const ChatListPaging$Failed(this.error) : super._();

  /// What failed.
  final Object error;

  @override
  bool operator ==(Object other) =>
      other is ChatListPaging$Failed && identical(other.error, error);

  @override
  int get hashCode => identityHashCode(error);

  @override
  String toString() => 'ChatListPaging.failed(${error.runtimeType})';
}

/// The chat list's data for a list view: every chat's summary in
/// [ChatSummary.order], the user's chat filters, the chats of one scope (a
/// folder or a filter, [chatsOf]), and how far the server's list has been
/// read. The chat list's counterpart of the chat's
/// `ChatDataSource`: the data, its fetch contract and its notifications;
/// navigation, selection and opening are the `ChatListController`'s.
///
/// ## Fetch contract (a subclass implements)
///
/// | Member | Does |
/// | --- | --- |
/// | [readCached] | reads the device's copy of the list, before any network, and [putChats] it |
/// | [readPage] | reads the server's next page, [putChats] what it brings, answers whether the server may have more |
///
/// A subclass that is told of changes by someone else (an account sync
/// engine) [putChats] and [putFilters] them as they come; the order, the
/// scopes' views and the notifications are this class's.
///
/// ## Reading
///
/// [load] reads the device's copy once (a second call answers the first's
/// future), then a first page when the list is empty and the server may have
/// more. [loadMore] reads one page; it is dropped while a read runs or when
/// the server has no more, and after a failure asking again is the retry.
/// [paging] says which of these holds.
///
/// ## Listeners
///
/// Typed channels, each registered once (adding the same callback twice is
/// a no-op), each notified from a snapshot (a listener may add or remove
/// listeners while it runs):
///
/// | Channel | Payload | When |
/// | --- | --- | --- |
/// | [addChatsListener] | every chat, in order | the list changed (an equal list does not notify) |
/// | [addPagingListener] | the new [ChatListPaging] | the read state changed |
/// | [addFiltersListener] | the user's chat filters | the filters changed (equal filters do not notify) |
///
/// After [dispose] every mutation is a silent no-op and the listeners are
/// gone.
abstract class ChatListDataSource {
  List<ChatSummary> _$chats = const [];
  final Map<ChatListScope, List<ChatSummary>> _$scopes = {};
  ChatFilters _$filters = ChatFilters.empty;
  final List<ValueChanged<ChatFilters>> _$filtersListeners = [];
  ChatListPaging _$paging = const ChatListPaging.idle();
  bool _$loaded = false;
  bool _$hasMore = true;
  bool _$disposed = false;
  Future<void>? _$loading;
  Future<void>? _$paging$Future;
  final List<ValueChanged<List<ChatSummary>>> _$chatsListeners = [];
  final List<ValueChanged<ChatListPaging>> _$pagingListeners = [];

  // --- Fetch contract (a subclass implements) --------------------------------

  /// Reads the device's copy of the list and [putChats] it.
  @protected
  Future<void> readCached();

  /// Reads the server's page after the last one read, [putChats] what it
  /// brings and answers whether the server may have more. Throws as the
  /// server fails.
  @protected
  Future<bool> readPage();

  // --- The chats -------------------------------------------------------------

  /// Every chat, in [ChatSummary.order].
  List<ChatSummary> get chats => _$chats;

  /// The chats of [folder], in order.
  List<ChatSummary> chatsIn(ChatFolder folder) =>
      chatsOf(ChatListScope.folder(folder));

  /// The chats [scope] shows, in its order ([ChatListScope.select]: a
  /// filter's chats carry its own pinned ranks). Cached until [chats] or
  /// [filters] change.
  List<ChatSummary> chatsOf(ChatListScope scope) => _$scopes.putIfAbsent(
    scope,
    () => List.unmodifiable(scope.select(_$chats, _$filters)),
  );

  /// The user's chat filters, in the order of their tabs.
  ChatFilters get filters => _$filters;

  /// The summary of [chat], or null when the list does not have it.
  ChatSummary? chatOf(CachedChatId chat) {
    for (final summary in _$chats) {
      if (summary.chat == chat) return summary;
    }
    return null;
  }

  /// Whether the device's copy was read: before it, an empty [chats] means
  /// not known yet, not none.
  bool get loaded => _$loaded;

  /// Whether the server may have chats past the pages read.
  bool get hasMore => _$hasMore;

  /// What is being read, or the last read's failure.
  ChatListPaging get paging => _$paging;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  /// Replaces every chat with [all], put in order. Notifies the chats
  /// listeners unless the ordered list equals the current one. Silent after
  /// [dispose].
  @protected
  void putChats(Iterable<ChatSummary> all) {
    if (_$disposed) return;
    final sorted = List<ChatSummary>.of(all)..sort(ChatSummary.compare);
    final next = List<ChatSummary>.unmodifiable(sorted);
    if (listEquals(next, _$chats)) return;
    _$chats = next;
    _$scopes.clear();
    for (final listener in List.of(_$chatsListeners, growable: false)) {
      listener(next);
    }
  }

  /// Replaces the user's chat filters with [next]. Notifies the filters
  /// listeners unless they equal the current ones. Silent after [dispose].
  @protected
  void putFilters(ChatFilters next) {
    if (_$disposed || next == _$filters) return;
    _$filters = next;
    _$scopes.removeWhere(
      (scope, _) => switch (scope) {
        ChatListScope$Filter() => true,
        ChatListScope$Folder() => false,
      },
    );
    for (final listener in List.of(_$filtersListeners, growable: false)) {
      listener(next);
    }
  }

  /// Sets whether the server may have more, for a subclass told of it
  /// outside [readPage].
  @protected
  set hasMore(bool value) => _$hasMore = value;

  // --- Reading ---------------------------------------------------------------

  /// Reads the device's copy, then a first page when the list is empty and
  /// the server may have more. Once; a second call answers the first's
  /// future. A failure is [paging]'s, not thrown.
  Future<void> load() => _$loading ??= _load();

  Future<void> _load() async {
    if (_$disposed) return;
    _setPaging(const ChatListPaging.loading());
    try {
      await readCached();
      _$loaded = true;
      if (_$chats.isEmpty && _$hasMore && !_$disposed) {
        _$hasMore = await readPage();
      }
      _setPaging(const ChatListPaging.idle());
    } on Object catch (error) {
      _$loaded = true;
      _setPaging(ChatListPaging.failed(error));
    }
  }

  /// Reads the server's next page; dropped while a read runs, before
  /// [load], or when the server has no more. A failure is [paging]'s.
  Future<void> loadMore() {
    if (_$disposed || !_$loaded || !_$hasMore) return Future.value();
    if (_$paging case ChatListPaging$Loading()) {
      return _$paging$Future ?? Future.value();
    }
    return _$paging$Future ??= _loadMore().whenComplete(
      () => _$paging$Future = null,
    );
  }

  Future<void> _loadMore() async {
    _setPaging(const ChatListPaging.loading());
    try {
      _$hasMore = await readPage();
      _setPaging(const ChatListPaging.idle());
    } on Object catch (error) {
      _setPaging(ChatListPaging.failed(error));
    }
  }

  void _setPaging(ChatListPaging next) {
    if (_$disposed || next == _$paging) return;
    _$paging = next;
    for (final listener in List.of(_$pagingListeners, growable: false)) {
      listener(next);
    }
  }

  // --- Listeners -------------------------------------------------------------

  /// Hears every change of [chats]. Adding the same callback twice is a
  /// no-op.
  void addChatsListener(ValueChanged<List<ChatSummary>> listener) {
    if (_$disposed || _$chatsListeners.contains(listener)) return;
    _$chatsListeners.add(listener);
  }

  /// Stops [listener] hearing [chats].
  void removeChatsListener(ValueChanged<List<ChatSummary>> listener) =>
      _$chatsListeners.remove(listener);

  /// Hears every change of [paging]. Adding the same callback twice is a
  /// no-op.
  void addPagingListener(ValueChanged<ChatListPaging> listener) {
    if (_$disposed || _$pagingListeners.contains(listener)) return;
    _$pagingListeners.add(listener);
  }

  /// Stops [listener] hearing [paging].
  void removePagingListener(ValueChanged<ChatListPaging> listener) =>
      _$pagingListeners.remove(listener);

  /// Hears every change of [filters]. Adding the same callback twice is a
  /// no-op.
  void addFiltersListener(ValueChanged<ChatFilters> listener) {
    if (_$disposed || _$filtersListeners.contains(listener)) return;
    _$filtersListeners.add(listener);
  }

  /// Stops [listener] hearing [filters].
  void removeFiltersListener(ValueChanged<ChatFilters> listener) =>
      _$filtersListeners.remove(listener);

  /// Drops the listeners; every later mutation is a silent no-op.
  /// Idempotent. A subclass releases what it follows and calls this.
  @mustCallSuper
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$chatsListeners.clear();
    _$pagingListeners.clear();
    _$filtersListeners.clear();
  }
}

/// The chat list kept by account sync: a [ChatListDataSource] over the
/// headless [ChatList] (the sync engine's writer), which it follows.
///
/// [readCached] is the list's read of the device's copy, [readPage] its
/// next page from the server (the chats it adds are handed to the engine to
/// store); every change the engine commits arrives through the list.
///
/// With [local], the user's changes the server has not confirmed yet show
/// over the list's summaries (`ChatListLocalChanges.apply`): a chat read,
/// pinned or deleted moves at once; and over its chat filters
/// (`ChatListLocalChanges.applyFilters`): a filter saved, deleted, reordered
/// or pinned in shows at once.
///
/// It owns neither the [ChatList] nor [local]: the host disposes them after
/// this.
final class SyncChatListDataSource extends ChatListDataSource {
  /// The data source of [list], with [local]'s changes over it.
  SyncChatListDataSource(this.list, {this.local}) {
    list.addListener(_follow);
    list.filters.addListener(_show);
    local?.addListener(_show);
    _show();
  }

  /// The headless list followed.
  final ChatList list;

  /// The changes shown over [list]'s summaries; null for none.
  final ChatListLocalChanges? local;

  void _follow() {
    hasMore = list.hasMore;
    _show();
  }

  void _show() {
    putFilters(switch (local) {
      final local? => local.applyFilters(list.filters.value),
      null => list.filters.value,
    });
    putChats(switch (local) {
      final local? => local.apply(list.value),
      null => list.value,
    });
  }

  @override
  @protected
  Future<void> readCached() => list.load();

  @override
  @protected
  Future<bool> readPage() async {
    await list.loadMore();
    return list.hasMore;
  }

  @override
  void dispose() {
    if (isDisposed) return;
    list.removeListener(_follow);
    list.filters.removeListener(_show);
    local?.removeListener(_show);
    super.dispose();
  }
}
