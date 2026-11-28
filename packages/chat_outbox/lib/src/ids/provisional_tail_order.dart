import 'package:chat_outbox/src/diagnostics/outbox_op.dart';
import 'package:chat_outbox/src/ids/outgoing_id_strategy.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// Why the provisional tail moved: the `reason` of a `tailRebased` event and
/// the key of the snapshot's rebase counters.
///
/// Closed: a reason is added with the path that moves the tail for it.
@internal
enum TailRebaseReason {
  /// Confirmed messages took the positions before the tail.
  incoming,

  /// A row the server accepted moved to `tip+1`, the rows above it (failed
  /// messages, waiting for the user) passing below it.
  confirm,

  /// A retried row moved to the end of the tail.
  retry,

  /// A row left the tail.
  removed,

  /// The data source put rows before the tail without the strategy (a range
  /// fetch returning rows inside it), and the tail had moved past them.
  fetch,
}

/// The order of one chat's provisional tail and every move of it: the
/// behaviour both shipped id strategies share.
///
/// It holds the rows in their order and the tail's first position; every
/// change of the order goes to the rows through one `rebaseTail`, so the
/// order here and the data source's provisional tail stay the same list.
///
/// The rows keep the order they were placed in: a new row goes after every
/// row, at the next free id, so placing one never asks for a reorder.
///
/// With [holdsFailed] (the host's own ids, `LocalIds`) nothing ever moves
/// but by an incoming message: a failed row is held where it is for good,
/// with every row above it (`holdRow`), and the moving tail starts below
/// them; a row is confirmed where it sits, the rows above it held; a held
/// row retried is removed (its id left a hole) and comes back as a new row
/// at the end; a held row deleted is removed and nothing shifts (ADR 001
/// amendment "held rows").
///
/// Without it (sequential server ids, where a confirmed row's id is the
/// server's) a failure moves nothing and holds nothing; a row the server
/// accepts goes to the front first, since it is confirmed at `tip+1`, the
/// failed rows above it passing below it; a retried row goes to the end.
@internal
final class ProvisionalTailOrder {
  /// The order of [chatId]'s tail, written through [target]; [strategy] names
  /// the strategy in events.
  ProvisionalTailOrder({
    required this.chatId,
    required this.strategy,
    required this.target,
    this.holdsFailed = false,
  });

  /// Whether a failed row is held where it is and a row confirmed where it
  /// sits; see the class documentation.
  final bool holdsFailed;

  /// The chat.
  final ChatId chatId;

  /// The owning strategy's name.
  final String strategy;

  /// The chat's rows.
  final OutgoingTailTarget target;

  final List<ClientMessageId> _$rows = [];

  /// Rows that left the moving tail without being confirmed, held where they
  /// are (a failure held them, or an appended message settled them): their
  /// positions, which never move.
  final Map<ClientMessageId, int> _$held = {};

  /// The held rows' positions, read-only.
  Map<ClientMessageId, int> get held => Map.unmodifiable(_$held);

  /// The tail's first position; null while the tail is empty, when it is
  /// read from the rows instead.
  int? _$start;

  /// Moves so far, by reason.
  final Map<TailRebaseReason, int> rebases = {};

  /// The id of the newest confirmed message the tail sits after, as of the
  /// last [sync] or move.
  int get tip => _tip;

  /// The tail's first position, `tip+1`, as of the last [sync] or move.
  int get start => _start;

  int get _tip => (_$start ?? target.nextInsertId) - 1;

  int get _start => _tip + 1;

  /// Reads the tail's first position back from the rows: the data source
  /// may have put confirmed messages before the tail on its own (rows a
  /// range fetch returned inside it go there, the tail shifting past them),
  /// and without this the order's positions, the tip and the next proposal
  /// would stay where they were. Reports the move as `fetch`.
  ///
  /// Every move calls it first; a reader of [tip], [start] or [positionOf]
  /// calls it before reading, since a getter changes nothing. The rows hold
  /// the tail where the order left it after each of its own moves, so it
  /// changes nothing then.
  void sync() {
    final first = _$rows.firstOrNull;
    final current = _$start;
    if (first == null || current == null) return;
    final at = target.positionOf(first);
    if (at == null || at == current) return;
    final before = _positions();
    _$start = at;
    _counted(TailRebaseReason.fetch);
    _report(TailRebaseReason.fetch, before);
  }

  /// Whether the tail holds no row.
  bool get isEmpty => _$rows.isEmpty;

  /// The client message ids in order.
  List<ClientMessageId> get tail => List.unmodifiable(_$rows);

  /// [rebases] by reason name.
  Map<String, int> get rebaseCounts => {
    for (final MapEntry(:key, :value) in rebases.entries) key.name: value,
  };

  /// The row's position; see [OutgoingIdStrategy.positionOf].
  int? positionOf(ClientMessageId clientMessageId) =>
      _positionOf(clientMessageId);

  int? _positionOf(ClientMessageId clientMessageId) {
    final index = _indexOf(clientMessageId);
    if (index >= 0) return _start + index;
    return _$held[clientMessageId];
  }

  /// See [OutgoingIdStrategy.allocate].
  int allocate(
    ClientMessageId clientMessageId,
    IChatMessage Function(int position) build, {
    required bool restored,
    int? at,
  }) {
    sync();
    assert(
      _positionOf(clientMessageId) == null,
      'allocate: $clientMessageId already has a position',
    );
    final int position;
    if (holdsFailed &&
        restored &&
        at != null &&
        at < target.nextInsertId &&
        target.isFree(at)) {
      // Back where it was held, inside the history the host restored (a
      // position past it would leave a gap): a restored row is no send of
      // this run.
      position = at;
      target.insertMessage(build(position), followSelf: false);
      _hold(clientMessageId, position);
    } else {
      // The next free id, read from the rows: past every row the data source
      // holds, whatever moved them, so the new row is always the newest and
      // placing it never needs a reorder.
      position = target.nextInsertId;
      if (_$rows.isNotEmpty && position != _start + _$rows.length) {
        // The rows the order knows are no longer the newest (rows were put
        // after them without it): they stay where they are, and the tail
        // starts over at the new row.
        _settle(OutboxOp.tailSettled);
      }
      // A restored row is the user's, but no send of this run: inserted as
      // one, it would pull a reader scrolled into history down to the tail.
      target.insertMessage(build(position), followSelf: !restored);
      if (_$rows.isEmpty) _$start = position;
      _$rows.add(clientMessageId);
    }
    final held = _$held.containsKey(clientMessageId);
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.outbox,
      OutboxOp.positionAllocated,
      correlation: ChatCorrelation(
        chatId: chatId,
        clientMessageId: clientMessageId,
        scrollId: '$position',
      ),
      fields: () => {
        'offsetFromTip': position - _tip,
        'strategy': strategy,
        'allocation': restored ? 'restart' : 'new',
        if (held) 'held': true,
      },
    );
    return position;
  }

  /// Holds every row of the moving tail where it is and empties it: the rows
  /// above a confirmed or held row no longer move. Reports [op].
  void _settle(OutboxOp op, {int incoming = 0, int? scrollId}) {
    final first = _start;
    final count = _$rows.length;
    for (final (index, row) in _$rows.indexed) {
      _hold(row, first + index);
    }
    _$rows.clear();
    _$start = null;
    ChatDiagnostics.current.emit(
      op == OutboxOp.tailSettled
          ? ChatEventLevel.warning
          : ChatEventLevel.debug,
      ChatEventCategory.outbox,
      op,
      correlation: ChatCorrelation(
        chatId: chatId,
        scrollId: switch (scrollId) {
          final id? => '$id',
          null => null,
        },
      ),
      fields: () => {
        if (op == OutboxOp.incomingAppended) ...{
          'appendIncoming': true,
          'incoming': incoming,
        },
        'settled': count,
      },
    );
  }

  void _hold(ClientMessageId clientMessageId, int position) {
    _$held[clientMessageId] = position;
    target.holdRow(position);
  }

  /// Places [messages] before the tail; see [OutgoingIdStrategy.incoming].
  bool insertBefore(List<IChatMessage> messages) {
    sync();
    if (_$rows.isEmpty || messages.isEmpty) return false;
    final first = _start;
    final below = [
      for (final message in messages)
        if (message.id < first) message.id,
    ];
    if (below.isNotEmpty) {
      assert(false, 'incoming: $below are below the tail at $first');
      return false;
    }
    final sorted = [...messages]..sort((a, b) => a.id.compareTo(b.id));
    final before = _positions();
    if (sorted.last.id + 1 > first) _$start = sorted.last.id + 1;
    _rebase(TailRebaseReason.incoming, before, insert: sorted);
    return true;
  }

  /// Ends the moving tail before an appended message: every row is held
  /// where it is, and the tail starts over after the message.
  void settleBeforeAppend(List<IChatMessage> messages) {
    sync();
    if (_$rows.isEmpty) return;
    _settle(
      OutboxOp.incomingAppended,
      incoming: messages.length,
      scrollId: switch (messages) {
        [final first, ...] => first.id,
        [] => null,
      },
    );
  }

  /// See [OutgoingIdStrategy.fail].
  void fail(ClientMessageId clientMessageId) {
    if (!holdsFailed) return;
    sync();
    final index = _indexOf(clientMessageId);
    if (index < 0) return;
    final first = _start;
    final heldRows = _$rows.sublist(0, index + 1);
    _$rows.removeRange(0, index + 1);
    for (final (i, row) in heldRows.indexed) {
      _hold(row, first + i);
    }
    _$start = _$rows.isEmpty ? null : first + index + 1;
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.outbox,
      OutboxOp.rowHeld,
      correlation: ChatCorrelation(
        chatId: chatId,
        clientMessageId: clientMessageId,
        scrollId: '${first + index}',
      ),
      fields: () => {'held': heldRows.length, 'strategy': strategy},
    );
  }

  /// See [OutgoingIdStrategy.retry].
  int? retry(
    ClientMessageId clientMessageId,
    IChatMessage Function(int position) build,
  ) {
    sync();
    if (_$held.remove(clientMessageId) case final from?) {
      // A held row never moves: it leaves (its id stays a hole) and the
      // message comes back as a new row at the end.
      target.removeRows([from]);
      final to = allocate(clientMessageId, build, restored: false);
      _counted(TailRebaseReason.retry);
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.outbox,
        OutboxOp.tailRebased,
        correlation: ChatCorrelation(
          chatId: chatId,
          clientMessageId: clientMessageId,
          scrollId: '$to',
        ),
        fields: () => {
          'reason': TailRebaseReason.retry.name,
          'rows': _$rows.length,
          'inserted': 0,
          'from': from,
        },
      );
      return to;
    }
    final index = _indexOf(clientMessageId);
    if (index < 0) return null;
    if (index == _$rows.length - 1) return _positionOf(clientMessageId);
    final before = _positions();
    _$rows
      ..removeAt(index)
      ..add(clientMessageId);
    _rebase(TailRebaseReason.retry, before, clientMessageId: clientMessageId);
    return _positionOf(clientMessageId);
  }

  /// See [OutgoingIdStrategy.remove].
  bool remove(ClientMessageId clientMessageId) =>
      removeAll([clientMessageId]).isNotEmpty;

  /// See [OutgoingIdStrategy.removeAll].
  Set<ClientMessageId> removeAll(List<ClientMessageId> clientMessageIds) {
    sync();
    // A held row never moves: it leaves through a removal, its id a hole.
    final heldLeaving = <ClientMessageId, int>{
      for (final id in clientMessageIds) id: ?_$held.remove(id),
    };
    if (heldLeaving.isNotEmpty) target.removeRows([...heldLeaving.values]);
    final leaving = {
      for (final id in clientMessageIds)
        if (_indexOf(id) >= 0) id,
    };
    if (leaving.isEmpty) return {...heldLeaving.keys};
    final before = _positions();
    _$rows.removeWhere(leaving.contains);
    _rebase(
      TailRebaseReason.removed,
      before,
      // One row names itself; a batch names only the rows it moved.
      clientMessageId: leaving.length == 1 ? leaving.single : null,
    );
    if (_$rows.isEmpty) _$start = null;
    return {...heldLeaving.keys, ...leaving};
  }

  /// See [OutgoingIdStrategy.confirm].
  int? confirm(ClientMessageId clientMessageId) {
    sync();
    if (_$held.remove(clientMessageId) case final position?) {
      target.releaseRow(position);
      return position;
    }
    final index = _indexOf(clientMessageId);
    if (index < 0) return null;
    if (holdsFailed) {
      // Confirmed where it sits: the rows above it are held there, since a
      // confirmed row ends the moving tail below them.
      final first = _start;
      for (var i = 0; i < index; i++) {
        _hold(_$rows[i], first + i);
      }
      final position = first + index;
      _$rows.removeRange(0, index + 1);
      _$start = _$rows.isEmpty ? null : position + 1;
      return position;
    }
    if (index > 0) {
      final before = _positions();
      _$rows
        ..removeAt(index)
        ..insert(0, clientMessageId);
      _rebase(
        TailRebaseReason.confirm,
        before,
        clientMessageId: clientMessageId,
      );
    }
    final position = _start;
    _$rows.removeAt(0);
    _$start = _$rows.isEmpty ? null : position + 1;
    return position;
  }

  int _indexOf(ClientMessageId clientMessageId) =>
      _$rows.indexOf(clientMessageId);

  /// The positions of the rows now, by identity: what a move compares
  /// against to report the rows it moved.
  Map<ClientMessageId, int> _positions() => {
    for (final (index, row) in _$rows.indexed) row: _start + index,
  };

  /// Writes the current order to the rows in one `rebaseTail` and reports
  /// it; [before] are the positions before the order changed.
  void _rebase(
    TailRebaseReason reason,
    Map<ClientMessageId, int> before, {
    ClientMessageId? clientMessageId,
    List<IChatMessage> insert = const [],
  }) {
    target.rebaseTail(order: tail, insert: insert);
    _counted(reason);
    _report(reason, before, clientMessageId: clientMessageId, insert: insert);
  }

  void _counted(TailRebaseReason reason) =>
      rebases.update(reason, (count) => count + 1, ifAbsent: () => 1);

  /// Reports the move [reason] made from [before]: one event per row whose
  /// position changed, then one for [clientMessageId] when it did not move.
  void _report(
    TailRebaseReason reason,
    Map<ClientMessageId, int> before, {
    ClientMessageId? clientMessageId,
    List<IChatMessage> insert = const [],
  }) {
    final diagnostics = ChatDiagnostics.current;
    if (!diagnostics.isEnabled(ChatEventLevel.debug)) return;
    var triggerMoved = false;
    for (final (index, row) in _$rows.indexed) {
      final to = _start + index;
      final from = before[row];
      if (from == null || from == to) continue;
      if (row == clientMessageId) triggerMoved = true;
      diagnostics.emit(
        ChatEventLevel.debug,
        ChatEventCategory.outbox,
        OutboxOp.tailRebased,
        correlation: ChatCorrelation(
          chatId: chatId,
          clientMessageId: row,
          scrollId: '$to',
        ),
        fields: () => {
          'reason': reason.name,
          'rows': _$rows.length,
          'inserted': insert.length,
          'from': from,
        },
      );
    }
    if (triggerMoved) return;
    diagnostics.emit(
      ChatEventLevel.debug,
      ChatEventCategory.outbox,
      OutboxOp.tailRebased,
      correlation: ChatCorrelation(
        chatId: chatId,
        clientMessageId: clientMessageId,
        scrollId: switch (clientMessageId == null
            ? null
            : _positionOf(clientMessageId)) {
          final position? => '$position',
          null => null,
        },
      ),
      fields: () => {
        'reason': reason.name,
        'rows': _$rows.length,
        'inserted': insert.length,
      },
    );
  }
}
