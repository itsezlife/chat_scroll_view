import 'dart:convert';

import 'package:account_cache_drift/account_cache.drift.dart'
    show
        ChatFilterRow,
        ChatFilterTableCompanion,
        ChatSummariesCompanion,
        ChatSummaryRow,
        SyncStateTableCompanion;
import 'package:account_cache_drift/src/account_cache_tables.dart';
import 'package:account_cache_drift/src/chat_summary_codec.dart';
import 'package:account_cache_drift/src/drift_message_cache.dart';
import 'package:content_model/content_model.dart';
import 'package:drift/drift.dart';

/// The drift-backed [SyncStore]: the sync state in `sync_state`, the chat
/// list in `chat_summaries`, the user's chat filters in `chat_filters`, and
/// the messages in the [DriftMessageCache]
/// ([messages]) over the same tables of `account_cache.drift`, inside the
/// host's own database.
///
/// The host owns the database as it does for the message cache: it includes
/// `account_cache.drift`, opens, migrates (through `AccountCacheMigration`)
/// and closes it. The store never reads, clears or drops a table that is not
/// the account cache's; the outbox's journals stay whatever happens here.
///
/// [apply] writes the message rows, their reactions and opened flags, the
/// summaries and the state in one transaction, so the stored state never vouches for rows that are not
/// there. [reset] empties every table of the group in one transaction.
final class DriftSyncStore implements SyncStore {
  /// A store over the tables [database] includes, with its own
  /// [DriftMessageCache] over the same database.
  DriftSyncStore(GeneratedDatabase database)
    : _db = database,
      _t = AccountCacheTables(database),
      messages = DriftMessageCache(database);

  final GeneratedDatabase _db;
  final AccountCacheTables _t;

  @override
  final DriftMessageCache messages;

  /// The key of the one `sync_state` row.
  static const int _stateRow = 0;

  static const ChatTopMessageCodec _topMessageCodec = ChatTopMessageCodec();
  static const ChatDraftCodec _draftCodec = ChatDraftCodec();

  @override
  Future<SyncState?> readState() async {
    final row = await (_db.select(
      _t.syncStateTable,
    )..where((s) => s.id.equals(_stateRow))).getSingleOrNull();
    return switch (row) {
      null => null,
      final row => SyncState(
        pts: row.pts,
        date: DateTime.fromMicrosecondsSinceEpoch(row.serverDate, isUtc: true),
      ),
    };
  }

  /// Sorted here, by [ChatSummary.order], rather than by `ORDER BY`: the
  /// order compares chat ids as Dart strings do (UTF-16 code units), which
  /// SQLite's byte order does not match for every id, and the list is read
  /// whole anyway.
  @override
  Future<List<ChatSummary>> readChats() async {
    final rows = await _db.select(_t.chatSummaries).get();
    return [for (final row in rows) _summary(row)]..sort(ChatSummary.compare);
  }

  @override
  Future<ChatFilters> readFilters() async {
    final rows = await (_db.select(
      _t.chatFilterTable,
    )..orderBy([(f) => OrderingTerm.asc(f.position)])).get();
    return ChatFilters([for (final row in rows) _filter(row)]);
  }

  @override
  Future<void> apply(SyncApplication application) => _db.transaction(() async {
    // The message cache's own calls run in savepoints of this transaction:
    // a failure anywhere below rolls all of it back.
    for (final MapEntry(key: chat, value: rows) in application.puts.entries) {
      await messages.put(chat, rows);
    }
    for (final MapEntry(key: chat, value: ids) in application.deletes.entries) {
      await messages.delete(chat, ids);
    }
    for (final MapEntry(key: chat, value: pictures)
        in application.reactions.entries) {
      await messages.putReactions(chat, pictures);
    }
    for (final MapEntry(key: chat, value: times)
        in application.opened.entries) {
      for (final MapEntry(key: at, value: ids) in _byTime(times).entries) {
        await messages.markOpened(chat, ids, at: at);
      }
    }
    for (final chat in application.removedChats) {
      await (_db.delete(
        _t.chatSummaries,
      )..where((s) => s.chatId.equals(chat))).go();
      await messages.clearChat(chat);
    }
    if (application.chats.isNotEmpty) {
      await _db.batch(
        (batch) => batch.insertAllOnConflictUpdate(_t.chatSummaries, [
          for (final summary in application.chats) _row(summary),
        ]),
      );
    }
    if (application.filters case final filters?) {
      await _db.delete(_t.chatFilterTable).go();
      await _db.batch(
        (batch) => batch.insertAll(_t.chatFilterTable, [
          for (final (position, filter) in filters.all.indexed)
            _filterRow(filter, position),
        ]),
      );
    }
    await _db
        .into(_t.syncStateTable)
        .insertOnConflictUpdate(
          SyncStateTableCompanion.insert(
            id: const Value(_stateRow),
            pts: application.state.pts,
            serverDate: application.state.date.microsecondsSinceEpoch,
          ),
        );
  });

  @override
  Future<void> markOpened(CachedChatId chat, Set<int> ids, {DateTime? at}) =>
      messages.markOpened(chat, ids, at: at);

  // The ids opened at each time: those of one update share it.
  static Map<DateTime?, Set<int>> _byTime(Map<int, DateTime?> times) {
    final ids = <DateTime?, Set<int>>{};
    for (final MapEntry(key: id, value: at) in times.entries) {
      (ids[at] ??= {}).add(id);
    }
    return ids;
  }

  @override
  Future<void> reset() => _db.transaction(() async {
    await _db.delete(_t.syncStateTable).go();
    await _db.delete(_t.chatSummaries).go();
    await _db.delete(_t.chatFilterTable).go();
    await messages.clear();
  });

  static ChatSummariesCompanion _row(ChatSummary summary) =>
      ChatSummariesCompanion.insert(
        chatId: summary.chat,
        title: summary.title,
        kind: _kindName(summary.kind),
        avatarVersion: Value(summary.avatarVersion),
        topMessage: Value(switch (summary.topMessage) {
          final top? => _topMessageCodec.encode(top),
          null => null,
        }),
        unreadCount: summary.unreadCount,
        unreadMentions: summary.unreadMentions,
        unreadReactions: summary.unreadReactions,
        readInboxMaxId: summary.readInboxMaxId,
        readOutboxMaxId: summary.readOutboxMaxId,
        markedUnread: summary.markedUnread,
        pinnedRank: Value(summary.pinnedRank),
        folder: summary.folder,
        draft: Value(switch (summary.draft) {
          final draft? => _draftCodec.encode(draft),
          null => null,
        }),
        muted: summary.muted,
        peerUserId: Value(summary.peer),
        contact: Value(summary.contact),
        bot: Value(summary.bot),
        saved: Value(summary.saved),
        rights: Value(summary.rights),
      );

  /// A stored row back as its summary. Throws a [FormatException] when a
  /// JSON part or the kind is not one this build writes: the table's CHECKs
  /// hold the rest.
  static ChatSummary _summary(ChatSummaryRow row) => ChatSummary(
    chat: CachedChatId(row.chatId),
    title: row.title,
    kind: _kind(row.kind),
    avatarVersion: row.avatarVersion,
    topMessage: switch (row.topMessage) {
      final json? => _topMessageCodec.decode(json),
      null => null,
    },
    unreadCount: row.unreadCount,
    unreadMentions: row.unreadMentions,
    unreadReactions: row.unreadReactions,
    readInboxMaxId: row.readInboxMaxId,
    readOutboxMaxId: row.readOutboxMaxId,
    markedUnread: row.markedUnread,
    pinnedRank: row.pinnedRank,
    folder: ChatFolder(row.folder),
    draft: switch (row.draft) {
      final json? => _draftCodec.decode(json),
      null => null,
    },
    muted: row.muted,
    peer: switch (row.peerUserId) {
      final id? => UserId(id),
      null => null,
    },
    contact: row.contact,
    bot: row.bot,
    saved: row.saved,
    rights: switch (row.rights) {
      final rights? => EncodedChatRights(rights),
      null => null,
    },
  );

  static ChatFilterTableCompanion _filterRow(ChatFilter filter, int position) =>
      ChatFilterTableCompanion.insert(
        id: Value(filter.id),
        position: position,
        title: filter.title,
        kinds: filter.kinds.value,
        excludeMuted: filter.excludeMuted,
        excludeRead: filter.excludeRead,
        excludeArchived: filter.excludeArchived,
        alwaysChats: _chatsJson(filter.always),
        neverChats: _chatsJson(filter.never),
        pinnedChats: _chatsJson(filter.pinned),
      );

  /// A stored filter back. Throws a [FormatException] when a chat set is
  /// not a JSON array of strings: the table's CHECKs hold the rest.
  static ChatFilter _filter(ChatFilterRow row) => ChatFilter(
    id: ChatFilterId(row.id),
    title: row.title,
    kinds: ChatFilterKinds(row.kinds),
    excludeMuted: row.excludeMuted,
    excludeRead: row.excludeRead,
    excludeArchived: row.excludeArchived,
    always: _chats(row.alwaysChats),
    never: _chats(row.neverChats),
    pinned: _chats(row.pinnedChats),
  );

  static String _chatsJson(Iterable<CachedChatId> chats) =>
      jsonEncode([for (final chat in chats) chat.value]);

  static List<CachedChatId> _chats(String json) => switch (jsonDecode(json)) {
    final List<Object?> list => [
      for (final item in list)
        switch (item) {
          final String key => CachedChatId(key),
          _ => throw FormatException('Not a chat key', json),
        },
    ],
    _ => throw FormatException('Not a list of chat keys', json),
  };

  // Spelled out rather than `ChatKind.name`: the column's values and its
  // CHECK are a stored format, not the enum's identifiers.
  static String _kindName(ChatKind kind) => switch (kind) {
    ChatKind.direct => 'direct',
    ChatKind.group => 'group',
    ChatKind.channel => 'channel',
  };

  static ChatKind _kind(String name) => switch (name) {
    'direct' => ChatKind.direct,
    'group' => ChatKind.group,
    'channel' => ChatKind.channel,
    _ => throw FormatException('Not a chat kind', name),
  };
}
