import 'package:chat_scroll_view/chat_scroll_view.dart';

/// Keeps every confirmed row the host writes into the chat through the
/// engine (a sent message, a delivered one, the history put back after a
/// restart, an edit), so a source whose server does not answer those rows
/// serves them back from `fetchRange`, as a server would.
///
/// The engine evicts a chunk it no longer shows and refetches it on the way
/// back. A source that served only its own history and whatever the engine
/// still held lost those rows at the first eviction: the chat's end came
/// back empty after a jump far into the history.
///
/// An outgoing row the server has not confirmed (one the engine's
/// `identityOf` answers for) is not kept: it lives in the engine, whose
/// eviction keeps it, and its position moves with the provisional tail. A
/// removed row is forgotten.
mixin PlacedRows on ChatDataSource {
  final Map<int, IChatMessage> _$placed = <int, IChatMessage>{};

  /// The confirmed row the host placed at [id], if any.
  IChatMessage? placedRow(int id) => switch (_$placed[id]) {
    // A row that became outgoing again (its object is the outbox's) is the
    // engine's to hold.
    final row? when identityOf?.call(row) == null => row,
    _ => null,
  };

  /// The confirmed rows the host placed at the ids of `[fromId, toId]`, by
  /// id.
  Map<int, IChatMessage> placedRows(int fromId, int toId) => {
    for (final id in _$placed.keys)
      if (id >= fromId && id <= toId) id: ?placedRow(id),
  };

  void _keep(IChatMessage message) {
    if (identityOf?.call(message) != null) {
      _$placed.remove(message.id);
      return;
    }
    _$placed[message.id] = message;
  }

  @override
  void insertMessage(
    IChatMessage message, {
    Object? reason,
    bool followSelf = true,
  }) {
    _keep(message);
    super.insertMessage(message, reason: reason, followSelf: followSelf);
  }

  @override
  void insertMessages(
    Iterable<IChatMessage> messages, {
    Object? reason,
    bool followSelf = true,
  }) {
    final rows = messages.toList(growable: false);
    rows.forEach(_keep);
    super.insertMessages(rows, reason: reason, followSelf: followSelf);
  }

  @override
  void updateMessage(IChatMessage message, {Object? reason}) {
    _keep(message);
    super.updateMessage(message, reason: reason);
  }

  @override
  void updateMessages(Iterable<IChatMessage> messages, {Object? reason}) {
    final rows = messages.toList(growable: false);
    rows.forEach(_keep);
    super.updateMessages(rows, reason: reason);
  }

  @override
  void rebaseTail({
    required List<Object> order,
    List<IChatMessage> insert = const [],
  }) {
    insert.forEach(_keep);
    super.rebaseTail(order: order, insert: insert);
  }

  @override
  void removeMessages(Iterable<int> ids, {Object? reason}) {
    final removed = ids.toList(growable: false);
    removed.forEach(_$placed.remove);
    super.removeMessages(removed, reason: reason);
  }
}
