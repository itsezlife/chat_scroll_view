import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';

/// Where the outgoing rows of one chat take their ids and move: the
/// `allocate` / `rebase` seam of the provisional tail (ADR 048, ADR 001
/// amendment).
///
/// The provisional tail is the run of outgoing rows after the newest
/// confirmed message, at `tip+1 … tip+k`. A row's id there is a position, not
/// its identity: the identity is the client message id, and every method
/// here names a row by it. The rows keep the order they were placed in: a
/// failed message's row stays where it is and a new row goes below every
/// row; a retried row moves to the end.
///
/// How a failed row stays depends on the ids. Under the host's own ids
/// (`LocalIds`) it stays for good: [fail] holds it where it is, with every
/// row above it ([held]), and a row is confirmed where it sits. Under
/// sequential server ids (`SequentialServerIds`) it stays until a later row
/// is accepted, which [confirm] moves to `tip+1` above it, since a confirmed
/// row's id is the server's (ADR 001 amendment "held rows").
///
/// A strategy belongs to one chat and writes through that chat's
/// [OutgoingTailTarget]: a new row with an insert, every move with one
/// `rebaseTail`. Two strategies ship, `SequentialServerIds` and `LocalIds`; a
/// host may supply its own, held to `OutgoingIdStrategyContract`
/// (`testing.dart`).
abstract interface class OutgoingIdStrategy {
  /// The strategy's stable name, for diagnostics and the debug snapshot.
  String get name;

  /// The id of the newest confirmed message the tail sits after.
  int get tip;

  /// The id the sender proposes to the server for the row publishing now,
  /// read at publish time and never stored: the next server id, `tip+1`.
  /// Null for a strategy that proposes none (the server's id is the host's,
  /// in its model), whose sender gets no proposal and no conflict.
  int? get proposedId;

  /// The client message ids of the provisional tail in order, lowest
  /// position first.
  List<ClientMessageId> get tail;

  /// The moves of the tail so far by reason (`incoming`, `confirm`, `retry`,
  /// `removed`, `fetch`), for the debug snapshot.
  Map<String, int> get rebases;

  /// The current position of the row [clientMessageId], or null when the
  /// strategy holds no such row.
  ///
  /// A provisional row's position moves with the tail; the host addresses
  /// the row by it (an `updateMessage` passes a message whose id is this
  /// position). As of the last [sync] or move: reading it changes nothing.
  int? positionOf(ClientMessageId clientMessageId);

  /// The rows held where they are, by client message id: their positions,
  /// which never move ([fail]). Empty for a strategy that holds none.
  Map<ClientMessageId, int> get held;

  /// Brings the strategy up to the rows: the data source may have put
  /// confirmed messages before the tail on its own (a range fetch's rows
  /// inside it), which moves the tail's first position, and with it [tip],
  /// [proposedId] and every [positionOf]. Reports such a move as `fetch`.
  ///
  /// Every move here does it first. A reader of the getters calls it before
  /// reading (the outbox does at each of its entry points), so no getter has
  /// a side effect.
  void sync();

  /// Places a new outgoing row [clientMessageId] and returns its position.
  ///
  /// [row] builds the host's message for the position the row is inserted
  /// at; the strategy inserts it at the next free id, after every row the
  /// chat holds, in one insert (never a reorder). [restored] marks a row
  /// placed again after a restart, which takes a fresh position like a new
  /// one: the caller allocates the restored rows in creation order, failed
  /// or not. [at] is where a restored row was held before the restart: a
  /// strategy that holds rows puts it back there, held, when that slot is
  /// free; any other strategy, or a taken slot, ignores it.
  int allocate(
    ClientMessageId clientMessageId,
    IChatMessage Function(int position) row, {
    bool restored = false,
    int? at,
  });

  /// Takes confirmed [messages] that land inside the provisional tail (a
  /// peer's message at `tip+1`): they take the positions before the tail and
  /// the tail moves up, in one `rebaseTail`. The host's duty: hand every
  /// incoming message whose id falls inside the tail here instead of
  /// inserting it.
  ///
  /// Answers whether the strategy placed them. False when there is no tail
  /// to move (or, under a strategy that appends incoming messages, always):
  /// the host then inserts [messages] itself as usual.
  bool incoming(List<IChatMessage> messages);

  /// The row [clientMessageId] failed. A strategy over the host's own ids
  /// holds it where it is for good, with every row above it, so later rows
  /// and incoming messages go below it; one over server ids moves nothing.
  void fail(ClientMessageId clientMessageId);

  /// The failed row [clientMessageId] is retried: it moves to the end of the
  /// tail, below every other row, and the new position is answered (null for
  /// no such row). A row in the tail moves in one `rebaseTail`; a held row
  /// never moves, so it is removed (its id left a hole) and [row] builds the
  /// message's new row at the end.
  int? retry(
    ClientMessageId clientMessageId,
    IChatMessage Function(int position) row,
  );

  /// The row [clientMessageId] leaves (cancelled or deleted): the rows after
  /// it move down and its last position becomes Absent, in one
  /// `rebaseTail`.
  ///
  /// A held row is removed instead (its id becomes a hole and nothing
  /// shifts).
  ///
  /// Answers whether the strategy held the row. False for no such row: the
  /// host removes any row of it itself.
  bool remove(ClientMessageId clientMessageId);

  /// The rows [clientMessageIds] leave together (a cancel of every job in
  /// the system's transfer envelope): as [remove], with every row gone in
  /// one `rebaseTail`, so the chat lays out once rather than once per row.
  ///
  /// Answers the ids whose rows were in the tail; the host removes any
  /// other row itself, as after [remove]. Moves nothing when it answers
  /// none.
  Set<ClientMessageId> removeAll(List<ClientMessageId> clientMessageIds);

  /// The row [clientMessageId] is confirmed and leaves the tail; answers the
  /// position it was confirmed at, or null when the strategy holds no such
  /// row.
  ///
  /// Under server ids a row that is not at `tip+1` moves there first, in one
  /// `rebaseTail`: the rows above it, failed messages waiting for the user,
  /// pass below it, so the confirmed message sits at the server's id. Under
  /// the host's own ids the row is confirmed where it sits, and the rows
  /// above it are held there; a held row is released. The host then replaces
  /// the row at that position with the confirmed message (for which
  /// `identityOf` answers null).
  int? confirm(ClientMessageId clientMessageId);
}

/// The one chat's rows an [OutgoingIdStrategy] writes: the narrow part of
/// the chat's `ChatDataSource` it needs.
///
/// [OutgoingTailTarget.of] adapts a data source; tests use
/// `FakeOutgoingTail` (`testing.dart`).
abstract interface class OutgoingTailTarget {
  /// The target over [source], whose `identityOf` the host has set.
  factory OutgoingTailTarget.of(ChatDataSource source) = _DataSourceTail;

  /// The next id after the newest row that is neither present nor pending
  /// removal (`ChatDataSource.nextInsertId`).
  int get nextInsertId;

  /// The position of the provisional row whose identity is [identity] (its
  /// client message id), or null when the tail holds none: where the data
  /// source holds it now, which a move the strategy did not make (rows a
  /// range fetch put before the tail) may have changed.
  int? positionOf(Object identity);

  /// Inserts a new row (`ChatDataSource.insertMessage`). [followSelf] false
  /// is a row placed again after a restart: the viewport does not pull a
  /// reader scrolled up to it, as it does for the user's new message.
  void insertMessage(IChatMessage message, {bool followSelf = true});

  /// Whether no row and no pending removal is at [id]: a restored held row
  /// may go back there.
  bool isFree(int id);

  /// Holds the row at [id] where it is (`ChatDataSource.holdRow`).
  void holdRow(int id);

  /// Ends the hold of the row at [id], confirmed in place
  /// (`ChatDataSource.releaseRow`).
  void releaseRow(int id);

  /// Removes the held rows at [ids] (`ChatDataSource.removeMessages`): each
  /// id becomes a hole and nothing shifts.
  void removeRows(List<int> ids);

  /// Moves the provisional tail in one atomic step
  /// (`ChatDataSource.rebaseTail`).
  void rebaseTail({
    required List<Object> order,
    List<IChatMessage> insert = const [],
  });
}

final class _DataSourceTail implements OutgoingTailTarget {
  _DataSourceTail(this._source);

  final ChatDataSource _source;

  @override
  int get nextInsertId => _source.nextInsertId;

  @override
  int? positionOf(Object identity) {
    final identityOf = _source.identityOf;
    if (identityOf == null) return null;
    // The tail is the run of unheld provisional rows down from the newest
    // one, a handful of rows: walk it, past rows pending removal.
    final staged = _source.pendingRemovalIds;
    for (var id = _source.nextInsertId - 1; ; id--) {
      if (staged.contains(id)) continue;
      if (_source.isHeld(id)) return null;
      final key = switch (_source.getMessage(id)) {
        final message? => identityOf(message),
        null => null,
      };
      if (key == null) return null;
      if (key == identity) return id;
    }
  }

  @override
  bool isFree(int id) =>
      _source.getMessage(id) == null && !_source.pendingRemovalIds.contains(id);

  @override
  void holdRow(int id) => _source.holdRow(id);

  @override
  void releaseRow(int id) => _source.releaseRow(id);

  @override
  void removeRows(List<int> ids) =>
      _source.removeMessages(ids, reason: 'outbox-removed');

  @override
  void insertMessage(IChatMessage message, {bool followSelf = true}) =>
      _source.insertMessage(message, followSelf: followSelf);

  @override
  void rebaseTail({
    required List<Object> order,
    List<IChatMessage> insert = const [],
  }) => _source.rebaseTail(order: order, insert: insert);
}
