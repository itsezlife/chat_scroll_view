import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/page_down/page_down_read_policy.dart';
import 'package:chat_ui/src/page_down/page_down_state.dart';
import 'package:chat_ui/src/page_down/page_down_viewport.dart';
import 'package:flutter/foundation.dart';

/// The page-down control of one open chat, with no widget: when it shows,
/// the unread count on its badge, how the count goes down as the reader
/// scrolls, and what a press does.
///
/// ## When it shows
///
/// | Trigger | Off the tail | At the tail |
/// | --- | --- | --- |
/// | scrolled [scrollAwayThreshold] toward newer in all | shows | stays away |
/// | scrolled toward older | goes, unless something is unread | stays away |
/// | something is unread | shows | stays away |
/// | [press], or any flight to the newest | goes until the flight ends | stays away |
/// | the tail is reached | — | goes at once |
///
/// After the chat opens, or jumps to a message, it stays away until the
/// rows stand still for a frame and those in view are read.
///
/// ## What is read
///
/// [baseline] is the newest message counted as seen; the badge counts the
/// messages after it ([PageDownReadPolicy] says which rows on screen move
/// it). It moves as rows come into view, as they leave over the top, and to
/// the newest at the tail. `isAtTail` may flicker while tall rows settle, so
/// the tail counts as reached once it holds for [stableTailFrames] frames,
/// or at once where the reader was on the way to it; and it reads the chat
/// only when the reader scrolled or flew there, never by opening near it.
///
/// While `reading` is false (the app hidden, a page over the chat, a
/// preview) nothing the list shows is read; once it turns true, what shows
/// then is. The user's own message always is: the user wrote it.
///
/// ## Listeners
///
/// [value] changes at most once per trigger, and listeners hear it after
/// the frame when the trigger came while one was being laid out. Adding the
/// same listener twice adds it once. After [dispose] every call is a silent
/// no-op.
///
/// One controller serves one open of one source: another source, or another
/// scroll controller, takes a new one over the same [baseline].
final class PageDownController implements ValueListenable<PageDownState> {
  /// A control over [viewport] and the messages of [dataSource].
  ///
  /// [baseline] is the host's, or the controller's own when null; unknown
  /// (null in it), it starts at the newest message, everything there
  /// counting as seen. [isSelfMessage] says which messages are the user's
  /// own: they never count.
  ///
  /// [reading] says whether the chat can be seen; null is always.
  /// [serverUnread] is the chat's unread count as the server counts it: the
  /// badge shows it while it is the smaller, as the messages after the
  /// baseline include own and deleted ones.
  ///
  /// [onPress] is asked before every press: true means the host went
  /// somewhere else (to the first unread message), and the press does
  /// nothing more.
  PageDownController({
    required PageDownViewport viewport,
    required ChatDataSource dataSource,
    ValueNotifier<int?>? baseline,
    bool Function(IChatMessage message)? isSelfMessage,
    ValueListenable<bool>? reading,
    ValueListenable<int?>? serverUnread,
    bool Function()? onPress,
    this.policy = const PageDownReadPolicy(),
    this.scrollAwayThreshold = 100,
    this.badgeHold = const Duration(milliseconds: 280),
    PageDownFrames frames = const PageDownFrames.scheduler(),
  }) : _viewport = viewport,
       _source = dataSource,
       _baseline = baseline ?? ValueNotifier(null),
       _ownsBaseline = baseline == null,
       _isSelfMessage = isSelfMessage,
       _reading = reading,
       _serverUnread = serverUnread,
       _onPress = onPress,
       _frames = frames {
    // Where the chat opened does not matter: what is there now is seen. An
    // empty chat has no baseline until its first message.
    _baseline.value ??= dataSource.newestKnownId;
    _heldCount = _liveCount;
    _$value = _compute();
    _$told = _$value;
    _viewport.isAtTail.addListener(_onAtTailChanged);
    _viewport.visibleRange.addListener(_onRangeChanged);
    _viewport.addScrollListener(_onScrollEvent);
    _source.addBoundaryListener(_onNewestChanged);
    _baseline.addListener(_refresh);
    _reading?.addListener(_onReadingChanged);
    _serverUnread?.addListener(_refresh);
  }

  /// How many frames in a row the viewport stands at the tail before the
  /// tail counts as reached.
  static const int stableTailFrames = 2;

  /// How many times the open reads the rows in view at most: a read moves
  /// the baseline, and the next row may then be read too.
  static const int _openPasses = 64;

  /// Which rows on screen count as read.
  final PageDownReadPolicy policy;

  /// How far toward newer messages the reader scrolls before the control
  /// shows with nothing unread, in logical pixels.
  final double scrollAwayThreshold;

  /// How long the badge keeps its number after a press: as long as the skin
  /// takes to fade the control out.
  final Duration badgeHold;

  final PageDownViewport _viewport;
  final ChatDataSource _source;
  final ValueNotifier<int?> _baseline;
  final bool _ownsBaseline;
  final bool Function(IChatMessage message)? _isSelfMessage;
  final ValueListenable<bool>? _reading;
  final ValueListenable<int?>? _serverUnread;
  final bool Function()? _onPress;
  final PageDownFrames _frames;

  // --- What shows ------------------------------------------------------------

  late PageDownState _$value;

  /// The value listeners heard last.
  late PageDownState _$told;

  final List<VoidCallback> _$listeners = [];
  final List<ValueChanged<bool>> _$shownListeners = [];

  /// Triggers being handled: [value] follows once the outermost is done.
  int _$depth = 0;
  bool _$tellPending = false;
  bool _$disposed = false;

  /// Whether scrolling or unread messages call for the control.
  bool _called = false;

  /// Whether the list flies to the newest: unread messages do not call for
  /// the control until it lands.
  bool _flying = false;

  /// Pixels scrolled toward newer since the control was last away.
  double _towardNewer = 0;

  /// Runs while the badge keeps its number after a press.
  Timer? _badgeTimer;
  int _heldCount = 0;
  bool _$pressing = false;

  // --- What is read ----------------------------------------------------------

  /// Whether the rows the chat opened or jumped to are still to be read.
  bool _openPending = true;
  bool _openCheckScheduled = false;

  /// Whether the reader scrolls: rows are read as they pass.
  bool _scrolling = false;

  /// Frames in a row the viewport stood at the tail.
  int _tailFrames = 0;

  /// Whether the tail counts as reached.
  bool _atStableTail = false;

  /// Whether the reader is on the way to the tail, so it counts as reached
  /// on the first frame there.
  bool _towardTail = false;

  // The last row and the first one seen by the last reading, and the rows
  // already read by coming into view: a row counts once.
  int? _lastRowId;
  double _lastRowFraction = 0;
  int? _firstRowId;
  final Set<int> _rowsRead = {};

  // --- Public ----------------------------------------------------------------

  @override
  PageDownState get value => _$value;

  /// The newest message counted as seen; null for a chat with none.
  ValueListenable<int?> get baseline => _baseline;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  @override
  void addListener(VoidCallback listener) {
    if (_$disposed || _$listeners.contains(listener)) return;
    _$listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) => _$listeners.remove(listener);

  /// Hears the control come (true) and go (false), and nothing of the
  /// badge: what a stack of controls lays itself out by.
  void addShownListener(ValueChanged<bool> listener) {
    if (_$disposed || _$shownListeners.contains(listener)) return;
    _$shownListeners.add(listener);
  }

  /// Stops [listener] hearing the control come and go.
  void removeShownListener(ValueChanged<bool> listener) =>
      _$shownListeners.remove(listener);

  /// The control was pressed: goes to the newest message, the control
  /// leaving at once; completes when the flight ends.
  ///
  /// A press while an earlier one still flies does nothing. The chat counts
  /// as read only if the flight ended at the tail: a drag may stop it on
  /// the way.
  Future<void> press() async {
    if (_$disposed || _$pressing) return;
    if (_onPress?.call() ?? false) return;
    final newest = _source.newestKnownId;
    if (newest == null) return;
    _$pressing = true;
    _run(() {
      _flying = true;
      _called = false;
      _towardNewer = 0;
      _towardTail = true;
      _holdBadge();
    });
    try {
      await _viewport.flyToNewest(newest);
    } finally {
      _$pressing = false;
      _run(() {
        _landAtNewest(newest);
        _flying = false;
        _scrolling = false;
        _openPending = false;
      });
    }
  }

  /// Stops following the chat. A baseline the host gave stays the host's.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _badgeTimer?.cancel();
    _viewport.isAtTail.removeListener(_onAtTailChanged);
    _viewport.visibleRange.removeListener(_onRangeChanged);
    _viewport.removeScrollListener(_onScrollEvent);
    _source.removeBoundaryListener(_onNewestChanged);
    _baseline.removeListener(_refresh);
    _reading?.removeListener(_onReadingChanged);
    _serverUnread?.removeListener(_refresh);
    _$listeners.clear();
    _$shownListeners.clear();
    if (_ownsBaseline) _baseline.dispose();
  }

  // --- Value -----------------------------------------------------------------

  /// Runs [change], then brings [value] up to date once, however much it
  /// changed.
  void _run(VoidCallback change) {
    if (_$disposed) return;
    _$depth++;
    try {
      change();
    } finally {
      _$depth--;
    }
    _refresh();
  }

  void _refresh() {
    if (_$disposed || _$depth > 0) return;
    if (_called && !_openPending) _releaseBadge();
    _$value = _compute();
    if (_frames.isBuilding) {
      if (_$tellPending) return;
      _$tellPending = true;
      _frames.afterFrame(() {
        _$tellPending = false;
        _tell();
      });
    } else {
      _tell();
    }
  }

  void _tell() {
    if (_$disposed || _$told == _$value) return;
    final wasShown = _$told.isShown;
    final now = _$told = _$value;
    for (final listener in List.of(_$listeners, growable: false)) {
      listener();
    }
    if (now.isShown == wasShown) return;
    for (final listener in List.of(_$shownListeners, growable: false)) {
      listener(now.isShown);
    }
  }

  PageDownState _compute() {
    final live = _liveCount;
    final shown = _called && !_openPending;
    // A press reads the chat on the way down: the badge goes with the
    // control, not before it.
    if (_badgeTimer == null && (shown || live == 0)) _heldCount = live;
    final count = live > 0 ? live : _heldCount;
    if (_openPending) return PageDownState.settling(count: count);
    if (shown) return PageDownState.shown(count: count);
    return _flying || _badgeTimer != null
        ? PageDownState.leaving(count: count)
        : PageDownState.hidden(count: count);
  }

  int get _liveCount => _atStableTail ? 0 : _unread;

  int get _unread {
    final newest = _source.newestKnownId;
    final baseline = _baseline.value;
    if (newest == null || baseline == null || _isOwn(newest)) return 0;
    final after = newest > baseline ? newest - baseline : 0;
    // Neither is below the true count: the ids after the baseline include
    // own and deleted messages, and the server counts from its own read
    // mark, which may lag. The smaller is the closer.
    return switch (_serverUnread?.value) {
      final server? when server < after => server,
      _ => after,
    };
  }

  bool _isOwn(int id) => switch (_source.getMessage(id)) {
    final message? => _isSelfMessage?.call(message) ?? false,
    null => false,
  };

  void _holdBadge() {
    _badgeTimer?.cancel();
    _badgeTimer = Timer(badgeHold, () {
      _badgeTimer = null;
      _refresh();
    });
  }

  void _releaseBadge() {
    _badgeTimer?.cancel();
    _badgeTimer = null;
  }

  // --- Showing ---------------------------------------------------------------

  /// Whether the control is called for, by where the list stands and what
  /// is unread. The raw tail flag is enough to send it away: only reads
  /// wait for a stable tail.
  void _judgeCall() {
    if (_viewport.isAtTail.value || _atStableTail) {
      _called = false;
      _towardNewer = 0;
      _flying = false;
    } else if (!_flying && _unread > 0) {
      _called = true;
    }
  }

  void _onScrolled(double delta) {
    if (delta == 0) return;
    _dropStaleTail();
    if (_viewport.isAtTail.value) {
      _towardNewer = 0;
      _called = false;
      _judgeTail();
      return;
    }
    if (delta > 0) {
      _towardNewer = 0;
      if (_unread == 0) _called = false;
    } else if (!_called) {
      _towardNewer -= delta;
      if (_towardNewer > scrollAwayThreshold) {
        _towardNewer = 0;
        _called = true;
      }
    }
    if (!_flying && _unread > 0) _called = true;
  }

  // --- The tail --------------------------------------------------------------

  void _onAtTailChanged() => _run(_judgeTail);

  void _judgeTail() {
    final wasStable = _atStableTail;
    if (!_viewport.isAtTail.value) {
      _tailFrames = 0;
      _atStableTail = false;
      if (wasStable) _judgeCall();
      return;
    }
    _tailFrames++;
    if (_called) {
      _called = false;
      _towardNewer = 0;
    }
    if (!_towardTail && _tailFrames < stableTailFrames) {
      // The flag may stay up without telling again: the next frame asks.
      _frames.afterFrame(() {
        if (_$disposed || _atStableTail || !_viewport.isAtTail.value) return;
        _run(_judgeTail);
      });
      return;
    }
    _atStableTail = true;
    if (wasStable) return;
    // Standing at the tail does not mean the rows above it were read: a
    // chat opened near its end may have tall unread rows mostly out of
    // view. Going there does.
    if (_towardTail || _scrolling) {
      _write(_source.newestKnownId);
      _scrolling = false;
      _openPending = false;
      _towardTail = false;
    }
    _judgeCall();
  }

  /// A flight to the newest stopped by a drag may leave the tail counted as
  /// reached while the list is visibly off it.
  void _dropStaleTail() {
    if (!_atStableTail || _viewport.isAtTail.value) return;
    _atStableTail = false;
    _tailFrames = 0;
  }

  /// The flight to [newest] ended: the chat is read if the list stands at
  /// the tail, now or once the next frame is laid out.
  void _landAtNewest(int newest) {
    void land() {
      _dropStaleTail();
      if (_viewport.isAtTail.value) {
        _write(newest);
        _atStableTail = true;
        _tailFrames = stableTailFrames;
      }
      _towardTail = false;
      _judgeCall();
    }

    if (_viewport.isAtTail.value) {
      land();
    } else {
      _frames.afterFrame(() => _run(land));
    }
  }

  // --- Reading ---------------------------------------------------------------

  bool get _isReading => _reading?.value ?? true;

  /// Moves the baseline to [id]. Unseen, it does not move forward, unless
  /// the message is the user's own ([own]).
  void _write(int? id, {bool own = false}) {
    final before = _baseline.value;
    if (before == id) return;
    final forward = before != null && id != null && id > before;
    if (forward && !own && !_isReading) return;
    _baseline.value = id;
  }

  void _readUpTo(int id) {
    final before = _baseline.value;
    if (before != null && id <= before) return;
    _write(id);
    _judgeCall();
  }

  void _onScrollEvent(ChatScrollEvent event) => _run(() {
    switch (event) {
      case ChatViewportScrolled(:final delta):
        _onScrolled(delta);
      case ChatUserDragStart():
        // A drag stops a flight to the newest: the list is not on the way
        // to the tail any more.
        final stopsFlight = _flying;
        _flying = false;
        _onReaderMoves(towardTail: !stopsFlight);
      case ChatUserDragEnd() || ChatFlingStart() || ChatProgrammaticScroll():
        _onReaderMoves(towardTail: true);
      case ChatProgrammaticJump(:final targetId):
        final toNewest = targetId == _source.newestKnownId;
        if (toNewest) _towardTail = true;
        _openPending = !toNewest;
      case ChatAnimateStart(:final targetId)
          when targetId == _source.newestKnownId:
        _towardTail = true;
        _openPending = false;
        _flying = true;
        _called = false;
        _towardNewer = 0;
        _judgeCall();
      case ChatAnimateEnd(:final targetId)
          when targetId == _source.newestKnownId:
        _flying = false;
        _landAtNewest(targetId);
      case ChatAnimateStart() || ChatAnimateEnd() || ChatFlingEnd():
        break;
    }
  });

  void _onReaderMoves({required bool towardTail}) {
    // A scroll no one sees (in a preview, the app hidden) reads nothing:
    // the rows are read as the open reads them once the chat is seen.
    if (_isReading) _scrolling = true;
    _openPending = false;
    _towardTail = towardTail;
    _readRows();
    _judgeCall();
  }

  void _onRangeChanged() => _run(_judgeRange);

  void _judgeRange() {
    if (_openPending) {
      if (_viewport.visibleRange.value != null) _awaitSettled();
    } else if (_scrolling) {
      _readRows();
    }
  }

  /// Reads the rows the chat opened at once the last one stood still for a
  /// frame: while rows load, the range names rows and shares that do not
  /// hold.
  void _awaitSettled() {
    if (_openCheckScheduled) return;
    _openCheckScheduled = true;
    final before = _viewport.visibleRange.value?.lastRow;
    _frames.afterFrame(() {
      _openCheckScheduled = false;
      if (_$disposed || !_openPending) return;
      final now = _viewport.visibleRange.value?.lastRow;
      final settled =
          now != null &&
          before != null &&
          now.id == before.id &&
          (now.visibleFraction - before.visibleFraction).abs() < 1e-4;
      if (settled) {
        _run(_readOpen);
      } else {
        _awaitSettled();
      }
    });
  }

  void _readOpen() {
    for (var pass = 0; pass < _openPasses; pass++) {
      final before = _baseline.value;
      _readRows();
      if (_baseline.value == before) break;
    }
    _openPending = false;
    _judgeCall();
  }

  /// The chat can be seen again: what shows now is read. At the tail that
  /// is the newest message, after a scroll the rows as a scroll reads them,
  /// before any as the open does (its own pass read nothing, unseen).
  void _onReadingChanged() => _run(() {
    if (!_isReading) return;
    if (_atStableTail) {
      if (_source.newestKnownId case final newest?) _readUpTo(newest);
    } else if (_scrolling) {
      _judgeRange();
    } else if (_viewport.visibleRange.value != null) {
      _forgetRows();
      _openPending = true;
      _readOpen();
    }
  });

  void _onNewestChanged() => _run(() {
    final newest = _source.newestKnownId;
    final baseline = _baseline.value;
    if (newest != null &&
        _isOwn(newest) &&
        (baseline == null || newest > baseline)) {
      _write(newest, own: true);
    } else if (_atStableTail) {
      // The list follows its tail: what arrives there is seen, and the tail
      // flag never moves to say so.
      _write(newest);
    } else if (baseline == null && newest != null) {
      // The first message of an empty chat, off the tail: it is unread.
      _write(newest - 1);
    }
    _judgeCall();
  });

  /// Reads the rows on screen now, up to one more message than before or
  /// all of them, as [policy] says.
  void _readRows() {
    if (!_openPending && !_scrolling && _viewport.isAtTail.value) return;
    final range = _viewport.visibleRange.value;
    if (range == null) return;
    if (_scrolling) _readRowsLeft(range);
    final baseline = _baseline.value;
    final row = policy.candidate(
      range,
      baseline: baseline,
      newest: _source.newestKnownId,
      scrolling: _scrolling,
    );
    if (row == null) return;
    final fraction = range.lastRow.visibleFraction;
    if (policy.reads(range, baseline: baseline, scrolling: _scrolling)) {
      final cameIntoView =
          row != _lastRowId ||
          (_lastRowFraction < policy.visibilityThreshold &&
              fraction >= policy.visibilityThreshold);
      if (cameIntoView && _rowsRead.add(row)) _readUpTo(row);
    } else if (!_scrolling && range.rowFillsBand(range.lastRow)) {
      // A tall row at the open is not taken as seen: the first scroll then
      // finds it coming into view.
      return;
    }
    _lastRowId = row;
    _lastRowFraction = fraction;
  }

  /// Each time the first row on screen rises, those above it left over the
  /// top and were seen: a tall one is read so, its share of the band
  /// staying full all the way through it.
  void _readRowsLeft(ChatVisibleRange range) {
    final baseline = _baseline.value;
    if (baseline == null) return;
    final before = _firstRowId;
    final first = _firstRowId = range.firstId;
    if (before == null || first <= before) return;
    final left = first - 1;
    if (left <= baseline) return;
    _readUpTo(left);
    _rowsRead.add(left);
  }

  void _forgetRows() {
    _lastRowId = null;
    _lastRowFraction = 0;
    _firstRowId = null;
    _rowsRead.clear();
  }
}
