import 'package:chat_composer/src/view/composer_metrics.dart';
import 'package:flutter/foundation.dart';

/// The measures of a composer island, tuned together: the chat's
/// ([ComposerIslandStyle.new] with nothing given, the [ComposerMetrics]
/// values), or a host's for a field elsewhere (a caption under media).
@immutable
final class ComposerIslandStyle {
  /// The chat's island, with the given measures replaced.
  const ComposerIslandStyle({
    this.height = ComposerMetrics.islandHeight,
    this.radius = ComposerMetrics.islandRadius,
    this.sideGap = ComposerMetrics.islandSideGap,
    this.fontSize = ComposerMetrics.fieldFontSize,
    this.lineHeight = ComposerMetrics.fieldLineHeight,
    this.topPad = ComposerMetrics.fieldTopPad,
    this.bottomPad = ComposerMetrics.fieldBottomPad,
    this.maxLines = ComposerMetrics.fieldMaxLines,
  });

  /// The height with one line of text and no header; the buttons in the row
  /// are no taller.
  final double height;

  /// The corner radius of the glass.
  final double radius;

  /// The gap between the island's side and the view's edge.
  final double sideGap;

  /// The font size of the text, before the text scale.
  final double fontSize;

  /// The line height of the text, as a multiple of [fontSize].
  final double lineHeight;

  /// The padding above the text.
  final double topPad;

  /// The padding below the text.
  final double bottomPad;

  /// The most lines the field grows to before it scrolls.
  final int maxLines;

  @override
  bool operator ==(Object other) =>
      other is ComposerIslandStyle &&
      other.height == height &&
      other.radius == radius &&
      other.sideGap == sideGap &&
      other.fontSize == fontSize &&
      other.lineHeight == lineHeight &&
      other.topPad == topPad &&
      other.bottomPad == bottomPad &&
      other.maxLines == maxLines;

  @override
  int get hashCode => Object.hash(
    height,
    radius,
    sideGap,
    fontSize,
    lineHeight,
    topPad,
    bottomPad,
    maxLines,
  );
}
