import 'package:chat_outbox/src/ids/outgoing_id_strategy.dart';
import 'package:chat_outbox/src/ids/provisional_tail_order.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';

/// The id strategy for a backend with global or UUID ids: the host numbers
/// every row of the chat with its own sequential local ids and keeps the
/// server's id in its message model, never in the row's id.
///
/// No id is proposed to the server and no id conflicts. A row never moves
/// but by an incoming message, so a message keeps its place for good, as in
/// the reference clients (ADR 001 amendment "held rows"):
///
/// - a new row goes at the end;
/// - a failed row is held where it is ([fail]), with every row above it, so
///   later rows and incoming messages go below it;
/// - a row is confirmed where it sits ([confirm]), the rows above it held;
/// - a held row retried is removed, its id left a hole, and comes back as a
///   new row at the end ([retry]); deleted, it is removed and nothing
///   shifts ([remove]).
///
/// The host numbers an incoming message from [nextIncomingId] and hands it
/// to [incoming]: by default it lands above the rows still sending (below
/// every held one), which move up. With [appendIncoming] it goes after the
/// outgoing rows instead: [incoming] takes nothing (the host inserts the
/// message at [nextIncomingId], past the rows) and the rows above it are
/// held where they are. Rows placed after it form a new tail.
final class LocalIds implements OutgoingIdStrategy {
  /// The strategy of [chatId], writing [tail].
  LocalIds({
    required ChatId chatId,
    required OutgoingTailTarget tail,
    this.appendIncoming = false,
  }) : _order = ProvisionalTailOrder(
         chatId: chatId,
         strategy: 'localIds',
         target: tail,
         holdsFailed: true,
       );

  final ProvisionalTailOrder _order;

  /// Whether an incoming message goes after the outgoing rows instead of
  /// above them.
  final bool appendIncoming;

  @override
  String get name => _order.strategy;

  @override
  int get tip => _order.tip;

  /// None: the server's id lives in the host's model.
  @override
  int? get proposedId => null;

  /// The local id the host gives the next incoming message: `tip+1` while
  /// outgoing rows wait (they move up past it), otherwise, or with
  /// [appendIncoming], the id after the newest row.
  int get nextIncomingId => appendIncoming || _order.isEmpty
      ? _order.target.nextInsertId
      : _order.start;

  @override
  List<ClientMessageId> get tail => _order.tail;

  @override
  Map<String, int> get rebases => _order.rebaseCounts;

  @override
  int? positionOf(ClientMessageId clientMessageId) =>
      _order.positionOf(clientMessageId);

  @override
  void sync() => _order.sync();

  @override
  int allocate(
    ClientMessageId clientMessageId,
    IChatMessage Function(int position) row, {
    bool restored = false,
    int? at,
  }) => _order.allocate(clientMessageId, row, restored: restored, at: at);

  @override
  bool incoming(List<IChatMessage> messages) {
    if (!appendIncoming) return _order.insertBefore(messages);
    if (!_order.isEmpty) _order.settleBeforeAppend(messages);
    return false;
  }

  @override
  void fail(ClientMessageId clientMessageId) => _order.fail(clientMessageId);

  @override
  int? retry(
    ClientMessageId clientMessageId,
    IChatMessage Function(int position) row,
  ) => _order.retry(clientMessageId, row);

  @override
  Map<ClientMessageId, int> get held => _order.held;

  @override
  bool remove(ClientMessageId clientMessageId) =>
      _order.remove(clientMessageId);

  @override
  Set<ClientMessageId> removeAll(List<ClientMessageId> clientMessageIds) =>
      _order.removeAll(clientMessageIds);

  @override
  int? confirm(ClientMessageId clientMessageId) =>
      _order.confirm(clientMessageId);
}
