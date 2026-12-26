import 'package:chrome_foundation/src/header/header_panel_kind.dart';
import 'package:flutter/widgets.dart';

/// One row of a header panel stack, as its screen gives it: present in the
/// list while there is something to show.
@immutable
final class HeaderPanelRow {
  /// A row of [kind] drawn by [builder].
  const HeaderPanelRow({
    required this.id,
    required this.kind,
    required this.builder,
    this.extent,
    this.leaveHold = Duration.zero,
  }) : assert(extent == null || extent >= 0, 'an extent is not negative');

  /// Which row this is, across updates; unique in its stack. A row that
  /// keeps its id keeps its state, whatever [kind] it turns into.
  final Object id;

  /// What the row is about: its place in the order and the rows it may
  /// stand in for.
  final HeaderPanelKind kind;

  /// Draws the row, across the stack's width at a height of its own.
  final WidgetBuilder builder;

  /// The row's height, when it is known before the row is laid out; null
  /// has it measured. A screen that opens with a measured row reports the
  /// row's height one frame late; one with a given extent reports it from
  /// the start.
  final double? extent;

  /// How long the row stays after its screen has taken it away, for one
  /// that finishes a motion of its own first (`HeaderPanelMotion.leaveHold`).
  /// A row another one replaces goes at once.
  final Duration leaveHold;

  @override
  String toString() => 'HeaderPanelRow($id, ${kind.name})';
}
