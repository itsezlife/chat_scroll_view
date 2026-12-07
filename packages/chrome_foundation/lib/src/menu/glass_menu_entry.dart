import 'package:flutter/widgets.dart';

/// One row of a **glass menu**.
///
/// An [action] is a row the user chooses, by a tap or by lifting a finger
/// dragged onto it; a [gap] parts two groups of rows; a [custom] row is
/// drawn by the host and never chosen by a drag.
@immutable
sealed class GlassMenuEntry {
  const GlassMenuEntry._();

  /// A row named [label] with [icon] before it, running [onSelected] when
  /// chosen. A [destructive] row is drawn in the destructive colour; a row
  /// that is not [enabled] is drawn faded and cannot be chosen.
  const factory GlassMenuEntry.action({
    required String id,
    required String label,
    required VoidCallback onSelected,
    Widget? icon,
    bool destructive,
    bool enabled,
  }) = GlassMenuAction;

  /// A band between two groups of rows.
  const factory GlassMenuEntry.gap() = GlassMenuGap;

  /// A row [builder] draws; [height] is its height.
  const factory GlassMenuEntry.custom({
    required WidgetBuilder builder,
    required double height,
  }) = GlassMenuCustom;
}

/// [GlassMenuEntry.action].
final class GlassMenuAction extends GlassMenuEntry {
  /// An action row.
  const GlassMenuAction({
    required this.id,
    required this.label,
    required this.onSelected,
    this.icon,
    this.destructive = false,
    this.enabled = true,
  }) : super._();

  /// The row's name for a test or a host's own lookup.
  final String id;

  /// The row's words, which name it to assistive technology too.
  final String label;

  /// What the row does. It runs as the menu starts to close.
  final VoidCallback onSelected;

  /// The row's glyph, drawn in the icon slot; none leaves the slot empty.
  final Widget? icon;

  /// Whether the row is drawn in the destructive colour.
  final bool destructive;

  /// Whether the row can be chosen.
  final bool enabled;
}

/// [GlassMenuEntry.gap].
final class GlassMenuGap extends GlassMenuEntry {
  /// A gap.
  const GlassMenuGap() : super._();
}

/// [GlassMenuEntry.custom].
final class GlassMenuCustom extends GlassMenuEntry {
  /// A host's row.
  const GlassMenuCustom({required this.builder, required this.height})
    : super._();

  /// Draws the row.
  final WidgetBuilder builder;

  /// The row's height.
  final double height;
}
