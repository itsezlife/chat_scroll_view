import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_group.dart';
import 'package:attach_sheet/src/policy/confirm_box_group_styles.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// Where the pictures of one media group are at this moment, and the drag that
/// puts them in another order.
///
/// It knows no widgets and no clock: its owner tells the layout ([show]), the
/// pointer ([grab], [move], [drop]) and, while [isMoving], the time
/// ([advance]); it notifies when a picture has another place.
///
/// | Told | The pictures |
/// | --- | --- |
/// | the first layout, one added or removed | are in their places at once |
/// | another layout of the same ones | settle into it, and the height with them |
/// | the same, but `settles: false` | are in their places at once |
/// | [grab] | all shrink; the held one is over the others |
/// | [move] | the held one goes with the pointer; the two beside the gap go apart |
/// | [drop], [release] | all settle from where they are |
///
/// Every motion starts from what is on the screen, so one that is caught or
/// turned on its way goes on from there.
final class ConfirmBoxAlbum with ChangeNotifier {
  /// An empty one, moved as [style] says.
  ConfirmBoxAlbum(this.style);

  /// The lengths, already at the speed of the motion around the box.
  ConfirmBoxGroupStyle style;

  final Map<AttachItemId, _Picture> _pictures = {};
  List<AttachItemId> _ids = const [];
  ConfirmBoxGroup _group = const ConfirmBoxGroup(places: [], height: 0);
  Duration _now = Duration.zero;
  late _Way<double> _height = const _Way.at(0, _double);
  late _Way<double> _lifted = const _Way.at(0, _double);

  AttachItemId? _held;
  AttachItemId? _top;
  Offset _pointer = Offset.zero;
  // Where in the held picture the pointer is, as a share of its size.
  Offset _grip = Offset.zero;
  int _gap = 0;

  static double _double(double a, double b, double t) => a + (b - a) * t;
  static Rect _rect(Rect a, Rect b, double t) => Rect.lerp(a, b, t)!;
  static Offset _offset(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;

  /// How far the pictures are lifted, 0 to 1: how much of
  /// [ConfirmBoxGroupStyle.shrink] each has lost on each side.
  double get lift => _lifted.valueAt(_now);

  /// The time it was last told.
  Duration get now => _now;

  /// The picture in the hand; null for none.
  AttachItemId? get held => _held;

  /// The one painted over the others: the held one, and after a drop the one
  /// that was.
  AttachItemId? get top => _top;

  /// The pictures, in their order.
  List<AttachItemId> get ids => _ids;

  /// How tall the group is now.
  double get height => _height.valueAt(_now);

  /// Whether something is on its way, so that it wants the time.
  bool get isMoving =>
      _height.isUnderWay(_now) ||
      _lifted.isUnderWay(_now) ||
      _pictures.values.any((picture) => picture.isUnderWay(_now));

  /// Where [id] is now, before it shrinks; empty for one not in the group.
  Rect rectOf(AttachItemId id) {
    final picture = _pictures[id];
    if (picture == null) return Rect.zero;
    final way = picture.way.valueAt(_now);
    if (id == _held) {
      return _pointer - Offset(_grip.dx * way.width, _grip.dy * way.height) &
          way.size;
    }
    return way.shift(
      picture.aside.valueAt(_now) * (style.shrink * _lifted.valueAt(_now)),
    );
  }

  /// The pictures are [ids], in the places of [group]. The same ones settle
  /// into them unless [settles] is false; others are there at once. Its owner
  /// draws anew after it: it notifies nobody.
  void show(
    List<AttachItemId> ids,
    ConfirmBoxGroup group, {
    bool settles = true,
  }) {
    assert(ids.length == group.places.length, 'Each picture has its place.');
    if (listEquals(ids, _ids) &&
        group.height == _group.height &&
        listEquals(group.places, _group.places)) {
      return;
    }
    final isSame =
        ids.length == _ids.length && ids.every(_pictures.containsKey);
    final motion = isSame && settles
        ? style.settle
        : MotionSpec(Duration.zero, style.settle.curve);
    final height = _height.valueAt(_now);
    if (!isSame && !ids.contains(_held)) _letGo();
    _pictures.removeWhere((id, _) => !ids.contains(id));
    _ids = List.unmodifiable(ids);
    _group = group;
    for (final (index, id) in _ids.indexed) {
      final place = group.places[index];
      final picture = _pictures[id];
      if (picture == null) {
        _pictures[id] = _Picture(place);
      } else {
        picture.way = _Way(
          // While one is held those beside the gap stay aside as they are.
          _held == null ? rectOf(id) : picture.way.valueAt(_now),
          place,
          _now,
          motion,
          _rect,
        );
        if (_held == null) picture.aside = const _Way.at(Offset.zero, _offset);
      }
    }
    _height = _Way(
      isSame ? height : group.height,
      group.height,
      _now,
      motion,
      _double,
    );
    _makeRoom();
  }

  /// Takes [id] at [point]; nothing while another is held.
  void grab(AttachItemId id, Offset point) {
    if (_held != null || !_pictures.containsKey(id)) return;
    final rect = rectOf(id);
    _held = _top = id;
    _pointer = point;
    _grip = rect.isEmpty
        ? Offset.zero
        : Offset(
            (point.dx - rect.left) / rect.width,
            (point.dy - rect.top) / rect.height,
          );
    _gap = _ids.indexOf(id);
    _lift(1);
    notifyListeners();
  }

  /// The pointer is at [point].
  void move(Offset point) {
    if (_held == null) return;
    _pointer = point;
    _makeRoom();
    notifyListeners();
  }

  /// Lets the held one go into the gap. The answer is where it was and where
  /// it goes, for the order its owner keeps, which then comes back by [show];
  /// null when that is the same.
  ({int from, int to})? drop() {
    final held = _held;
    if (held == null) return null;
    final from = _ids.indexOf(held);
    final to = _gap;
    release();
    return from == to ? null : (from: from, to: to);
  }

  /// Lets the held one go back to its place.
  void release() {
    if (_held == null) return;
    // Read before the hand lets go: they settle from here.
    final rects = [for (final id in _ids) rectOf(id)];
    _held = null;
    for (final (index, id) in _ids.indexed) {
      _pictures[id]
        ?..way = _Way(
          rects[index],
          _group.places[index],
          _now,
          style.settle,
          _rect,
        )
        ..aside = const _Way.at(Offset.zero, _offset);
    }
    _lift(0);
    notifyListeners();
  }

  /// The time is [now].
  void advance(Duration now) {
    if (now <= _now) return;
    final moved = isMoving;
    _now = now;
    if (moved) notifyListeners();
  }

  void _letGo() {
    if (_held == null) return;
    _held = null;
    _lift(0);
  }

  void _lift(double to) =>
      _lifted = _Way(_lifted.valueAt(_now), to, _now, style.lift, _double);

  // --- The gap ---

  void _makeRoom() {
    final held = _held;
    if (held == null) return;
    final from = _ids.indexOf(held);
    _gap = _gapFor(rectOf(held).center, from: from);
    final aside = _gap == from ? Offset.zero : _asideAt(_gap, from: from);
    // The one that stands where the held one goes, and the one on the other
    // side of the gap.
    final beside = _gap < from ? _gap - 1 : _gap + 1;
    for (final (index, id) in _ids.indexed) {
      final to = switch (index) {
        _ when _gap == from => Offset.zero,
        _ when index == _gap => aside,
        _ when index == beside => -aside,
        _ => Offset.zero,
      };
      final picture = _pictures[id];
      if (picture == null || picture.aside.end == to) continue;
      picture.aside = _Way(
        picture.aside.valueAt(_now),
        to,
        _now,
        style.neighbours,
        _offset,
      );
    }
  }

  Offset _asideAt(int gap, {required int from}) {
    final away = gap < from ? 1.0 : -1.0;
    return _isAlone(gap) ? Offset(0, away) : Offset(away, 0);
  }

  // The place the held picture goes to with its middle at [point]: beside the
  // picture it is over, or nearest to, on the side the point is on.
  int _gapFor(Offset point, {required int from}) {
    final places = _group.places;
    var at = places.indexWhere((place) => place.contains(point));
    if (at < 0) {
      at = from;
      var distance = (places[from].center - point).distanceSquared;
      for (final (index, place) in places.indexed) {
        final next = (place.center - point).distanceSquared;
        if (next < distance) (at, distance) = (index, next);
      }
    }
    final center = places[at].center;
    final isAfter = _isAlone(at) ? point.dy > center.dy : point.dx > center.dx;
    if (at < from && isAfter) return at + 1;
    if (at > from && !isAfter) return at - 1;
    return at;
  }

  // Whether neither the picture before it nor the one after it stands beside
  // it: it is passed up or down, not sideways.
  bool _isAlone(int index) {
    final places = _group.places;
    bool isBeside(int other) =>
        other >= 0 &&
        other < places.length &&
        math.min(places[other].bottom, places[index].bottom) >
            math.max(places[other].top, places[index].top);
    return !isBeside(index - 1) && !isBeside(index + 1);
  }
}

/// One picture: the way of its rect, and how far it stands aside, as a share
/// of the shrink.
final class _Picture {
  _Picture(Rect place) : way = _Way.at(place, ConfirmBoxAlbum._rect);

  _Way<Rect> way;
  _Way<Offset> aside = const _Way.at(Offset.zero, ConfirmBoxAlbum._offset);

  bool isUnderWay(Duration now) => way.isUnderWay(now) || aside.isUnderWay(now);
}

/// A value on its way from one to another.
final class _Way<T> {
  const _Way(this.begin, this.end, this.start, this.motion, this.lerp);

  /// At rest at [end].
  const _Way.at(this.end, this.lerp)
    : begin = end,
      start = Duration.zero,
      motion = const MotionSpec(Duration.zero, Curves.linear);

  final T begin;
  final T end;
  final Duration start;
  final MotionSpec motion;
  final T Function(T a, T b, double t) lerp;

  bool isUnderWay(Duration now) =>
      begin != end && now - start < motion.duration;

  T valueAt(Duration now) {
    if (!isUnderWay(now)) return end;
    final share = (now - start).inMicroseconds / motion.duration.inMicroseconds;
    return lerp(begin, end, motion.curve.transform(share.clamp(0, 1)));
  }
}
