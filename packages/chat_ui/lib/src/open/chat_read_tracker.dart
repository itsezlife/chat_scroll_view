import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/open/chat_read_gate.dart';
import 'package:chat_ui/src/open/unread_boundary_controller.dart';
import 'package:flutter/foundation.dart';

/// Where one chat's reads go: the host's outbox, its chat list and its
/// notifications.
///
/// Rows of the open chat are named by their scroll ids; the server may name
/// the same messages otherwise, and only the host knows how.
abstract interface class ChatReadSink {
  /// The server's read mark for a chat read up to the row [id], or null
  /// while the server has no message to name there: the read then waits for
  /// the next one.
  int? readMarkAt(int id);

  /// The server's id of the message at the row [id].
  int serverIdOf(int id);

  /// The chat was read up to the server's [upTo]. [incoming] are the server
  /// ids of the incoming messages this read took off the unread count, as
  /// far as the chat holds them.
  void markRead(int upTo, {required Set<int> incoming});

  /// Sends the read marks the host still holds back: the app may not come
  /// back, or the chat closes.
  void flush();

  /// Whether the reader can see the chat now, told on every change: a chat
  /// being seen shows no notifications.
  void visibilityChanged({required bool visible});
}

/// Turns what the reader has seen in one open chat into read marks.
///
/// [baseline] is the newest message counted as seen (a `PageDownController`
/// moves it as rows scroll by); [gate] says whether the chat can be seen at
/// all.
///
/// | Baseline | Gate | Effect |
/// | --- | --- | --- |
/// | set at the open, or first known after it | any | where reads start; not a read |
/// | moves past the last read | open | a read up to it |
/// | moves past the last read | closed | waits for the gate |
/// | moves back, or stays | any | nothing |
/// | goes away | any | the next one is where reads start |
/// | unchanged since the gate closed on it | opens | nothing |
/// | moved while the gate was closed | opens | one read up to it |
///
/// The baseline a chat opens with is not a read: where no read mark is
/// known, the newest message seeds it, and sending that would read the whole
/// chat at its open.
///
/// The host makes one tracker for the chat's screen, tells it the app's
/// visibility ([appShown], [appHidden]), and calls [open] once the chat's
/// source is there and [baseline] is at its read mark. After [dispose] every
/// call is a silent no-op.
final class ChatReadTracker {
  /// A tracker of [baseline] behind [gate], telling [sink]; [isSelfMessage]
  /// says which messages are the user's own.
  ///
  /// The sink hears at once whether the chat is visible, so [gate] is set
  /// up (its route, its preview) before.
  ChatReadTracker({
    required ValueListenable<int?> baseline,
    required ChatReadGate gate,
    required ChatReadSink sink,
    required bool Function(IChatMessage message) isSelfMessage,
  }) : _baseline = baseline,
       _gate = gate,
       _sink = sink,
       _isSelfMessage = isSelfMessage {
    _baseline.addListener(_onBaselineChanged);
    _gate.addListener(_onGateChanged);
    _reportVisible();
  }

  /// How far below the row read up to a read counts incoming messages: a
  /// read that jumps farther (to the tail of a long backlog) counts the
  /// last ones, and the server's count corrects the rest.
  static const int incomingSpan = 4096;

  final ValueListenable<int?> _baseline;
  final ChatReadGate _gate;
  final ChatReadSink _sink;
  final bool Function(IChatMessage message) _isSelfMessage;

  ChatDataSource? _source;
  UnreadBoundaryController? _boundary;
  Listenable? _historyStale;

  /// The row up to which the chat is read, or the baseline its reads start
  /// from; null until one is known.
  int? _readUpTo;

  bool? _$visible;
  bool _$disposed = false;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  /// Starts reading [source] from the baseline as it is now, in place of
  /// the chat open before.
  ///
  /// [historyStale] tells that the account could not list what changed in
  /// the chat: [boundary] then goes back to the first unread message after
  /// the read mark, found as its row loads.
  ///
  /// The baseline of a new source is set after [close]: a move under the
  /// old one would count as its read.
  void open(
    ChatDataSource source, {
    UnreadBoundaryController? boundary,
    Listenable? historyStale,
  }) {
    if (_$disposed) return;
    close();
    _source = source;
    _boundary = boundary;
    _historyStale = historyStale?..addListener(lookForUnread);
    _readUpTo = _baseline.value;
  }

  /// Looks for the first unread message after the baseline again, for the
  /// boundary given to [open]: what `historyStale` asks for, and what a host
  /// asks for itself when the account said so while the chat was opening.
  void lookForUnread() {
    final from = switch (_baseline.value) {
      final mark? => mark + 1,
      null => _source?.newestKnownId,
    };
    if (from != null) _boundary?.setPendingBoundary(from);
  }

  /// Stops reading the chat's source (it failed, or another takes its
  /// place).
  void close() {
    _historyStale?.removeListener(lookForUnread);
    _historyStale = null;
    _boundary = null;
    _source = null;
    _readUpTo = null;
  }

  /// The app is shown: the gate opens, and what shows now is read.
  void appShown() {
    if (_$disposed) return;
    _gate.appShown = true;
  }

  /// The app is hidden: the gate closes and the read marks held back go
  /// now.
  void appHidden() {
    if (_$disposed) return;
    _gate.appShown = false;
    _sink.flush();
  }

  /// Sends the read marks held back, tells the chat is not visible, and
  /// stops listening. The gate and the baseline stay the host's.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _baseline.removeListener(_onBaselineChanged);
    _gate.removeListener(_onGateChanged);
    close();
    _sink.flush();
    _report(visible: false);
  }

  void _onGateChanged() {
    if (_gate.value) _onBaselineChanged();
    _reportVisible();
  }

  void _reportVisible() => _report(visible: _gate.value);

  void _report({required bool visible}) {
    if (_$visible == visible) return;
    _$visible = visible;
    _sink.visibilityChanged(visible: visible);
  }

  void _onBaselineChanged() {
    final baseline = _baseline.value;
    if (baseline == null) {
      _readUpTo = null;
      return;
    }
    final from = _readUpTo;
    if (from == null) {
      _readUpTo = baseline;
      return;
    }
    final source = _source;
    if (baseline <= from || source?.newestKnownId == null) return;
    if (!_gate.value) return;
    final upTo = _sink.readMarkAt(baseline);
    if (upTo == null) return;
    _readUpTo = baseline;
    _sink.markRead(upTo, incoming: _incoming(source!, from, baseline));
  }

  /// The server ids of the incoming messages [source] holds after the row
  /// [from] up to [to].
  Set<int> _incoming(ChatDataSource source, int from, int to) => {
    for (var id = math.max(from + 1, to - incomingSpan); id <= to; id++)
      if (source.getMessage(id) case final message?
          when !_isSelfMessage(message))
        _sink.serverIdOf(id),
  };
}
