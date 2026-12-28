import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/header/header_panel_policy.dart';
import 'package:chrome_foundation/src/header/header_panel_row.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_speed.dart';
import 'package:chrome_foundation/src/motion/header_panel_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where one row of a header panel stack is now.
@immutable
final class HeaderPanelSlot {
  const HeaderPanelSlot._({
    required this.row,
    required this.top,
    required this.extent,
    required this.frame,
    required this.separator,
    required this.isLeaving,
  });

  /// The row; for one that is leaving, as its screen last gave it.
  final HeaderPanelRow row;

  /// The row's top, from the top of the first row.
  final double top;

  /// The row's own height; null until it is measured.
  final double? extent;

  /// How the row is drawn now.
  final HeaderPanelFrame frame;

  /// How much of the line over the row is there, 0 to 1: none over the first
  /// row.
  final double separator;

  /// Whether the row is going (or its screen has taken it away and its hold
  /// runs): it is drawn, and takes no touch.
  final bool isLeaving;
}

/// The **header panel stack**, with no widgets: which rows are there, where
/// each one is at this moment, and one [height] for the screen to give its
/// list as an inset.
///
/// The screen gives the rows it has something to show for ([update]); the
/// [policy] says which of them show, in what order and with what motion.
/// The rows given at construction are there from the start: a screen that
/// opens while something is live shows it open, with no appear motion.
///
/// It notifies on every step of a change; [height] only when it is another
/// value. A listener added twice hears once, and after [dispose] every call
/// is a silent no-op. Neither [update] nor [policy] may be called while the tree builds:
/// what listens to [height] is laid out by it.
final class HeaderPanelController implements Listenable {
  /// A stack of [rows] under [policy], ticking on [vsync].
  HeaderPanelController({
    required TickerProvider vsync,
    required HeaderPanelPolicy policy,
    List<HeaderPanelRow> rows = const [],
  }) : _policy = policy {
    _clock = AnimationController(vsync: vsync, value: 1)..addListener(_onTick);
    _settle(rows, animate: false);
  }

  late final AnimationController _clock;
  final List<_Entry> _entries = [];
  final ValueNotifier<double> _height = ValueNotifier(0);
  final List<VoidCallback> _listeners = [];
  List<HeaderPanelRow> _rows = const [];
  final _Track _total = _Track(0);
  final _Track _presence = _Track(0);
  final _Track _padding = _Track(0);
  var _disposed = false;

  /// The stack's height with its padding: what the screen's list is inset by.
  ValueListenable<double> get height => _height;

  /// The rules. Giving others rearranges the rows at once, with no motion.
  HeaderPanelPolicy get policy => _policy;
  HeaderPanelPolicy _policy;
  set policy(HeaderPanelPolicy value) {
    if (_disposed || value == _policy) return;
    _policy = value;
    _settle(_rows, animate: false);
  }

  /// The speed of the motion; the stack's widget gives the scope's.
  ChromeMotionSpeed speed = ChromeMotionSpeed.normal;

  /// How much of the stack is there, 0 with no row and 1 with any: the
  /// opacity of what is drawn behind the rows.
  double get presence => _presence.now.clamp(0.0, 1.0);

  /// The height of the rows, without the padding.
  double get rowsHeight => _total.now;

  /// The height of every row that is drawn, those that are leaving among
  /// them: what [rowsHeight] never passes until another row comes. A screen
  /// whose list is laid out again by a new inset gives it the inset of this
  /// height, and moves the list by the rest.
  double get rowsRoom => math.max(
    _total.now,
    _entries.fold(0, (sum, entry) => sum + (entry.extent ?? 0)),
  );

  /// The rows that are drawn, from the top down, those that are leaving
  /// among them.
  List<HeaderPanelSlot> get slots => [
    for (final entry in _entries) entry.slot(_policy.motion),
  ];

  /// Whether a row of [id] shows and is not leaving.
  bool shows(Object id) =>
      _entries.any((entry) => entry.row.id == id && entry.present);

  /// Gives the stack its rows: every row the screen has something to show
  /// for, in any order. With [animate] false the change is there at once.
  void update(List<HeaderPanelRow> rows, {bool animate = true}) =>
      _settle(rows, animate: animate);

  /// Tells the stack the measured height of the row of [id], for a row with
  /// no extent of its own. The stack's widget does.
  void measured(Object id, double extent) {
    if (_disposed) return;
    for (final entry in _entries) {
      if (entry.row.id != id || entry.row.extent != null) continue;
      if (entry.extent == extent) return;
      final first = entry.extent == null;
      entry.extent = extent;
      _retarget(animate: !(first && entry.opensInPlace));
      return;
    }
  }

  @override
  void addListener(VoidCallback listener) {
    if (_disposed || _listeners.contains(listener)) return;
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  // From a copy: a listener may leave as it is told.
  void _notify() {
    for (final listener in [..._listeners]) {
      if (_listeners.contains(listener)) listener();
    }
  }

  void _settle(List<HeaderPanelRow> rows, {required bool animate}) {
    if (_disposed) return;
    assert(
      {for (final row in rows) row.id}.length == rows.length,
      'each row of a stack has an id of its own',
    );
    _rows = List.unmodifiable(rows);
    final shown = _policy.arrange(_rows);
    final given = {for (final row in _rows) row.id};
    final byId = {for (final entry in _entries) entry.row.id: entry};
    final kept = shown.any((row) => byId[row.id]?.present ?? false);
    final entering = [
      for (final row in shown)
        if (!(byId[row.id]?.present ?? false)) row,
    ];
    final leaving = [
      for (final entry in _entries)
        if (entry.present && !shown.any((row) => row.id == entry.row.id)) entry,
    ];
    bool samePlace(HeaderPanelRow a, HeaderPanelRow b) {
      final place = _policy.placeOf(a.kind);
      return place != null && place == _policy.placeOf(b.kind);
    }

    // A row takes another's place: its height is there already.
    bool swapsWith(HeaderPanelRow row, Iterable<HeaderPanelRow> others) =>
        others.isNotEmpty &&
        (!kept || others.any((other) => samePlace(row, other)));
    final leavingRows = [for (final entry in leaving) entry.row];

    for (final entry in leaving) {
      final hold = speed.scale(entry.row.leaveHold);
      final swaps = swapsWith(entry.row, entering);
      final replaced = given.contains(entry.row.id) || swaps;
      if (animate && !replaced && hold > Duration.zero) {
        entry.hold ??= Timer(hold, () => _release(entry));
      } else {
        entry
          ..drop()
          ..swaps = swaps;
      }
    }
    for (final (seat, row) in shown.indexed) {
      final entry = byId[row.id];
      if (entry == null) {
        _entries.add(
          _Entry(row, opensInPlace: !animate)
            ..seat = seat
            ..swaps = swapsWith(row, leavingRows),
        );
      } else {
        if (!entry.present) entry.swaps = swapsWith(row, leavingRows);
        entry
          ..keep()
          ..seat = seat
          ..row = row
          ..extent = row.extent ?? entry.extent;
      }
    }
    _retarget(animate: animate);
  }

  void _release(_Entry entry) {
    entry.drop();
    _retarget(animate: true);
  }

  // Points everything at where the present rows put it, from where it is.
  void _retarget({required bool animate}) {
    final present =
        [
          for (final entry in _entries)
            if (entry.present) entry,
        ]..sort((a, b) {
          final byRank = _policy
              .rankOf(a.row.kind)
              .compareTo(_policy.rankOf(b.row.kind));
          return byRank != 0 ? byRank : a.seat.compareTo(b.seat);
        });
    var top = 0.0;
    var index = 0;
    var changed = false;
    for (final entry in present) {
      final extent = entry.extent;
      if (extent == null) continue;
      if (entry.visibility.now == 0) {
        entry
          ..top = _Track(top)
          ..index = _Track(index.toDouble());
      } else {
        changed = entry.top.aim(top) || changed;
        changed = entry.index.aim(index.toDouble()) || changed;
      }
      changed = entry.visibility.aim(1) || changed;
      top += extent;
      index++;
    }
    for (final entry in _entries) {
      if (!entry.present) changed = entry.visibility.aim(0) || changed;
    }
    changed = _total.aim(top) || changed;
    changed = _presence.aim(index > 0 ? 1 : 0) || changed;
    changed = _padding.aim(_policy.padding.vertical) || changed;

    // Drawn from the top down; one that leaves keeps its place among them.
    _entries.sort((a, b) {
      final byTop = a.top.to.compareTo(b.top.to);
      return byTop != 0 ? byTop : (a.present ? 1 : 0) - (b.present ? 1 : 0);
    });

    if (!changed) {
      _sweep();
      _notify();
      return;
    }
    final spec = _policy.motion.change.withSpeed(speed);
    if (!animate || spec.duration == Duration.zero) {
      // The clock's jump moves everything (_onTick).
      _clock.value = 1;
      return;
    }
    // Every track starts where it is, so the clock runs over from zero.
    for (final track in _tracks) {
      track.from = track.now;
    }
    _clock.duration = spec.duration;
    unawaited(_clock.forward(from: 0));
    _notify();
  }

  Iterable<_Track> get _tracks sync* {
    yield _total;
    yield _presence;
    yield _padding;
    for (final entry in _entries) {
      yield entry.top;
      yield entry.index;
      yield entry.visibility;
    }
  }

  void _onTick() {
    // The clock going back to its start for a new change moves nothing.
    if (!_clock.isAnimating && _clock.value < 1) return;
    _move(_policy.motion.change.curve.transform(_clock.value));
  }

  void _move(double t) {
    for (final track in _tracks) {
      track.move(t);
    }
    if (t >= 1) _sweep();
    _notify();
    _height.value = rowsHeight + _padding.now * presence;
  }

  void _sweep() => _entries.removeWhere(
    (entry) => !entry.present && entry.visibility.now == 0,
  );

  /// Ends the motion and lets go of the listeners.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final entry in _entries) {
      entry.hold?.cancel();
    }
    _clock.dispose();
    _height.dispose();
    _listeners.clear();
  }
}

final class _Entry {
  _Entry(this.row, {required this.opensInPlace}) : extent = row.extent;

  HeaderPanelRow row;

  /// Whether the row came with no motion, so its first measure brings none.
  final bool opensInPlace;

  double? extent;

  /// The row's index among the ones shown, which parts rows of one rank.
  int seat = 0;

  /// Whether the row comes or goes in another's place.
  bool swaps = false;

  /// Whether the row belongs to the stack; one that does not is on its way
  /// out.
  bool present = true;

  /// The wait before the row goes.
  Timer? hold;

  _Track top = _Track(0);
  _Track index = _Track(0);
  final _Track visibility = _Track(0);

  void keep() {
    hold?.cancel();
    hold = null;
    present = true;
  }

  void drop() {
    hold?.cancel();
    hold = null;
    present = false;
  }

  HeaderPanelSlot slot(HeaderPanelMotion motion) {
    final shown = visibility.now.clamp(0.0, 1.0);
    final frame = shown == 1 ? HeaderPanelFrame.rest : motion.frameOf(shown);
    return HeaderPanelSlot._(
      row: row,
      top: top.now,
      extent: extent,
      frame: swaps ? frame.inPlace : frame,
      separator: shown * index.now.clamp(0.0, 1.0),
      isLeaving: !present || hold != null,
    );
  }
}

/// A number on its way from one value to another.
final class _Track {
  _Track(double value) : from = value, to = value, now = value;

  double from;
  double to;
  double now;

  bool aim(double value) {
    if (to == value) return false;
    to = value;
    return true;
  }

  void move(double t) => now = t == 1 ? to : lerpDouble(from, to, t)!;
}
