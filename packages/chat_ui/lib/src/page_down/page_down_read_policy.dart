import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';

/// Which of the rows on screen count as read.
///
/// Two readings, told apart by whether the reader has scrolled:
///
/// - **Scrolling**: the last row on screen is read once
///   [visibilityThreshold] of it (or of the band, for a row taller than the
///   band) shows. A row that left over the top is read by leaving
///   (`PageDownController` counts those).
/// - **At the open** the reader did nothing yet, so the rules are stricter.
///   The rows are taken one by one from the first unread, or all at once
///   ([_marksAll]) when they are plainly all in view.
///
/// | Row at the open | Read when |
/// | --- | --- |
/// | fills the band | never |
/// | taller than a quarter of the band | wholly in view |
/// | up to a quarter of the band | [visibilityThreshold] of it in view |
/// | the last row, up to a quarter of the band | a fifth of it in view |
/// | any, with three quarters or more of the unread still below | never |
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

  /// With at least this share of the unread below the last row on screen,
  /// the open reads nothing: the reader is at the start of a backlog.
  static const double _backlog = 0.75;

  /// How close to 1 a fraction counts as wholly in view.
  static const double _epsilon = 1e-4;

  /// The newest row [range] could make read past [baseline], or null for
  /// none; whether it is read is [reads]' to say. With no [baseline] it is
  /// the last row. [newest] is the chat's newest message, [scrolling]
  /// whether the reader has scrolled.
  int? candidate(
    ChatVisibleRange range, {
    required int? baseline,
    required int? newest,
    required bool scrolling,
  }) {
    final last = range.lastRow.id;
    if (baseline == null) return last;
    if (last <= baseline) return null;
    if (scrolling) return last;
    if (_startsBacklog(range, baseline, newest)) return null;
    if (_marksAll(range, baseline)) return last;
    final next = baseline + 1;
    return _readAtOpen(range, next) ? next : null;
  }

  /// Whether the [candidate] the same reading gave is in view enough to be
  /// read. The open's is by how it was chosen, unless there was no
  /// [baseline] to count from.
  bool reads(
    ChatVisibleRange range, {
    required int? baseline,
    required bool scrolling,
  }) => scrolling
      ? range.lastRow.visibleFraction >= visibilityThreshold
      : baseline != null;

  /// Whether the open stands at the start of a backlog: most of the unread
  /// is still below the last row on screen.
  bool _startsBacklog(ChatVisibleRange range, int baseline, int? newest) {
    if (newest == null) return false;
    final unread = newest - baseline;
    final below = newest - range.lastRow.id;
    return unread > 0 && below > 0 && below / unread >= _backlog;
  }

  /// Whether every unread row up to the last one on screen is read at once.
  /// Only the ends are measured, so no row may fill the band, and of two
  /// rows both ends count.
  bool _marksAll(ChatVisibleRange range, int baseline) {
    final unread = range.lastRow.id - baseline;
    if (unread <= 1 || range.anyRowFillsBand) return false;
    if (unread == 2 && !_firstUnreadRead(range, baseline + 1)) return false;
    return _lastRead(range);
  }

  bool _firstUnreadRead(ChatVisibleRange range, int id) =>
      switch ((range.firstRow, range.anchorNextRow)) {
        (final row, _) when row.id == id => _rowRead(range, row),
        (_, final row?) when row.id == id => _rowRead(range, row),
        _ => false,
      };

  /// Whether the row [id] is read at the open; false for one the viewport
  /// does not measure.
  bool _readAtOpen(ChatVisibleRange range, int id) {
    if (range.firstRow.id == id) return _rowRead(range, range.firstRow);
    if (range.lastRow.id == id) return _lastRead(range);
    return _firstUnreadRead(range, id);
  }

  bool _lastRead(ChatVisibleRange range) {
    final row = range.lastRow;
    final shortTail =
        !range.rowFillsBand(row) &&
        range.paintBandHeight > 0 &&
        row.height > 0 &&
        row.height <= range.paintBandHeight * _shortRow &&
        row.visibleFraction >= _shortTail;
    return shortTail || _rowRead(range, row);
  }

  bool _rowRead(ChatVisibleRange range, ChatVisibleRow row) {
    if (range.rowFillsBand(row)) return false;
    return row.height > range.paintBandHeight * _shortRow
        ? row.visibleFraction >= 1 - _epsilon
        : row.visibleFraction >= visibilityThreshold;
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
