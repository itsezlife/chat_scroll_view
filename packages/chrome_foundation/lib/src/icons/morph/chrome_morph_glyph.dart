import 'dart:math' as math;

import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// A **morph glyph**: a stroke glyph with a closed set of states [S] that
/// morphs from one to another, some of whose states may spin (a busy ring).
///
/// A family says what its glyph looks like in every pose: [strokesAt] gives
/// the strokes from a state to a state at a progress, with the spinner's
/// clock for a state that spins. Everything else (which state is shown, the
/// progress over time, waiting for a spinner to come round, morphing on
/// from the frame on screen when a new state comes mid-morph) is the
/// `ChromeMorphGlyphController`'s, the same for every family. The look
/// (stroke [weight], [motion], the family's own measures) is the family
/// instance's fields, so a host restyles a glyph by constructing it with
/// other values; the defaults are the stock look.
///
/// Every pose of one family has one shape: as many strokes, stroke for
/// stroke as many points. That is what lets a morph that starts mid-morph
/// move point by point from whatever is on screen. A stroke a pose does not
/// show is collapsed (all its points on one spot) and is not drawn; nor is
/// one shorter than half its width ([isDot]), which would draw as a dot of
/// its round caps.
///
/// The base is open, not sealed: a host may add a family of its own (its
/// states are an enum of its own), and a redirecting factory could not keep
/// each family's state type.
@immutable
abstract class ChromeMorphGlyph<S extends Enum> {
  /// A family drawn on a [grid]-unit square with strokes [weight] grid units
  /// wide, morphing over [motion].
  const ChromeMorphGlyph({
    required this.weight,
    required this.motion,
    this.grid = 24,
  });

  /// The side of the design square.
  final double grid;

  /// The stroke width in grid units; it scales with the size.
  final double weight;

  /// How long a morph between two states takes, and its curve.
  final MotionSpec motion;

  /// The strokes, in grid units, from [from] to [to] at [value] (eased: 0
  /// is [from], 1 is [to]); [spin] is the spinner's clock, or null when the
  /// spinner has not started. A settled pose has [from] equal to [to].
  ///
  /// Every call returns the same shape (see the class doc).
  List<List<Offset>> strokesAt(S from, S to, double value, Duration? spin);

  /// Whether [state] spins: a spinner's clock runs while it is shown.
  bool spins(S state) => false;

  /// The eased progress into a spinning state from which its clock starts.
  double get spinLead => 1;

  /// The spinner's clock that a still spinner (instant motion speed) shows.
  Duration get stillSpin => Duration.zero;

  /// The spinner's clock, at [spin] or later, at which a morph from the
  /// spinning [from] to [to] may start. A spinner that has to come round to
  /// where the next shape starts makes the morph wait for it.
  Duration departureAt(S from, S to, Duration spin) => spin;

  /// How long a request for [state] waits before its morph starts; a new
  /// request meanwhile replaces it, so a state that comes and goes within
  /// the delay never shows.
  Duration delayInto(S state) => Duration.zero;

  /// How long the morph from [from] to [to] takes at normal speed.
  Duration durationOf(S from, S to) => motion.duration;

  /// Whether the glyph mirrors under a right-to-left text direction (a back
  /// arrow points to the start edge).
  bool get followsDirection => false;

  /// The strokes of [pose].
  ///
  /// A pose with an origin (a morph that started mid-morph) moves point by
  /// point from the origin to its target state's settled strokes.
  List<List<Offset>> strokesOf(ChromeMorphGlyphPose<S> pose) {
    final origin = pose.origin;
    if (origin == null) {
      return strokesAt(pose.from, pose.to, pose.value, pose.spin);
    }
    final target = strokesAt(pose.to, pose.to, 1, pose.spin);
    assert(
      _sameShape(origin, target),
      'every pose of a morph glyph has one shape',
    );
    final t = pose.value;
    return [
      for (var i = 0; i < target.length; i++)
        [
          for (var j = 0; j < target[i].length; j++)
            Offset.lerp(origin[i][j], target[i][j], t)!,
        ],
    ];
  }

  /// The stroke glyph [pose] draws: its strokes without the collapsed ones
  /// and the dots ([isDot]).
  ChromeStrokeGlyph glyphOf(ChromeMorphGlyphPose<S> pose) =>
      ChromeStrokeGlyph.polylines([
        for (final stroke in strokesOf(pose))
          if (!isDot(stroke)) stroke,
      ], grid: grid);

  /// Strokes [pose] in [color], its grid fitted to [size] and centred,
  /// mirrored across when [mirrored].
  void paint(
    Canvas canvas,
    Size size,
    Color color,
    ChromeMorphGlyphPose<S> pose, {
    bool mirrored = false,
  }) {
    if (mirrored) {
      canvas
        ..save()
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    glyphOf(pose).paint(canvas, size, color, weight: weight);
    if (mirrored) canvas.restore();
  }

  /// Whether [stroke] is collapsed: it has no length, so it is not drawn (a
  /// zero-length stroke would draw a dot of its round caps).
  static bool isCollapsed(List<Offset> stroke) {
    for (var i = 1; i < stroke.length; i++) {
      if ((stroke[i] - stroke[0]).distanceSquared > 1e-8) return false;
    }
    return true;
  }

  /// Whether [stroke] would draw as no more than a dot: it is collapsed, or
  /// shorter than half the stroke's [weight] (grid units).
  ///
  /// A stroke that shrinks into a point stays a dot as wide as the stroke
  /// until its last frame, and an eased morph spends many frames within a
  /// hair of its end, so the dot lingers. Below half the width the stroke
  /// is all cap: leaving it out drops a dot no wider than the stroke's own
  /// end, where drawing it on would keep one in view.
  bool isDot(List<Offset> stroke) {
    if (isCollapsed(stroke)) return true;
    final shortest = weight / 2;
    var length = 0.0;
    for (var i = 1; i < stroke.length; i++) {
      length += (stroke[i] - stroke[i - 1]).distance;
      if (length >= shortest) return false;
    }
    return true;
  }

  /// A collapsed stroke of [points] points at [at].
  static List<Offset> collapsed(Offset at, int points) =>
      List<Offset>.filled(points, at);

  /// [points] points evenly along the arc of [radius] about [centre] from
  /// [start] through [sweep] (radians, clockwise from the right).
  static List<Offset> arc(
    Offset centre,
    double radius,
    double start,
    double sweep,
    int points,
  ) => [
    for (var i = 0; i < points; i++)
      centre + Offset.fromDirection(start + sweep * i / (points - 1), radius),
  ];

  /// [points] turned by [angle] radians about [pivot].
  static List<Offset> turned(List<Offset> points, double angle, Offset pivot) {
    if (angle == 0) return points;
    final c = math.cos(angle);
    final s = math.sin(angle);
    return [
      for (final p in points)
        Offset(
          pivot.dx + (p.dx - pivot.dx) * c - (p.dy - pivot.dy) * s,
          pivot.dy + (p.dx - pivot.dx) * s + (p.dy - pivot.dy) * c,
        ),
    ];
  }

  static bool _sameShape(List<List<Offset>> a, List<List<Offset>> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].length != b[i].length) return false;
    }
    return true;
  }
}

/// What a morph glyph draws at one moment: from a state to a state at a
/// progress, the spinner's clock, and the frame a morph started from when
/// it started mid-morph.
@immutable
final class ChromeMorphGlyphPose<S extends Enum> {
  /// The settled [state].
  const ChromeMorphGlyphPose(S state, {this.spin})
    : from = state,
      to = state,
      value = 1,
      origin = null;

  /// The morph from [from] to [to] at [value] (eased, 0 to 1).
  const ChromeMorphGlyphPose.between(
    this.from,
    this.to,
    this.value, {
    this.spin,
    this.origin,
  });

  /// The state the morph leaves.
  final S from;

  /// The state the morph reaches.
  final S to;

  /// The eased progress from [from] (0) to [to] (1).
  final double value;

  /// The spinner's clock, or null while no spinner runs.
  final Duration? spin;

  /// The strokes on screen when this morph started mid-morph, or null for a
  /// morph from [from].
  final List<List<Offset>>? origin;

  /// Whether nothing moves but the spinner.
  bool get isSettled => from == to && origin == null;

  @override
  bool operator ==(Object other) =>
      other is ChromeMorphGlyphPose<S> &&
      other.from == from &&
      other.to == to &&
      other.value == value &&
      other.spin == spin &&
      identical(other.origin, origin);

  @override
  int get hashCode => Object.hash(from, to, value, spin, origin);

  @override
  String toString() => isSettled
      ? 'ChromeMorphGlyphPose(${to.name}, spin: $spin)'
      : 'ChromeMorphGlyphPose(${from.name} → ${to.name} at $value, '
            'spin: $spin${origin == null ? '' : ', from a frame'})';
}

/// Paints one pose of a morph [glyph]: the bare painter, for a host that
/// drives the pose itself (a progress of its own, a controller of its own).
class ChromeMorphGlyphPainter<S extends Enum> extends CustomPainter {
  /// Paints [pose] of [glyph] in [color].
  const ChromeMorphGlyphPainter({
    required this.glyph,
    required this.pose,
    required this.color,
    this.mirrored = false,
  });

  /// The family and its look.
  final ChromeMorphGlyph<S> glyph;

  /// What to draw.
  final ChromeMorphGlyphPose<S> pose;

  /// The stroke colour.
  final Color color;

  /// Whether to mirror across (a right-to-left direction).
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) =>
      glyph.paint(canvas, size, color, pose, mirrored: mirrored);

  @override
  bool shouldRepaint(ChromeMorphGlyphPainter<S> oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.pose != pose ||
      oldDelegate.color != color ||
      oldDelegate.mirrored != mirrored;
}
