import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A **stroke glyph**: an icon drawn as strokes of one width on a square
/// design grid, with round joins and round caps.
///
/// Every connected stroke is one contour, and the whole glyph is stroked by
/// one `drawPath`. That is the point of the type. A glyph drawn as separate
/// `drawLine` segments that meet at a corner gets a cap at each segment's
/// end instead of a join: the caps of segments whose ends do not coincide
/// exactly bulge out of the corner, and with antialiasing (or a translucent
/// colour) the overlapping edges composite twice, so the corner shows a bump.
/// One contour gets a true round join; one `drawPath` covers every pixel
/// once.
///
/// Two forms:
/// - [ChromeStrokeGlyph.pathData], compact path data (absolute `M`, `L`,
///   `C` and `Z`), which is what generated icon sets use;
/// - [ChromeStrokeGlyph.polylines], connected polylines, which is what a
///   hand-drawn glyph or a geometric morph builds.
///
/// [lerp] morphs one glyph into another. Glyphs of the same shape (as many
/// polylines, each with as many points) morph point by point; any other pair
/// morphs through their resampled outlines.
@immutable
sealed class ChromeStrokeGlyph {
  const ChromeStrokeGlyph({required this.grid})
    : assert(grid > 0, 'a glyph needs a positive grid');

  /// A glyph from compact path data on a [grid]-unit square.
  ///
  /// [data] holds absolute commands only: `M x y`, `L x y`,
  /// `C x1 y1 x2 y2 x y` and `Z`, with numbers separated by spaces or
  /// commas. The path is parsed once, on first use.
  const factory ChromeStrokeGlyph.pathData(String data, {double grid}) =
      ChromeStrokeGlyph$PathData;

  /// A glyph of connected polylines on a [grid]-unit square: each inner list
  /// is one stroke through its points.
  const factory ChromeStrokeGlyph.polylines(
    List<List<Offset>> strokes, {
    double grid,
  }) = ChromeStrokeGlyph$Polylines;

  /// The default stroke width, in grid units: 2 on a 24 grid.
  static const double defaultWeight = 2;

  /// The side of the design square, in the glyph's own units.
  final double grid;

  /// The glyph's outline in grid units, one contour per connected stroke.
  Path get path;

  /// Strokes the glyph in [color], its grid scaled to fit [size] and
  /// centred in it.
  ///
  /// [weight] is the stroke width in grid units, so it scales with the
  /// size: 2 on a 24 grid draws 2 at 24 and 4 at 48.
  void paint(
    Canvas canvas,
    Size size,
    Color color, {
    double weight = defaultWeight,
  }) {
    final scale = size.shortestSide / grid;
    canvas
      ..save()
      ..translate(
        (size.width - grid * scale) / 2,
        (size.height - grid * scale) / 2,
      )
      ..scale(scale)
      ..drawPath(path, strokePaint(color, weight: weight))
      ..restore();
  }

  /// The paint every stroke glyph is drawn with: [color], stroke [weight],
  /// round joins and caps.
  static Paint strokePaint(Color color, {double weight = defaultWeight}) =>
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = weight
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

  /// The glyph between [a] (at 0) and [b] (at 1).
  ///
  /// At 0 and 1 the result is [a] and [b] themselves, so a settled morph
  /// draws the exact glyph. Between them, two glyphs of the same shape (both
  /// [ChromeStrokeGlyph.polylines] with as many strokes, stroke for stroke as
  /// many points) move point by point: a hand-drawn morph stays exact. Any
  /// other pair is resampled: every contour becomes a polyline of
  /// [morphSamples] points evenly spaced along it, contours are paired
  /// longest first with the one nearest in centre and in length, and a
  /// contour without a partner shrinks to, or grows from, the point of the
  /// other glyph's strokes nearest its centre, over the same progress as
  /// the rest. [b]'s grid wins; [a] is scaled onto it.
  // ignore: prefer_constructors_over_static_methods
  static ChromeStrokeGlyph lerp(
    ChromeStrokeGlyph a,
    ChromeStrokeGlyph b,
    double t,
  ) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    if ((a, b) case (
      ChromeStrokeGlyph$Polylines(strokes: final from),
      ChromeStrokeGlyph$Polylines(strokes: final to),
    ) when a.grid == b.grid && _sameShape(from, to)) {
      return ChromeStrokeGlyph.polylines([
        for (var i = 0; i < from.length; i++)
          [
            for (var j = 0; j < from[i].length; j++)
              Offset.lerp(from[i][j], to[i][j], t)!,
          ],
      ], grid: b.grid);
    }
    return ChromeStrokeGlyph.polylines(
      _morphSampled(a.samples(b.grid), b.samples(b.grid), t),
      grid: b.grid,
    );
  }

  /// How many points each contour is resampled to for a morph between
  /// glyphs of different shapes. Enough that a circle of the full grid reads
  /// as round mid-morph (the chord sags under a hundredth of the grid).
  static const int morphSamples = 40;

  /// The glyph's contours as polylines of [morphSamples] points evenly
  /// spaced along each, on a grid of [toGrid] units.
  @visibleForTesting
  List<List<Offset>> samples(double toGrid) {
    final scale = toGrid / grid;
    return [
      for (final metric in path.computeMetrics())
        [
          for (var i = 0; i < morphSamples; i++)
            _pointAt(metric, metric.length * i / (morphSamples - 1)) * scale,
        ],
    ];
  }

  static Offset _pointAt(ui.PathMetric metric, double distance) =>
      metric.getTangentForOffset(distance)?.position ?? Offset.zero;

  static bool _sameShape(List<List<Offset>> a, List<List<Offset>> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].length != b[i].length) return false;
    }
    return true;
  }

  // Pairs contours greedily (an icon has a handful), the longest first, each
  // with the free contour nearest in centre and in length. Longest first,
  // because by centre alone a glyph's outline (a face's circle) pairs with
  // whatever small mark sits at the other glyph's centre (a key's dot), and
  // the outline shrinks to a dot mid-morph while the other outline grows
  // from nothing. Greedy is not optimal; it only has to keep big shapes on
  // big shapes and marks near marks, and it does.
  //
  // An unpaired contour collapses onto the other glyph's ink, not into its
  // own centre. A stroke collapsed to a point is still a dot as wide as the
  // stroke (its round caps), so a contour shrinking into its own centre
  // leaves a dot that stays on screen until the morph's last frame, and an
  // ease-out curve spends its last third within a few hundredths of the
  // end: the old icon's marks (a keyboard's keys) linger as dots inside the
  // new one and vanish late. Collapsed onto the nearest point of the other
  // glyph's strokes, the dot ends under that stroke, which covers it whole
  // (a dot on a stroke's centre line is no wider than the stroke), so the
  // contour is gone within the morph's own progress. A contour that grows
  // in starts the same way, hidden under the old glyph's ink.
  static List<List<Offset>> _morphSampled(
    List<List<Offset>> from,
    List<List<Offset>> to,
    double t,
  ) {
    final fromCentres = [for (final c in from) _centre(c)];
    final toCentres = [for (final c in to) _centre(c)];
    final fromLengths = [for (final c in from) _length(c)];
    final toLengths = [for (final c in to) _length(c)];
    final order = List<int>.generate(from.length, (i) => i)
      ..sort((a, b) => fromLengths[b].compareTo(fromLengths[a]));
    final freeTo = List<bool>.filled(to.length, true);
    final result = <List<Offset>>[];
    for (final i in order) {
      var best = -1;
      var bestCost = double.infinity;
      for (var j = 0; j < to.length; j++) {
        if (!freeTo[j]) continue;
        // A quarter of the length difference weighs as much as that much
        // distance between centres: a circle of the full grid and a dot are
        // far apart even when they share a centre.
        final dLength = (fromLengths[i] - toLengths[j]) / 4;
        final cost =
            (fromCentres[i] - toCentres[j]).distanceSquared + dLength * dLength;
        if (cost < bestCost) {
          best = j;
          bestCost = cost;
        }
      }
      final target = best < 0
          ? List<Offset>.filled(from[i].length, _nearestInk(to, fromCentres[i]))
          : to[best];
      if (best >= 0) freeTo[best] = false;
      result.add(_lerpPoints(from[i], _aligned(from[i], target), t));
    }
    for (var j = 0; j < to.length; j++) {
      if (!freeTo[j]) continue;
      final source = _nearestInk(from, toCentres[j]);
      result.add(
        _lerpPoints(List<Offset>.filled(to[j].length, source), to[j], t),
      );
    }
    return result;
  }

  // The sample of [contours] nearest [point]: a point on the glyph's ink.
  // A glyph without contours has no ink; then [point] itself.
  static Offset _nearestInk(List<List<Offset>> contours, Offset point) {
    var nearest = point;
    var best = double.infinity;
    for (final contour in contours) {
      for (final p in contour) {
        final d = (p - point).distanceSquared;
        if (d < best) {
          best = d;
          nearest = p;
        }
      }
    }
    return nearest;
  }

  // A closed contour has no natural first point: its samples start wherever
  // its path data does (a circle at its right, a rounded rectangle at its
  // top left). Mixed point by point from different starts, the points cut
  // across the shape and it shrinks mid-morph. So [target]'s loop is turned
  // (and, if that fits better, reversed) to line up with [from]'s before the
  // mix. An open contour keeps its ends but may run either way (a stroke
  // drawn backwards is the same stroke): it is reversed when that fits
  // better, or a chevron flipping over would cross itself mid-morph.
  static List<Offset> _aligned(List<Offset> from, List<Offset> target) {
    bool closed(List<Offset> c) =>
        c.length > 2 && (c.first - c.last).distanceSquared < 1e-6;
    if (from.length != target.length) return target;
    if (!closed(from) || !closed(target)) {
      double cost(List<Offset> to) {
        var sum = 0.0;
        for (var i = 0; i < from.length; i++) {
          sum += (from[i] - to[i]).distanceSquared;
        }
        return sum;
      }

      final reversed = target.reversed.toList();
      return cost(reversed) < cost(target) ? reversed : target;
    }
    // The loop without its repeated closing point.
    final loop = target.sublist(0, target.length - 1);
    final n = loop.length;
    var best = target;
    var bestCost = double.infinity;
    for (final reversed in [false, true]) {
      final ring = reversed ? loop.reversed.toList() : loop;
      for (var shift = 0; shift < n; shift++) {
        var cost = 0.0;
        for (var i = 0; i < n && cost < bestCost; i++) {
          cost += (from[i] - ring[(i + shift) % n]).distanceSquared;
        }
        if (cost < bestCost) {
          bestCost = cost;
          best = [
            for (var i = 0; i < n; i++) ring[(i + shift) % n],
            ring[shift],
          ];
        }
      }
    }
    return best;
  }

  static double _length(List<Offset> points) {
    var length = 0.0;
    for (var i = 1; i < points.length; i++) {
      length += (points[i] - points[i - 1]).distance;
    }
    return length;
  }

  static Offset _centre(List<Offset> points) {
    var sum = Offset.zero;
    for (final p in points) {
      sum += p;
    }
    return sum / math.max(points.length, 1).toDouble();
  }

  static List<Offset> _lerpPoints(List<Offset> a, List<Offset> b, double t) => [
    for (var i = 0; i < a.length; i++) Offset.lerp(a[i], b[i], t)!,
  ];
}

/// A [ChromeStrokeGlyph] from compact path data.
final class ChromeStrokeGlyph$PathData extends ChromeStrokeGlyph {
  /// A glyph of [data] on a [grid]-unit square.
  const ChromeStrokeGlyph$PathData(this.data, {super.grid = 24});

  /// Absolute `M`, `L`, `C` and `Z` commands.
  final String data;

  // Parsed once per glyph: the stock glyphs are const, so one parse serves
  // every icon that draws them.
  static final Expando<Path> _$paths = Expando<Path>('ChromeStrokeGlyph');

  @override
  Path get path => _$paths[this] ??= _parse(data);

  static final RegExp _$token = RegExp(
    r'[MLCZmlcz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  );

  static Path _parse(String data) {
    final tokens = [for (final m in _$token.allMatches(data)) m[0]!];
    final path = Path();
    var i = 0;
    double next() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      switch (tokens[i++]) {
        case 'M':
          path.moveTo(next(), next());
        case 'L':
          path.lineTo(next(), next());
        case 'C':
          path.cubicTo(next(), next(), next(), next(), next(), next());
        case 'Z':
          path.close();
        case final command:
          throw FormatException(
            'stroke glyph data takes absolute M, L, C and Z only',
            data,
            data.indexOf(command),
          );
      }
    }
    return path;
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeStrokeGlyph$PathData &&
      other.data == data &&
      other.grid == grid;

  @override
  int get hashCode => Object.hash(data, grid);
}

/// A [ChromeStrokeGlyph] of connected polylines.
final class ChromeStrokeGlyph$Polylines extends ChromeStrokeGlyph {
  /// A glyph of [strokes] on a [grid]-unit square.
  const ChromeStrokeGlyph$Polylines(this.strokes, {super.grid = 24});

  /// Each stroke's points, in order; a stroke of one point draws a dot.
  final List<List<Offset>> strokes;

  @override
  Path get path {
    final path = Path();
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      path.moveTo(stroke.first.dx, stroke.first.dy);
      // A stroke that ends where it starts (a ring) is closed: its ends
      // join. Left open, the two round caps overlap there and the overlap
      // antialiases into a bump on the ring.
      if (_isLoop(stroke)) {
        for (final point in stroke.skip(1).take(stroke.length - 2)) {
          path.lineTo(point.dx, point.dy);
        }
        path.close();
        continue;
      }
      for (final point in stroke.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      // A one-point stroke is a zero-length segment: its round caps draw
      // a dot, where a bare moveTo would draw nothing.
      if (stroke.length == 1) path.lineTo(stroke.first.dx, stroke.first.dy);
    }
    return path;
  }

  // Three points or more, the last on the first (as close as a sampled
  // circle's ends come), and not all on one spot (a dot, drawn by caps).
  static bool _isLoop(List<Offset> stroke) {
    if (stroke.length < 3) return false;
    if ((stroke.first - stroke.last).distanceSquared >= 1e-6) return false;
    return stroke.any((p) => (p - stroke.first).distanceSquared >= 1e-6);
  }

  @override
  bool operator ==(Object other) {
    if (other is! ChromeStrokeGlyph$Polylines ||
        other.grid != grid ||
        other.strokes.length != strokes.length) {
      return false;
    }
    for (var i = 0; i < strokes.length; i++) {
      if (!listEquals(other.strokes[i], strokes[i])) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    grid,
    Object.hashAll([for (final s in strokes) Object.hashAll(s)]),
  );
}
