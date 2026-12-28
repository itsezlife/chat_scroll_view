import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/feed/account_feed.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart';

/// The in-process server as one that keeps no update log ([AccountFeed]): a
/// second face of the account [SyncSource$Fake] has, over the same chats.
///
/// Each change goes out as the log tells it, its number left off; one made
/// while the feed is down is told to nobody. The snapshots are the log's own
/// requests, so they go the way of every other (`ChatServerRequests`).
final class AccountFeed$Fake implements AccountFeed {
  /// The account of [_log], the bodies of whose rows [_history] reads.
  const AccountFeed$Fake(this._log, this._history);

  final SyncSource$Fake _log;
  final ChatHistoryRemote _history;

  static const ChatMessageCacheCodec _rows = ChatMessageCacheCodec();

  @override
  void Function() follow({
    required void Function(SyncUpdate event) onEvent,
    required void Function({required bool up}) onLink,
  }) {
    void onLive() => onLink(up: _log.live.value);
    _log.live.addListener(onLive);
    final stop = _log.listen(
      onBatch: (batch) => batch.updates.map(_told).forEach(onEvent),
      onResubscribed: () {},
    );
    if (_log.live.value) onLive();
    return () {
      _log.live.removeListener(onLive);
      stop();
    };
  }

  // A message goes out as the chat's history answers it: the log's rows have
  // the server's own stored form.
  SyncUpdate _told(SyncUpdate update) => switch (update) {
    SyncUpdate$NewMessage(
      :final chat,
      :final message,
      :final preview,
      :final outgoing,
      :final clientMessageId,
      :final mentionsMe,
      :final silent,
      :final unreadCount,
    ) =>
      SyncUpdate.newMessage(
        chat,
        _rowOf(message),
        preview: preview,
        outgoing: outgoing,
        clientMessageId: clientMessageId,
        mentionsMe: mentionsMe,
        silent: silent,
        unreadCount: unreadCount,
      ),
    SyncUpdate$EditMessage(:final chat, :final message, :final preview) =>
      SyncUpdate.editMessage(chat, _rowOf(message), preview: preview),
    _ => update,
  };

  // Whether its media was opened is the row's own, not its body's.
  CachedMessage _rowOf(CachedMessage row) {
    final told = _rows.encode(_history.rowOf(row));
    return row.contentOpened
        ? told.withContentOpened(at: row.contentOpenedAt)
        : told;
  }

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) =>
      _log.chats(limit: limit, after: after);

  @override
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) =>
      _log.chatsById(ids);

  @override
  Future<ChatFilters> filters() => _log.filters();
}
