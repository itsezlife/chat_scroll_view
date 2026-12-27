import 'dart:math' as math;

import 'package:account_cache_drift/account_cache.drift.dart';
import 'package:account_cache_drift/src/account_cache_op.dart';
import 'package:account_cache_drift/src/account_cache_tables.dart';
import 'package:content_model/content_model.dart';
import 'package:drift/drift.dart';

/// The drift-backed [MessageCache]: messages, tombstones, complete spans,
/// chat bounds and catch-up cursors in the four message tables of
/// `account_cache.drift`, inside the host's own database. A
/// `DriftSyncStore` over the same database holds one as its `messages`.
///
/// The host owns the database: it includes `account_cache.drift` in its
/// `@DriftDatabase`, opens it for its platform, migrates it (the cache's part
/// through `AccountCacheMigration`) and closes it. Its own tables, columns
/// and indexes sit beside the cache's in the same file, an extra table keyed
/// by (`chat_id`, `id`) included; the cache never reads or drops them.
///
/// Every call that changes more than one row runs in one transaction, so a
/// [write] (the span's messages, its tombstones and its complete span) lands
/// whole or not at all. Inside a transaction of the caller (a sync store's
/// apply) those run as savepoints of it.
final class DriftMessageCache implements MessageCache {
  /// A cache over the tables [database] includes.
  DriftMessageCache(GeneratedDatabase database)
    : _db = database,
      _t = AccountCacheTables(database);

  final GeneratedDatabase _db;
  final AccountCacheTables _t;

  @override
  Future<CachedSpan> read(CachedChatId chat, int fromId, int toId) async {
    _checkChat(chat);
    if (fromId > toId) {
      throw ArgumentError('Span [$fromId, $toId] runs backwards');
    }
    return _db.transaction(() async {
      final rows =
          await (_db.select(_t.cachedMessages)
                ..where(
                  (m) =>
                      m.chatId.equals(chat) &
                      m.id.isBetweenValues(fromId, toId) &
                      m.deleted.equals(false),
                )
                ..orderBy([(m) => OrderingTerm.asc(m.id)]))
              .get();
      final cover =
          await (_db.select(_t.completeSpans)
                ..where(
                  (s) =>
                      s.chatId.equals(chat) &
                      s.fromId.isSmallerOrEqualValue(fromId) &
                      s.toId.isBiggerOrEqualValue(toId),
                )
                ..limit(1))
              .getSingleOrNull();
      return CachedSpan([
        for (final row in rows) _message(row),
      ], complete: cover != null);
    });
  }

  @override
  Future<void> write(
    CachedChatId chat,
    int fromId,
    int toId,
    List<CachedMessage> messages,
  ) async {
    _checkChat(chat);
    _checkUnique(messages);
    for (final message in messages) {
      if (message.id < fromId || message.id > toId) {
        throw ArgumentError(
          'Message ${message.id} lies outside [$fromId, $toId]',
        );
      }
    }
    return _db.transaction(() async {
      final given = [for (final message in messages) message.id];
      await (_db.update(_t.cachedMessages)..where(
            (m) =>
                m.chatId.equals(chat) &
                m.id.isBetweenValues(fromId, toId) &
                m.id.isNotIn(given),
          ))
          .write(const CachedMessagesCompanion(deleted: Value(true)));
      await _upsert(chat, messages);
      await _cover(chat, fromId, toId);
    });
  }

  @override
  Future<void> put(CachedChatId chat, List<CachedMessage> messages) async {
    _checkChat(chat);
    _checkUnique(messages);
    return _db.transaction(() => _upsert(chat, messages));
  }

  @override
  Future<void> delete(CachedChatId chat, Iterable<int> ids) async {
    _checkChat(chat);
    final list = ids.toList(growable: false);
    if (list.isEmpty) return;
    await (_db.update(_t.cachedMessages)
          ..where((m) => m.chatId.equals(chat) & m.id.isIn(list)))
        .write(const CachedMessagesCompanion(deleted: Value(true)));
  }

  @override
  Future<CachedChatBounds?> readBounds(CachedChatId chat) async {
    _checkChat(chat);
    final row = await (_db.select(
      _t.chatBounds,
    )..where((b) => b.chatId.equals(chat))).getSingleOrNull();
    return switch (row) {
      null => null,
      final row => CachedChatBounds(
        oldestId: row.oldestId,
        newestId: row.newestId,
        reachedOldest: row.reachedOldest,
        reachedNewest: row.reachedNewest,
      ),
    };
  }

  @override
  Future<void> writeBounds(CachedChatId chat, CachedChatBounds bounds) async {
    _checkChat(chat);
    await _db
        .into(_t.chatBounds)
        .insertOnConflictUpdate(
          ChatBoundsCompanion.insert(
            chatId: chat,
            oldestId: Value(bounds.oldestId),
            newestId: Value(bounds.newestId),
            reachedOldest: bounds.reachedOldest,
            reachedNewest: bounds.reachedNewest,
          ),
        );
  }

  @override
  Future<String?> readCursor(CachedChatId chat) async {
    _checkChat(chat);
    final row = await (_db.select(
      _t.catchUpCursors,
    )..where((c) => c.chatId.equals(chat))).getSingleOrNull();
    return row?.cursor;
  }

  @override
  Future<void> writeCursor(CachedChatId chat, String cursor) async {
    _checkChat(chat);
    await _db
        .into(_t.catchUpCursors)
        .insertOnConflictUpdate(
          CatchUpCursorsCompanion.insert(chatId: chat, cursor: cursor),
        );
  }

  @override
  Future<List<CachedChatId>> readChats() async {
    final rows = await _db
        .customSelect(
          'SELECT chat_id FROM cached_messages '
          'UNION SELECT chat_id FROM complete_spans '
          'UNION SELECT chat_id FROM chat_bounds '
          'UNION SELECT chat_id FROM catch_up_cursors',
          readsFrom: {
            _t.cachedMessages,
            _t.completeSpans,
            _t.chatBounds,
            _t.catchUpCursors,
          },
        )
        .get();
    return [for (final row in rows) CachedChatId(row.read<String>('chat_id'))];
  }

  @override
  Future<void> clearChat(CachedChatId chat) async {
    _checkChat(chat);
    return _db.transaction(() async {
      await (_db.delete(
        _t.cachedMessages,
      )..where((m) => m.chatId.equals(chat))).go();
      await (_db.delete(
        _t.completeSpans,
      )..where((s) => s.chatId.equals(chat))).go();
      await (_db.delete(
        _t.chatBounds,
      )..where((b) => b.chatId.equals(chat))).go();
      await (_db.delete(
        _t.catchUpCursors,
      )..where((c) => c.chatId.equals(chat))).go();
    });
  }

  @override
  Future<void> clear() => _db.transaction(() async {
    await _db.delete(_t.cachedMessages).go();
    await _db.delete(_t.completeSpans).go();
    await _db.delete(_t.chatBounds).go();
    await _db.delete(_t.catchUpCursors).go();
  });

  /// Keeps the cache within [maxMessages] rows, tombstones counted: whole
  /// chats are cleared, the one whose newest change is oldest first, until
  /// the rest fit. A chat is cleared whole so that what stays is still a
  /// cache the [MessageCache] rules hold for (its spans, bounds and cursor
  /// go with its rows); the chat reads from the server again when opened.
  Future<void> trim({required int maxMessages}) async {
    if (maxMessages < 0) {
      throw ArgumentError.value(maxMessages, 'maxMessages', 'is negative');
    }
    final chats = await _db
        .customSelect(
          'SELECT chat_id, COUNT(*) AS n, MAX(updated_at) AS changed '
          'FROM cached_messages GROUP BY chat_id ORDER BY changed ASC',
          readsFrom: {_t.cachedMessages},
        )
        .get();
    var total = chats.fold(0, (sum, row) => sum + row.read<int>('n'));
    for (final row in chats) {
      if (total <= maxMessages) break;
      await clearChat(CachedChatId(row.read<String>('chat_id')));
      total -= row.read<int>('n');
    }
  }

  /// Replaces the reactions of the messages of [chat] that [pictures] names,
  /// null for none. Only messages held change, and only in their reactions:
  /// a message that is not held, or is a tombstone, is left out, and no
  /// change time or complete span moves.
  Future<void> putReactions(
    CachedChatId chat,
    Map<int, MessageReactions?> pictures,
  ) async {
    _checkChat(chat);
    if (pictures.isEmpty) return;
    await _db.batch((batch) {
      for (final MapEntry(key: id, value: reactions) in pictures.entries) {
        batch.update(
          _t.cachedMessages,
          CachedMessagesCompanion(reactions: Value(_reactionBytes(reactions))),
          where: (m) =>
              m.chatId.equals(chat) & m.id.equals(id) & m.deleted.equals(false),
        );
      }
    });
  }

  /// Marks the messages [ids] of [chat] as opened, [at] a time of the
  /// server's clock. Only messages held and not opened yet
  /// change, and only in that: one that is not held, or is a tombstone, is
  /// left out, and no change time or complete span moves.
  Future<void> markOpened(
    CachedChatId chat,
    Set<int> ids, {
    DateTime? at,
  }) async {
    _checkChat(chat);
    if (ids.isEmpty) return;
    await (_db.update(_t.cachedMessages)..where(
          (m) =>
              m.chatId.equals(chat) &
              m.id.isIn(ids) &
              m.deleted.equals(false) &
              m.contentOpened.equals(false),
        ))
        .write(
          CachedMessagesCompanion(
            contentOpened: const Value(true),
            contentOpenedAt: Value(at?.microsecondsSinceEpoch),
          ),
        );
  }

  Future<void> _upsert(CachedChatId chat, List<CachedMessage> messages) =>
      _db.batch(
        (batch) => batch.insertAllOnConflictUpdate(_t.cachedMessages, [
          for (final message in messages)
            CachedMessagesCompanion.insert(
              chatId: chat,
              id: message.id,
              sender: message.sender,
              createdAt: message.createdAt.microsecondsSinceEpoch,
              updatedAt: message.updatedAt.microsecondsSinceEpoch,
              deleted: const Value(false),
              body: message.body,
              // Both set even at their defaults: a put replaces the row whole.
              reactions: Value(_reactionBytes(message.reactions)),
              contentOpened: Value(message.contentOpened),
              contentOpenedAt: Value(
                message.contentOpenedAt?.microsecondsSinceEpoch,
              ),
            ),
        ]),
      );

  /// Makes `[fromId, toId]` complete: the spans it overlaps or touches are
  /// merged with it into one row, so the spans stay disjoint and a read
  /// finds a covering span in one row.
  Future<void> _cover(CachedChatId chat, int fromId, int toId) async {
    final touching =
        await (_db.select(_t.completeSpans)..where(
              (s) =>
                  s.chatId.equals(chat) &
                  s.toId.isBiggerOrEqualValue(fromId - 1) &
                  s.fromId.isSmallerOrEqualValue(toId + 1),
            ))
            .get();
    var (lo, hi) = (fromId, toId);
    for (final span in touching) {
      lo = math.min(lo, span.fromId);
      hi = math.max(hi, span.toId);
    }
    await (_db.delete(_t.completeSpans)..where(
          (s) =>
              s.chatId.equals(chat) &
              s.fromId.isIn([for (final span in touching) span.fromId]),
        ))
        .go();
    await _db
        .into(_t.completeSpans)
        .insert(
          CompleteSpansCompanion.insert(chatId: chat, fromId: lo, toId: hi),
        );
  }

  static CachedMessage _message(MessageRow row) => CachedMessage(
    id: row.id,
    sender: row.sender,
    createdAt: DateTime.fromMicrosecondsSinceEpoch(row.createdAt, isUtc: true),
    updatedAt: DateTime.fromMicrosecondsSinceEpoch(row.updatedAt, isUtc: true),
    body: row.body,
    reactions: _reactions(row),
    contentOpened: row.contentOpened,
    contentOpenedAt: switch (row.contentOpenedAt) {
      final at? => DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
      null => null,
    },
  );

  static const MessageReactionsCodec _reactionsCodec = MessageReactionsCodec();

  static Uint8List? _reactionBytes(MessageReactions? reactions) =>
      switch (reactions) {
        final reactions? => _reactionsCodec.encode(reactions),
        null => null,
      };

  // Bytes this build does not read are a message without reactions: the
  // next update or fetch of the message brings them again.
  static MessageReactions? _reactions(MessageRow row) {
    final bytes = row.reactions;
    if (bytes == null) return null;
    try {
      return _reactionsCodec.decode(bytes);
    } on FormatException catch (error, stackTrace) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.navigation,
        AccountCacheOp.reactionsUnreadable,
        correlation: ChatCorrelation(chatId: row.chatId, scrollId: '${row.id}'),
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  static void _checkChat(CachedChatId chat) {
    if (chat.isEmpty) throw ArgumentError.value(chat, 'chat', 'is empty');
  }

  static void _checkUnique(List<CachedMessage> messages) {
    final seen = <int>{};
    for (final message in messages) {
      if (!seen.add(message.id)) {
        throw ArgumentError('Message ${message.id} appears twice');
      }
    }
  }
}
