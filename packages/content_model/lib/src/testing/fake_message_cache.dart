import 'dart:math' as math;

import 'package:content_model/content_model.dart';

/// An in-memory [MessageCache] for tests, with a switch that makes storage
/// fail and a count of the reads it served.
///
/// Honours the whole seam contract (tombstones, complete spans merged,
/// arguments checked). Set [failure] to simulate unreachable storage: every
/// call then fails with it and changes nothing.
final class FakeMessageCache implements MessageCache {
  final _chats = <CachedChatId, _FakeChat>{};

  /// When non-null, every call fails with this exception and changes
  /// nothing.
  Exception? failure;

  /// How many [read] calls succeeded.
  int readCount = 0;

  /// How many [write] calls succeeded.
  int writeCount = 0;

  /// The complete spans of [chat], merged and ascending, for assertions.
  List<({int fromId, int toId})> completeSpansOf(CachedChatId chat) => [
    for (final (from, to) in _chats[chat]?.spans ?? const <(int, int)>[])
      (fromId: from, toId: to),
  ];

  @override
  Future<CachedSpan> read(CachedChatId chat, int fromId, int toId) async {
    _check(chat);
    if (fromId > toId) {
      throw ArgumentError('Span [$fromId, $toId] runs backwards');
    }
    readCount++;
    final state = _chats[chat];
    if (state == null) return const CachedSpan([], complete: false);
    final ids = [
      for (final id in state.messages.keys)
        if (id >= fromId && id <= toId) id,
    ]..sort();
    return CachedSpan([
      for (final id in ids)
        if (!state.deleted.contains(id)) ?state.messages[id],
    ], complete: state.covers(fromId, toId));
  }

  @override
  Future<void> write(
    CachedChatId chat,
    int fromId,
    int toId,
    List<CachedMessage> messages,
  ) async {
    _check(chat);
    _checkUnique(messages);
    for (final message in messages) {
      if (message.id < fromId || message.id > toId) {
        throw ArgumentError(
          'Message ${message.id} lies outside [$fromId, $toId]',
        );
      }
    }
    final state = _chats.putIfAbsent(chat, _FakeChat.new);
    final given = {for (final message in messages) message.id};
    for (final id in state.messages.keys) {
      if (id >= fromId && id <= toId && !given.contains(id)) {
        state.deleted.add(id);
      }
    }
    for (final message in messages) {
      state.messages[message.id] = message;
      state.deleted.remove(message.id);
    }
    state.cover(fromId, toId);
    writeCount++;
  }

  @override
  Future<void> put(CachedChatId chat, List<CachedMessage> messages) async {
    _check(chat);
    _checkUnique(messages);
    final state = _chats.putIfAbsent(chat, _FakeChat.new);
    for (final message in messages) {
      state.messages[message.id] = message;
      state.deleted.remove(message.id);
    }
  }

  @override
  Future<void> delete(CachedChatId chat, Iterable<int> ids) async {
    _check(chat);
    final state = _chats[chat];
    if (state == null) return;
    for (final id in ids) {
      if (state.messages.containsKey(id)) state.deleted.add(id);
    }
  }

  @override
  Future<CachedChatBounds?> readBounds(CachedChatId chat) async {
    _check(chat);
    return _chats[chat]?.bounds;
  }

  @override
  Future<void> writeBounds(CachedChatId chat, CachedChatBounds bounds) async {
    _check(chat);
    _chats.putIfAbsent(chat, _FakeChat.new).bounds = bounds;
  }

  @override
  Future<String?> readCursor(CachedChatId chat) async {
    _check(chat);
    return _chats[chat]?.cursor;
  }

  @override
  Future<void> writeCursor(CachedChatId chat, String cursor) async {
    _check(chat);
    _chats.putIfAbsent(chat, _FakeChat.new).cursor = cursor;
  }

  @override
  Future<List<CachedChatId>> readChats() async {
    _fail();
    return _chats.keys.toList(growable: false);
  }

  @override
  Future<void> clearChat(CachedChatId chat) async {
    _check(chat);
    _chats.remove(chat);
  }

  @override
  Future<void> clear() async {
    _fail();
    _chats.clear();
  }

  void _check(CachedChatId chat) {
    if (chat.isEmpty) throw ArgumentError.value(chat, 'chat', 'is empty');
    _fail();
  }

  void _fail() {
    if (failure case final failure?) throw failure;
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

final class _FakeChat {
  final messages = <int, CachedMessage>{};
  final deleted = <int>{};
  // Disjoint, ascending, never adjacent.
  List<(int, int)> spans = [];
  CachedChatBounds? bounds;
  String? cursor;

  bool covers(int from, int to) =>
      spans.any((span) => span.$1 <= from && to <= span.$2);

  void cover(int from, int to) {
    var (lo, hi) = (from, to);
    final kept = <(int, int)>[];
    for (final span in spans) {
      if (span.$2 + 1 < lo || hi + 1 < span.$1) {
        kept.add(span);
      } else {
        lo = math.min(lo, span.$1);
        hi = math.max(hi, span.$2);
      }
    }
    spans = [...kept, (lo, hi)]..sort((a, b) => a.$1.compareTo(b.$1));
  }
}
