import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';

/// Up to which of the rows on screen the chat counts as read.
///
/// The rows between the first and the last one on screen are wholly in view,
/// so only the last one is measured:
///
/// | The last row on screen | Read up to |
/// | --- | --- |
/// | [visibilityThreshold] of it in view, or more | it |
/// | a fifth of it, up to a quarter of the band tall, before any scroll | it |
/// | less | the row above it, when that one is on screen |
///
/// A row taller than the band is measured against the band. How many messages
/// are unread below the screen makes no difference. A row that left over the
/// top is read by leaving (`PageDownController` counts those).
@immutable
final class PageDownReadPolicy {
  /// A policy whose rows count at [visibilityThreshold] of them in view.
  const PageDownReadPolicy({this.visibilityThreshold = 0.75})
    : assert(
        visibilityThreshold >= 0 && visibilityThreshold <= 1,
        'a share of a row, from 0 to 1',
      );

  /// The share of a row in view that makes it read.
  final double visibilityThreshold;

  /// A row up to this share of the band is short.
  static const double _shortRow = 0.25;

  /// The share of a short last row that is enough at the open: over the
  /// composer only the last of many short rows is cut.
  static const double _shortTail = 0.2;

  /// The row up to which the rows in [range] are read, or null for none;
  /// [scrolling] once the reader has scrolled.
  int? readUpTo(ChatVisibleRange range, {required bool scrolling}) {
    final last = range.lastRow;
    final short = last.height <= range.paintBandHeight * _shortRow;
    final enough = short && !scrolling
        ? math.min(_shortTail, visibilityThreshold)
        : visibilityThreshold;
    if (last.visibleFraction >= enough) return last.id;
    return last.id > range.firstRow.id ? last.id - 1 : null;
  }

  @override
  bool operator ==(Object other) =>
      other is PageDownReadPolicy &&
      other.visibilityThreshold == visibilityThreshold;

  @override
  int get hashCode => visibilityThreshold.hashCode;

  @override
  String toString() => 'PageDownReadPolicy($visibilityThreshold)';
}
