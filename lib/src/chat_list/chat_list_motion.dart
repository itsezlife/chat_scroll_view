import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart' show Curve, Curves;

/// A row that left the list, still drawn where it was while the rows around
/// it move over it.
final class ChatListGhost<T> {
  /// [item], keyed [key], at slot [slot] (in rows from the top).
  const ChatListGhost(this.key, this.item, this.slot);

  /// The row's key.
  final Object key;

  /// What the row showed.
  final T item;

  /// Where it was, in rows from the top; a row mid-move may sit between
  /// two slots.
  final double slot;
}

/// How a chat list's rows move when its order changes, headless: positions
/// in rows (slots), over one progress from 0 to 1 that the skin animates.
///
/// | Change | Motion |
/// | --- | --- |
/// | A row moved (reorder, or rows shifting after an insert or a removal) | slides from where it was to its slot, no fade |
/// | Up to [fadeAbove] rows inserted | appear at once in their slot, the rows below sliding down |
/// | More rows inserted | each fades in |
/// | A row removed | stays drawn where it was, opaque, under the rows sliding over it, and goes at the end |
///
/// A change while a motion runs starts the next from where each row is
/// drawn then, so a row never jumps.
final class ChatListMotion<T> {
  /// The motion of the rows, the first set being [keys].
  ChatListMotion({List<Object> keys = const [], this.fadeAbove = 2})
    : _to = {for (var i = 0; i < keys.length; i++) keys[i]: i};

  /// How long a move takes: 180 ms, decelerating.
  static const Duration duration = Duration(milliseconds: 180);

  /// The curve of [duration].
  static const Curve curve = Curves.decelerate;

  /// How many rows may be inserted at once and still appear without a fade.
  final int fadeAbove;

  Map<Object, int> _to;
  Map<Object, double> _from = {};
  Set<Object> _fading = {};
  List<ChatListGhost<T>> _ghosts = [];

  /// Whether a motion is under way: [settle] ends it.
  bool get moving =>
      _from.isNotEmpty || _ghosts.isNotEmpty || _fading.isNotEmpty;

  /// The removed rows still drawn.
  List<ChatListGhost<T>> get ghosts => List.unmodifiable(_ghosts);

  /// The slot [key] is drawn at, at progress [t]; null for a key not in
  /// the list.
  double? slotOf(Object key, double t) {
    final to = _to[key];
    if (to == null) return null;
    final from = _from[key] ?? to.toDouble();
    return lerpDouble(from, to, t);
  }

  /// How far [key]'s row is drawn from its slot at progress [t], in rows.
  double offsetOf(Object key, double t) {
    final to = _to[key];
    if (to == null) return 0;
    return (slotOf(key, t) ?? 0) - to;
  }

  /// [key]'s opacity at progress [t].
  double opacityOf(Object key, double t) => _fading.contains(key) ? t : 1;

  /// The ghosts drawn with slot [slot]: those nearest it.
  Iterable<ChatListGhost<T>> ghostsAt(int slot) =>
      _ghosts.where((ghost) => ghost.slot.round() == slot);

  /// How many slots the list needs while ghosts sit past its end.
  int slotsFor(int count) {
    var slots = count;
    for (final ghost in _ghosts) {
      final needed = ghost.slot.round() + 1;
      if (needed > slots) slots = needed;
    }
    return slots;
  }

  /// The rows are now [keys], each showing the item [itemOf] gives for a
  /// key that leaves; [t] is the progress of the motion running (1 when
  /// none). Answers whether anything moves: the skin restarts its progress
  /// from 0 when it does.
  bool change(
    List<Object> keys,
    double t, {
    required T Function(Object key) itemOf,
  }) {
    final next = {for (var i = 0; i < keys.length; i++) keys[i]: i};
    final from = <Object, double>{};
    final inserted = <Object>[];
    var moved = false;
    for (final MapEntry(:key, value: slot) in next.entries) {
      final drawn = slotOf(key, t);
      if (drawn == null) {
        inserted.add(key);
        continue;
      }
      if (drawn == slot) continue;
      moved = true;
      from[key] = drawn;
    }
    final ghosts = [
      for (final ghost in _ghosts)
        if (t < 1 && !next.containsKey(ghost.key)) ghost,
      for (final key in _to.keys)
        if (!next.containsKey(key))
          ChatListGhost(key, itemOf(key), slotOf(key, t)!),
    ];
    _to = next;
    _from = from;
    _ghosts = ghosts;
    _fading = inserted.length > fadeAbove ? inserted.toSet() : {};
    return moved || ghosts.isNotEmpty || _fading.isNotEmpty;
  }

  /// Ends the motion: every row in its slot, the ghosts gone.
  void settle() {
    _from = {};
    _ghosts = [];
    _fading = {};
  }

  /// Takes [keys] as they are, with no motion (a folder switched).
  void reset(List<Object> keys) {
    _to = {for (var i = 0; i < keys.length; i++) keys[i]: i};
    settle();
  }
}
