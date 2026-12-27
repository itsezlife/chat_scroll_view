import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/sync_update.dart';

/// The chat list's rule for each kind of [SyncUpdate]: how one update
/// changes the summaries it names.
///
/// | Update | Chat in the list | Chat not in the list |
/// | --- | --- | --- |
/// | `newMessage`, incoming | top = it when newer than the top; unread = the server's count, else one more when newer and past the read mark; a mention past the read mark adds one | fetched |
/// | `newMessage`, outgoing | top = it when newer; unread untouched; draft cleared | fetched |
/// | `editMessage` | the top's preview when it is the top | fetched |
/// | `deleteMessages` | top = the server's new one when the top went; the server's counts when given | fetched |
/// | `messageReactions` | nothing: a reaction is no top message and moves no chat | nothing |
/// | `contentOpened` | the top's preview is opened when it is among them: gone, or counted down, when it goes once opened | nothing |
/// | `readInbox` | read mark raised; unread = the server's count; mentions no more than that; the manual unread mark cleared when nothing is unread; the unread reactions stay (they are read by message, not by a mark) | fetched |
/// | `readOutbox` | read outbox mark raised | fetched |
/// | `chatSummary` | replaced | added |
/// | `chatRemoved` | removed | nothing |
/// | `pinnedOrder` | rank = place in the order, or unpinned | the named ones fetched |
/// | `draft` | draft set or cleared | fetched |
/// | `chatTooLong` | fetched again (its counters cannot be derived) | fetched |
/// | `unknown` | nothing | nothing |
///
/// Order is never stored: each summary computes its own [ChatSummary.order],
/// so a list sorted after the patch is in place.
///
/// A chat the list does not have is never invented from a partial update:
/// it is named in [toFetch] and its summary asked of the server (by id),
/// which knows its counters. The same goes for a chat whose counters the
/// update says cannot be derived.
///
/// An accumulator for one write: [apply] the updates in log order, then
/// read [chats], [upserted], [removed] and [toFetch].
final class ChatListPatch {
  /// A patch over [chats]; the map is copied, never changed.
  ChatListPatch(Map<CachedChatId, ChatSummary> chats) : _$chats = {...chats};

  final Map<CachedChatId, ChatSummary> _$chats;
  final Set<CachedChatId> _$upserted = {};
  final Set<CachedChatId> _$removed = {};
  final Set<CachedChatId> _$toFetch = {};

  /// Every summary after the updates applied so far.
  Map<CachedChatId, ChatSummary> get chats => Map.unmodifiable(_$chats);

  /// The chats whose summary changed or was added.
  Iterable<ChatSummary> get upserted => [
    for (final chat in _$upserted) _$chats[chat]!,
  ];

  /// The chats taken out of the list.
  Set<CachedChatId> get removed => Set.unmodifiable(_$removed);

  /// The chats to ask the server for by id: named by an update but not in
  /// the list, or with counters the device cannot derive.
  Set<CachedChatId> get toFetch => Set.unmodifiable(_$toFetch);

  /// Applies [update] (see the class table).
  void apply(SyncUpdate update) {
    switch (update) {
      case SyncUpdate$NewMessage(:final chat):
        _patch(chat, (summary) => _newMessage(summary, update));
      case SyncUpdate$EditMessage(:final chat, :final message, :final preview):
        _patch(chat, (summary) {
          final top = summary.topMessage;
          if (top == null || top.id != message.id) return summary;
          return _copy(
            summary,
            topMessage: () => ChatTopMessage(
              id: top.id,
              sender: message.sender,
              date: top.date,
              preview: preview,
              outgoing: top.outgoing,
            ),
          );
        });
      case SyncUpdate$DeleteMessages(
        :final chat,
        :final topChanged,
        :final newTop,
        :final unreadCount,
        :final unreadMentions,
      ):
        _patch(
          chat,
          (summary) => _copy(
            summary,
            topMessage: topChanged ? () => newTop : null,
            unreadCount: unreadCount,
            unreadMentions: unreadMentions,
          ),
        );
      case SyncUpdate$ReadInbox(:final chat, :final maxId, :final stillUnread):
        _patch(chat, (summary) {
          if (maxId < summary.readInboxMaxId) return summary;
          final nothingUnread = stillUnread == 0;
          return _copy(
            summary,
            readInboxMaxId: maxId,
            unreadCount: stillUnread,
            // Mentions are among the unread messages, so never more of them.
            unreadMentions: summary.unreadMentions < stillUnread
                ? summary.unreadMentions
                : stillUnread,
            markedUnread: nothingUnread ? false : null,
          );
        });
      case SyncUpdate$ReadOutbox(:final chat, :final maxId):
        _patch(
          chat,
          (summary) => maxId <= summary.readOutboxMaxId
              ? summary
              : _copy(summary, readOutboxMaxId: maxId),
        );
      case SyncUpdate$ChatSummary(:final summary):
        _put(summary);
      case SyncUpdate$ChatRemoved(:final chat):
        if (_$chats.remove(chat) != null) _$removed.add(chat);
        _$upserted.remove(chat);
        _$toFetch.remove(chat);
      case SyncUpdate$PinnedOrder(:final chats):
        final ranks = <CachedChatId, int>{
          for (final (rank, chat) in chats.indexed) chat: rank,
        };
        for (final summary in [..._$chats.values]) {
          final rank = ranks[summary.chat];
          if (summary.pinnedRank != rank) {
            _put(_copy(summary, pinnedRank: () => rank));
          }
        }
        for (final chat in ranks.keys) {
          if (!_$chats.containsKey(chat)) _$toFetch.add(chat);
        }
      case SyncUpdate$Draft(:final chat, :final draft):
        _patch(chat, (summary) => _copy(summary, draft: () => draft));
      case SyncUpdate$ChatTooLong(:final chat):
        _$toFetch.add(chat);
      case SyncUpdate$ContentOpened(:final chat, :final ids, :final at):
        if (_$chats[chat] case final summary?) {
          final spent = _opened(summary, ids, at);
          if (spent != summary) _put(spent);
        }
      // Not the list's: the engine writes a message's reactions to its row
      // and the filters as they come; the notification settings go to their
      // own store.
      case SyncUpdate$MessageReactions() ||
          SyncUpdate$Filters() ||
          SyncUpdate$NotifySettings() ||
          SyncUpdate$Unknown():
        break;
    }
  }

  static ChatSummary _opened(
    ChatSummary summary,
    Iterable<int> ids,
    DateTime? at,
  ) {
    final top = summary.topMessage;
    if (top == null || !ids.contains(top.id)) return summary;
    final preview = top.preview.toOpened(at: at);
    if (identical(preview, top.preview)) return summary;
    return _copy(
      summary,
      topMessage: () => ChatTopMessage(
        id: top.id,
        sender: top.sender,
        date: top.date,
        preview: preview,
        outgoing: top.outgoing,
      ),
    );
  }

  ChatSummary _newMessage(ChatSummary summary, SyncUpdate$NewMessage update) {
    final SyncUpdate$NewMessage(:message, :outgoing, :mentionsMe) = update;
    final top = summary.topMessage;
    final newer = top == null || message.id > top.id;
    final unseen = newer && message.id > summary.readInboxMaxId;
    return _copy(
      summary,
      topMessage: newer ? () => update.top : null,
      unreadCount: outgoing
          ? null
          : update.unreadCount ?? (unseen ? summary.unreadCount + 1 : null),
      unreadMentions: !outgoing && mentionsMe && unseen
          ? summary.unreadMentions + 1
          : null,
      draft: outgoing ? () => null : null,
    );
  }

  void _patch(
    CachedChatId chat,
    ChatSummary Function(ChatSummary summary) change,
  ) {
    final summary = _$chats[chat];
    if (summary == null) {
      _$toFetch.add(chat);
      return;
    }
    final changed = change(summary);
    if (changed != summary) _put(changed);
  }

  void _put(ChatSummary summary) {
    _$chats[summary.chat] = summary;
    _$upserted.add(summary.chat);
    _$removed.remove(summary.chat);
  }

  // A field given as null keeps the summary's own; a nullable field takes a
  // function so that null can be set too.
  static ChatSummary _copy(
    ChatSummary summary, {
    ChatTopMessage? Function()? topMessage,
    int? unreadCount,
    int? unreadMentions,
    int? readInboxMaxId,
    int? readOutboxMaxId,
    bool? markedUnread,
    int? Function()? pinnedRank,
    ChatDraft? Function()? draft,
  }) => summary.copyWith(
    topMessage: topMessage,
    unreadCount: unreadCount,
    unreadMentions: unreadMentions,
    readInboxMaxId: readInboxMaxId,
    readOutboxMaxId: readOutboxMaxId,
    markedUnread: markedUnread,
    pinnedRank: pinnedRank,
    draft: draft,
  );
}
