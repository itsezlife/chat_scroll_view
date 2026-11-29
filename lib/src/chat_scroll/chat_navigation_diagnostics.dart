import 'dart:async';

import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_chunk.dart';
import 'package:content_model/content_model.dart'
    show
        ChatCorrelation,
        ChatDiagnostics,
        ChatEventCategory,
        ChatEventLevel,
        DiagnosticOp;
import 'package:meta/meta.dart';

/// The operations of the diagnostics events the viewport's navigation and
/// the data under it emit through `ChatDiagnostics.current`, under the
/// `navigation` category.
///
/// The engine knows no chat and no message content: these events carry
/// scroll ids, chunk indices, counts and durations only. Together they let a
/// journal show where the reader went, what was fetched and dropped on the
/// way, what the screen showed while rows were loading, and where a
/// navigation ended.
///
/// Closed: an operation is added here with the path that emits it. Names are
/// stable, since logs filter by them.
enum ChatNavigationOp implements DiagnosticOp {
  /// A range fetch went out (debug): `fromId`, `toId`, `chunks` (the chunks
  /// it loads), `attempt`, and `unconfirmedThrough` (the newest row the
  /// engine wrote that no fetch has confirmed) when there is one.
  chunkRequested,

  /// A range fetch landed (debug): `fromId`, `toId`, `rows` returned,
  /// `absent` (slots it confirmed empty), `durationMs`.
  chunkServed,

  /// A fetched chunk came back with fewer rows than the chat held there
  /// (warning): `chunk`, `returned`, `heldBeforeEviction` (the rows the chunk
  /// held when it was evicted), `unconfirmedMissing` (rows the engine wrote,
  /// asked for, not returned) and `unconfirmedThrough`, with the scroll id of
  /// the first missing unconfirmed row. The source no longer serves rows the
  /// chat showed: they are gone from the chat.
  rowsUnserved,

  /// A range fetch failed (warning): `fromId`, `toId`, `attempt`,
  /// `retryInMs`, `error` (its type, never its message).
  chunkFailed,

  /// A chunk left the cache (debug): `chunk`, `rows` it held, `pass`
  /// (`outsideLayout` or `overBudget`), `layout` (the laid-out chunk range),
  /// `budget` (the chunk budget).
  chunkEvicted,

  /// Placeholder rows (known positions whose message is not loaded) came on
  /// screen (debug): `rows`, `firstId`, `lastId`, with the tail's fields
  /// (`ChatDataSource.navigationTailFields`).
  placeholdersShown,

  /// Placeholder rows stayed on screen past the watch's limit (warning):
  /// `rows`, `firstId`, `lastId`, `durationMs`, `chunks` (each placeholder
  /// chunk's index and status), `fetchInFlight`, with the tail's fields.
  /// Once per run of placeholders.
  placeholdersStuck,

  /// The screen showed no placeholder row again (debug): `durationMs` since
  /// the first one came, `peak` (most at once).
  placeholdersCleared,

  /// An animated navigation started (debug): `toNewest`, `atTail` before it,
  /// `loadPolicy`, with the target's scroll id.
  navigateRequested,

  /// An animated navigation ended (debug; warning for a navigation to the
  /// newest that did not end at the tail): `path`, `durationMs`, `toNewest`,
  /// `atTail`, `anchorId`, `lastVisibleId`, with the target's scroll id.
  navigateSettled,

  /// The scrollbar was grabbed or let go (debug): `phase` (`start` or
  /// `end`), `anchorId`, `jumps` (seats the grab made, at the end), with the
  /// tail's fields at the end.
  scrollbarGrab,
}

/// Watches the placeholder rows on screen for the navigation diagnostics:
/// reports when they come, when they stay past [stuckAfter], and when they
/// go.
///
/// A placeholder row is a known position (inside the known span, not
/// confirmed absent) whose message is not loaded. A run of them that stays
/// is the symptom a journal must show: rows the viewport waits on that no
/// fetch fills.
///
/// The viewport calls [afterLayout] with its visible ids after each normal
/// layout and [stop] when it detaches. Costs one level check per layout
/// while diagnostics are off.
@internal
final class ChatPlaceholderWatch {
  /// A watch that reports a run of placeholders shown for [stuckAfter].
  ChatPlaceholderWatch({this.stuckAfter = const Duration(seconds: 3)});

  /// How long a run of placeholders shows before it is reported stuck.
  final Duration stuckAfter;

  ChatDataSource? _source;
  ({int rows, int firstId, int lastId})? _shown;
  final Stopwatch _shownFor = Stopwatch();
  int _peak = 0;
  bool _reportedStuck = false;
  Timer? _stuckTimer;

  /// Reads the placeholders among [firstId]..[lastId] (the visible ids, or
  /// `null` when nothing is visible) of [source].
  void afterLayout(
    ChatDataSource source, {
    required int? firstId,
    required int? lastId,
  }) {
    if (!ChatDiagnostics.current.isEnabled(ChatEventLevel.warning)) {
      if (_shown != null) stop();
      return;
    }
    _source = source;
    final now = switch ((firstId, lastId)) {
      (final first?, final last?) => _placeholders(source, first, last),
      _ => null,
    };
    switch ((_shown, now)) {
      case (null, final shown?):
        _shown = shown;
        _peak = shown.rows;
        _reportedStuck = false;
        _shownFor
          ..reset()
          ..start();
        _stuckTimer = Timer(stuckAfter, _reportStuck);
        ChatDiagnostics.current.emit(
          ChatEventLevel.debug,
          ChatEventCategory.navigation,
          ChatNavigationOp.placeholdersShown,
          fields: () => {
            'rows': shown.rows,
            'firstId': shown.firstId,
            'lastId': shown.lastId,
            ...source.navigationTailFields,
          },
        );
      case (_?, final shown?):
        _shown = shown;
        if (shown.rows > _peak) _peak = shown.rows;
        if (_shownFor.elapsed >= stuckAfter) _reportStuck();
      case (_?, null):
        final durationMs = _shownFor.elapsedMilliseconds;
        final peak = _peak;
        _clear();
        ChatDiagnostics.current.emit(
          ChatEventLevel.debug,
          ChatEventCategory.navigation,
          ChatNavigationOp.placeholdersCleared,
          fields: () => {'durationMs': durationMs, 'peak': peak},
        );
      case (null, null):
        break;
    }
  }

  /// Ends the watch without a report (the viewport detached or diagnostics
  /// went off): a run still showing is forgotten.
  void stop() {
    _clear();
    _source = null;
  }

  void _clear() {
    _stuckTimer?.cancel();
    _stuckTimer = null;
    _shown = null;
    _shownFor
      ..stop()
      ..reset();
    _peak = 0;
    _reportedStuck = false;
  }

  void _reportStuck() {
    final shown = _shown;
    final source = _source;
    if (_reportedStuck || shown == null || source == null) return;
    if (source.isDisposed) return;
    _reportedStuck = true;
    _stuckTimer?.cancel();
    _stuckTimer = null;
    final durationMs = _shownFor.elapsedMilliseconds;
    ChatDiagnostics.current.emit(
      ChatEventLevel.warning,
      ChatEventCategory.navigation,
      ChatNavigationOp.placeholdersStuck,
      correlation: ChatCorrelation(scrollId: '${shown.firstId}'),
      fields: () => {
        'rows': shown.rows,
        'firstId': shown.firstId,
        'lastId': shown.lastId,
        'durationMs': durationMs,
        'chunks': _chunkStatuses(source, shown.firstId, shown.lastId),
        'fetchInFlight': source.hasInFlightFetch,
        ...source.navigationTailFields,
      },
    );
  }

  static ({int rows, int firstId, int lastId})? _placeholders(
    ChatDataSource source,
    int firstId,
    int lastId,
  ) {
    final oldest = source.oldestKnownId;
    final newest = source.newestKnownId;
    if (oldest == null || newest == null) return null;
    final from = firstId < oldest ? oldest : firstId;
    final to = lastId > newest ? newest : lastId;
    var rows = 0;
    int? first;
    int? last;
    for (var id = from; id <= to; id++) {
      if (source.getMessage(id) != null) continue;
      final chunk = source.chunkAt(ChatScrollChunk.chunkOf(id));
      if (chunk != null && chunk.isAbsentSlot(id - chunk.firstId)) continue;
      rows++;
      first ??= id;
      last = id;
    }
    if (first == null || last == null) return null;
    return (rows: rows, firstId: first, lastId: last);
  }

  // `39:valid 40:missing`: the status of each chunk under the placeholders.
  static String _chunkStatuses(ChatDataSource source, int firstId, int lastId) {
    final parts = <String>[];
    for (
      var ci = ChatScrollChunk.chunkOf(firstId);
      ci <= ChatScrollChunk.chunkOf(lastId);
      ci++
    ) {
      final status = switch (source.chunkAt(ci)?.status) {
        null => 'missing',
        final status when status.isFetching => 'fetching',
        final status when status.isError => 'error',
        final status when status.isDirty => 'dirty',
        _ => 'valid',
      };
      parts.add('$ci:$status');
    }
    return parts.join(' ');
  }
}
