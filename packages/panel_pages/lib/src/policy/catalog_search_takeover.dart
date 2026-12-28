import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How search takes a catalogue page over, from the strip and the browsed
/// collections to the results, and back.
///
/// | | [atOnce] | [atResults] |
/// | --- | --- | --- |
/// | the strip goes | as search opens | as the first results show |
/// | the inline field pins | as search opens | as the first results show |
/// | before a query's first results | its cells as skeletons | what was there before |
/// | the change | in one frame | the page rises over the strip in [rise], what it shows now comes in over [fade] |
@immutable
final class CatalogSearchTakeover {
  /// The page waits for the results, and moves to them in [rise] and [fade].
  const CatalogSearchTakeover.atResults({
    this.rise = const Duration(milliseconds: 160),
    this.riseCurve = Curves.ease,
    this.fade = const Duration(milliseconds: 320),
    this.fadeCurve = Curves.easeOutQuint,
    this.fadeRise = 8,
  }) : waitsForResults = true;

  const CatalogSearchTakeover._atOnce()
    : waitsForResults = false,
      rise = Duration.zero,
      riseCurve = Curves.linear,
      fade = Duration.zero,
      fadeCurve = Curves.linear,
      fadeRise = 0;

  /// Search is the page from the moment it opens.
  static const CatalogSearchTakeover atOnce = CatalogSearchTakeover._atOnce();

  /// Whether the page stays as it is until the first results of a search, and
  /// shows one query's results until the next one's are there.
  final bool waitsForResults;

  /// How long the page takes to rise over the strip, or to come down again.
  final Duration rise;

  /// The curve of [rise].
  final Curve riseCurve;

  /// How long the results take to come in, or the collections to come back.
  final Duration fade;

  /// The curve of [fade].
  final Curve fadeCurve;

  /// How far under its place what comes in starts.
  final double fadeRise;

  @override
  bool operator ==(Object other) =>
      other is CatalogSearchTakeover &&
      other.waitsForResults == waitsForResults &&
      other.rise == rise &&
      other.riseCurve == riseCurve &&
      other.fade == fade &&
      other.fadeCurve == fadeCurve &&
      other.fadeRise == fadeRise;

  @override
  int get hashCode =>
      Object.hash(waitsForResults, rise, riseCurve, fade, fadeCurve, fadeRise);
}
