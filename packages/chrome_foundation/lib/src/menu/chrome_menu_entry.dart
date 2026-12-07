import 'package:flutter/widgets.dart';

/// One row of a **chrome menu**, whatever its look.
///
/// - An [action] is a row the user chooses, by a tap or by lifting a finger
///   slid onto it; choosing it closes the menu.
/// - A [page] opens a nested page of rows in place of the menu's rows, with a
///   back row on top (a swipe-back page); it is chosen as an action is but
///   keeps the menu open.
/// - A [gap] parts two groups of rows; a [subheader] names the group below
///   it in small muted text.
/// - A [custom] row is drawn by the host (a slider, a toggle row) and is never
///   chosen by a slide.
@immutable
sealed class ChromeMenuEntry {
  const ChromeMenuEntry._();

  /// A row named [label] with [icon] before it, running [onSelected] when
  /// chosen. A [destructive] row is drawn in the destructive colour; a row
  /// that is not [enabled] is drawn faded and cannot be chosen. A [checked]
  /// row carries a check mark at its end (true), an empty slot (false) or
  /// nothing (null). A [detail] follows the label in smaller, fainter words
  /// (an album's count after its name). An [accented] row is drawn in the
  /// accent colour: a toggle row that is on (a video's loop).
  const factory ChromeMenuEntry.action({
    required String id,
    required String label,
    required VoidCallback onSelected,
    Widget? icon,
    bool destructive,
    bool enabled,
    bool? checked,
    String? detail,
    bool accented,
  }) = ChromeMenuAction;

  /// A row named [label] that opens [entries] as a page of their own, with a
  /// back row named [backLabel] on top that returns to these rows.
  const factory ChromeMenuEntry.page({
    required String id,
    required String label,
    required String backLabel,
    required List<ChromeMenuEntry> entries,
    Widget? icon,
    Widget? trailing,
    bool enabled,
  }) = ChromeMenuPage;

  /// A band between two groups of rows.
  const factory ChromeMenuEntry.gap() = ChromeMenuGap;

  /// Small muted words naming the group below.
  const factory ChromeMenuEntry.subheader(String label) = ChromeMenuSubheader;

  /// A row [builder] draws; [height] is its height. [close] in the builder's
  /// handle closes the menu, for a row that acts and is done.
  const factory ChromeMenuEntry.custom({
    required ChromeMenuRowBuilder builder,
    required double height,
    double? minWidth,
  }) = ChromeMenuCustom;

  /// Whether a tap or a slide can choose this row now.
  bool get isChoosable => switch (this) {
    ChromeMenuAction(:final enabled) ||
    ChromeMenuPage(:final enabled) => enabled,
    ChromeMenuGap() || ChromeMenuSubheader() || ChromeMenuCustom() => false,
  };
}

/// Builds a [ChromeMenuEntry.custom] row; [menu] closes the menu.
typedef ChromeMenuRowBuilder =
    Widget Function(BuildContext context, ChromeMenuRowHandle menu);

/// What a custom row may ask of the menu it is in.
abstract interface class ChromeMenuRowHandle {
  /// Closes the menu, as a chosen action does.
  void close();
}

/// [ChromeMenuEntry.action].
final class ChromeMenuAction extends ChromeMenuEntry {
  /// An action row.
  const ChromeMenuAction({
    required this.id,
    required this.label,
    required this.onSelected,
    this.icon,
    this.destructive = false,
    this.enabled = true,
    this.checked,
    this.detail,
    this.accented = false,
  }) : super._();

  /// The row's name for a test or a host's own lookup.
  final String id;

  /// The row's words, which name it to assistive technology too.
  final String label;

  /// Words after the label, smaller and fainter; none when null.
  final String? detail;

  /// What the row does. It runs as the menu starts to close.
  final VoidCallback onSelected;

  /// The row's glyph, drawn in the icon slot; none leaves the slot empty.
  final Widget? icon;

  /// Whether the row is drawn in the destructive colour.
  final bool destructive;

  /// Whether the row can be chosen.
  final bool enabled;

  /// The check mark at the row's end: shown, an empty slot, or none.
  final bool? checked;

  /// Whether the label and the icon take the accent colour: a toggle row
  /// that is on. A toggle says its state by colour, not by a check mark.
  final bool accented;
}

/// [ChromeMenuEntry.page].
final class ChromeMenuPage extends ChromeMenuEntry {
  /// A row that opens a page.
  const ChromeMenuPage({
    required this.id,
    required this.label,
    required this.backLabel,
    required this.entries,
    this.icon,
    this.trailing,
    this.enabled = true,
  }) : super._();

  /// The row's name for a test or a host's own lookup.
  final String id;

  /// The row's words.
  final String label;

  /// The words of the page's back row.
  final String backLabel;

  /// The page's rows.
  final List<ChromeMenuEntry> entries;

  /// The row's glyph.
  final Widget? icon;

  /// What the row shows at its end (the value the page sets, such as a
  /// speed); none draws nothing.
  final Widget? trailing;

  /// Whether the row can be chosen.
  final bool enabled;
}

/// [ChromeMenuEntry.gap].
final class ChromeMenuGap extends ChromeMenuEntry {
  /// A gap.
  const ChromeMenuGap() : super._();
}

/// [ChromeMenuEntry.subheader].
final class ChromeMenuSubheader extends ChromeMenuEntry {
  /// A subheader saying [label].
  const ChromeMenuSubheader(this.label) : super._();

  /// The words.
  final String label;
}

/// [ChromeMenuEntry.custom].
final class ChromeMenuCustom extends ChromeMenuEntry {
  /// A host's row.
  const ChromeMenuCustom({
    required this.builder,
    required this.height,
    this.minWidth,
  }) : super._();

  /// Draws the row.
  final ChromeMenuRowBuilder builder;

  /// The row's height.
  final double height;

  /// The least width the row needs; the menu is at least this wide.
  final double? minWidth;
}
