import 'dart:math' as math;

import 'package:content_model/content_model.dart';
import 'package:drift/drift.dart';
import 'package:message_cache_drift/src/message_cache_database.dart';

/// The drift-backed [MessageCache]: messages, tombstones, complete spans,
/// chat bounds and catch-up cursors in four SQLite tables
/// ([MessageCacheDatabase]).
///
/// The host opens the executor for its platform (a file on native, the
/// sqlite3 WebAssembly build on the web; drift's `drift_flutter` opens
/// either by name) and hands it here; this package opens no file itself.
/// [close] releases it.
///
/// Every call that changes more than one row runs in one transaction, so a
/// [write] (the span's messages, its tombstones and its complete span) lands
/// whole or not at all.
final class DriftMessageCache implements MessageCache {
  /// A cache over [executor]. A database at an older schema is moved to the
  /// current one step by step; one that cannot be is dropped and made anew,
  /// and [onDropped] is told ([MessageCacheDatabase]).
  DriftMessageCache(QueryExecutor executor, {MessageCacheDropped? onDropped})
    : _db = MessageCacheDatabase(executor, onDropped: onDropped);

  final MessageCacheDatabase _db;

  /// Closes the database. No call may follow.
  Future<void> close() => _db.close();

  @override
  Future<CachedSpan> read(CachedChatId chat, int fromId, int toId) async {
    _checkChat(chat);
    if (fromId > toId) {
      throw ArgumentError('Span [$fromId, $toId] runs backwards');
    }
    return _db.transaction(() async {
      final rows =
          await (_db.select(_db.cachedMessages)
                ..where(
                  (m) =>
                      m.chatId.equals(chat) &
                      m.id.isBetweenValues(fromId, toId) &
                      m.deleted.equals(false),
                )
                ..orderBy([(m) => OrderingTerm.asc(m.id)]))
              .get();
      final cover =
          await (_db.select(_db.completeSpans)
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
      await (_db.update(_db.cachedMessages)..where(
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
    await (_db.update(_db.cachedMessages)
          ..where((m) => m.chatId.equals(chat) & m.id.isIn(list)))
        .write(const CachedMessagesCompanion(deleted: Value(true)));
  }

  @override
  Future<CachedChatBounds?> readBounds(CachedChatId chat) async {
    _checkChat(chat);
    final row = await (_db.select(
      _db.chatBounds,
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
        .into(_db.chatBounds)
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
      _db.catchUpCursors,
    )..where((c) => c.chatId.equals(chat))).getSingleOrNull();
    return row?.cursor;
  }

  @override
  Future<void> writeCursor(CachedChatId chat, String cursor) async {
    _checkChat(chat);
    await _db
        .into(_db.catchUpCursors)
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
            _db.cachedMessages,
            _db.completeSpans,
            _db.chatBounds,
            _db.catchUpCursors,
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
        _db.cachedMessages,
      )..where((m) => m.chatId.equals(chat))).go();
      await (_db.delete(
        _db.completeSpans,
      )..where((s) => s.chatId.equals(chat))).go();
      await (_db.delete(
        _db.chatBounds,
      )..where((b) => b.chatId.equals(chat))).go();
      await (_db.delete(
        _db.catchUpCursors,
      )..where((c) => c.chatId.equals(chat))).go();
    });
  }

  @override
  Future<void> clear() => _db.transaction(() async {
    await _db.delete(_db.cachedMessages).go();
    await _db.delete(_db.completeSpans).go();
    await _db.delete(_db.chatBounds).go();
    await _db.delete(_db.catchUpCursors).go();
  });

  Future<void> _upsert(CachedChatId chat, List<CachedMessage> messages) =>
      _db.batch(
        (batch) => batch.insertAllOnConflictUpdate(_db.cachedMessages, [
          for (final message in messages)
            CachedMessagesCompanion.insert(
              chatId: chat,
              id: message.id,
              sender: message.sender,
              createdAt: message.createdAt.microsecondsSinceEpoch,
              updatedAt: message.updatedAt.microsecondsSinceEpoch,
              deleted: const Value(false),
              body: message.body,
            ),
        ]),
      );

  /// Makes `[fromId, toId]` complete: the spans it overlaps or touches are
  /// merged with it into one row, so the spans stay disjoint and a read
  /// finds a covering span in one row.
  Future<void> _cover(CachedChatId chat, int fromId, int toId) async {
    final touching =
        await (_db.select(_db.completeSpans)..where(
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
    await (_db.delete(_db.completeSpans)..where(
          (s) =>
              s.chatId.equals(chat) &
              s.fromId.isIn([for (final span in touching) span.fromId]),
        ))
        .go();
    await _db
        .into(_db.completeSpans)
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
  );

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
