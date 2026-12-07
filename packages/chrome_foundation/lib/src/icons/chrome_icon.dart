import 'package:chrome_foundation/src/icons/chrome_icon_id.dart';
import 'package:chrome_foundation/src/icons/chrome_icon_painter.dart';
import 'package:chrome_foundation/src/icons/chrome_icon_scope.dart';
import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_motion.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:flutter/widgets.dart';
import 'package:morphnext/morphnext.dart';

/// Draws the **chrome icon** [id] through the registry in scope.
///
/// Size and colour default to the ambient `IconTheme`. A semantic label is
/// exposed only when [semanticLabel] is given; a decorative icon stays out of
/// the semantics tree.
class ChromeIcon extends StatelessWidget {
  /// An icon for [id].
  const ChromeIcon(
    this.id, {
    this.size,
    this.color,
    this.semanticLabel,
    super.key,
  });

  /// The semantic icon id.
  final ChromeIconId id;

  /// Logical size; defaults to the icon theme size, then 24.
  final double? size;

  /// Single colour; defaults to the icon theme colour.
  final Color? color;

  /// Label announced for the icon, or null to exclude it from semantics.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final painter = ChromeIconScope.of(context).painterFor(id);
    return switch (painter) {
      // Nothing morphs here, so an upright, unscaled glyph is built bare.
      ChromeIconPainter$Font(:final icon, turn: 0, scale: 1) => Icon(
        icon,
        size: size,
        color: color,
        semanticLabel: semanticLabel,
      ),
      ChromeIconPainter$Font(:final icon, :final turn, :final scale) =>
        _FontIcon(
          box: size ?? IconTheme.of(context).size ?? _defaultSize,
          turn: turn,
          scale: scale,
          child: (glyphSize) => Icon(
            icon,
            size: glyphSize,
            color: color,
            semanticLabel: semanticLabel,
          ),
        ),
      final ChromeIconPainter$Stroke stroke => _PaintedIcon(
        paint: _StrokeFrame.of(stroke).paint,
        size: size ?? IconTheme.of(context).size ?? _defaultSize,
        color: color ?? IconTheme.of(context).color ?? _defaultColor,
        semanticLabel: semanticLabel,
      ),
      ChromeIconPainter$Paint(:final paint) => _PaintedIcon(
        paint: paint,
        size: size ?? IconTheme.of(context).size ?? _defaultSize,
        color: color ?? IconTheme.of(context).color ?? _defaultColor,
        semanticLabel: semanticLabel,
      ),
    };
  }
}

/// Draws the **chrome icon** [id] and animates when [id] changes.
///
/// Between two font glyphs (the stock icons among them) the filled outlines
/// morph on an interruptible spring, via morphnext, which no host needs to
/// import. Between two stroke glyphs the strokes morph
/// (`ChromeStrokeGlyph.lerp`) over the `iconMorph` motion role,
/// interruptible too: a new id mid-morph morphs on from the shape on
/// screen. Either way a change of turn or scale animates with the
/// shape. Any other change (a custom painted icon, or a stroke glyph to a
/// font glyph) cross-fades over the `fade` motion role. Under instant motion
/// speed the new icon appears at once.
class AnimatedChromeIcon extends StatelessWidget {
  /// An icon for [id] that animates changes of [id].
  const AnimatedChromeIcon(
    this.id, {
    this.size,
    this.color,
    this.semanticLabel,
    super.key,
  });

  /// The semantic icon id.
  final ChromeIconId id;

  /// Logical size; defaults to the icon theme size, then 24.
  final double? size;

  /// Single colour; defaults to the icon theme colour.
  final Color? color;

  /// Label announced for the icon, or null to exclude it from semantics.
  final String? semanticLabel;

  // All font glyphs share one key so the switcher keeps one morphing widget;
  // all stroke glyphs share another.
  static const ValueKey<String> _fontKey = ValueKey<String>('font');
  static const ValueKey<String> _strokeKey = ValueKey<String>('stroke');

  @override
  Widget build(BuildContext context) {
    final motion = ChromeMotionScope.of(context);
    if (motion.speed.isInstant) {
      return ChromeIcon(
        id,
        size: size,
        color: color,
        semanticLabel: semanticLabel,
      );
    }
    final painter = ChromeIconScope.of(context).painterFor(id);
    return AnimatedSwitcher(
      duration: motion.durationOf(MotionRole.fade),
      switchInCurve: motion.curveOf(MotionRole.fade),
      switchOutCurve: motion.curveOf(MotionRole.fade),
      child: switch (painter) {
        ChromeIconPainter$Font(:final icon, :final turn, :final scale) =>
          TweenAnimationBuilder<Offset>(
            key: _fontKey,
            // dx the turn, dy the scale: one tween, so both settle together.
            tween: Tween<Offset>(end: Offset(turn, scale)),
            duration: motion.durationOf(MotionRole.iconMorph),
            curve: motion.curveOf(MotionRole.iconMorph),
            builder: (context, value, _) => _FontIcon(
              box: size ?? IconTheme.of(context).size ?? _defaultSize,
              turn: value.dx,
              scale: value.dy,
              child: (glyphSize) => AnimatedMorphIcon(
                icon: icon,
                size: glyphSize,
                color: color,
                spring: MorphSprings.snappy,
                semanticLabel: semanticLabel,
              ),
            ),
          ),
        final ChromeIconPainter$Stroke stroke => _MorphingStrokeIcon(
          key: _strokeKey,
          painter: stroke,
          duration: motion.durationOf(MotionRole.iconMorph),
          curve: motion.curveOf(MotionRole.iconMorph),
          size: size ?? IconTheme.of(context).size ?? _defaultSize,
          color: color ?? IconTheme.of(context).color ?? _defaultColor,
          semanticLabel: semanticLabel,
        ),
        ChromeIconPainter$Paint() => ChromeIcon(
          id,
          key: ValueKey<String>(id.value),
          size: size,
          color: color,
          semanticLabel: semanticLabel,
        ),
      },
    );
  }
}

const double _defaultSize = 24;

/// A font glyph in a [box]-sized square, drawn at [scale] of it and turned by
/// [turn].
///
/// The tree has one shape whatever the turn and scale: a turn that leaves or
/// reaches zero mid-morph must not remount the glyph, or the morph restarts as
/// a pop.
class _FontIcon extends StatelessWidget {
  const _FontIcon({
    required this.box,
    required this.turn,
    required this.scale,
    required this.child,
  });

  final double box;
  final double turn;
  final double scale;
  final Widget Function(double glyphSize) child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: box,
    child: Center(
      child: Transform.rotate(angle: turn, child: child(box * scale)),
    ),
  );
}

const Color _defaultColor = Color(0xFF000000);

class _PaintedIcon extends StatelessWidget {
  const _PaintedIcon({
    required this.paint,
    required this.size,
    required this.color,
    required this.semanticLabel,
  });

  final ChromeIconPaint paint;
  final double size;
  final Color color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final icon = SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _FunctionPainter(paint, color)),
    );
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: icon);
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(child: icon),
    );
  }
}

class _FunctionPainter extends CustomPainter {
  const _FunctionPainter(this.paintIcon, this.color);

  final ChromeIconPaint paintIcon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintIcon(canvas, size, color);

  @override
  bool shouldRepaint(_FunctionPainter oldDelegate) =>
      oldDelegate.paintIcon != paintIcon || oldDelegate.color != color;
}

/// One frame of a stroke icon: a glyph, its weight, turn and scale.
@immutable
final class _StrokeFrame {
  const _StrokeFrame(this.glyph, this.weight, this.turn, this.scale);

  factory _StrokeFrame.of(ChromeIconPainter$Stroke painter) =>
      _StrokeFrame(painter.glyph, painter.weight, painter.turn, painter.scale);

  final ChromeStrokeGlyph glyph;
  final double weight;
  final double turn;
  final double scale;

  // ignore: prefer_constructors_over_static_methods
  static _StrokeFrame lerp(_StrokeFrame a, _StrokeFrame b, double t) =>
      _StrokeFrame(
        ChromeStrokeGlyph.lerp(a.glyph, b.glyph, t),
        a.weight + (b.weight - a.weight) * t,
        a.turn + (b.turn - a.turn) * t,
        a.scale + (b.scale - a.scale) * t,
      );

  void paint(Canvas canvas, Size size, Color color) {
    final centre = size.center(Offset.zero);
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(turn)
      ..scale(scale)
      ..translate(-centre.dx, -centre.dy);
    glyph.paint(canvas, size, color, weight: weight);
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      other is _StrokeFrame &&
      other.glyph == glyph &&
      other.weight == weight &&
      other.turn == turn &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(glyph, weight, turn, scale);
}

/// A stroke icon that morphs to each new painter it is given.
///
/// A new painter mid-morph starts from the frame on screen, not from the
/// last target, so a quick toggle turns back without a jump.
class _MorphingStrokeIcon extends StatefulWidget {
  const _MorphingStrokeIcon({
    required this.painter,
    required this.duration,
    required this.curve,
    required this.size,
    required this.color,
    required this.semanticLabel,
    super.key,
  });

  final ChromeIconPainter$Stroke painter;
  final Duration duration;
  final Curve curve;
  final double size;
  final Color color;
  final String? semanticLabel;

  @override
  State<_MorphingStrokeIcon> createState() => _MorphingStrokeIconState();
}

class _MorphingStrokeIconState extends State<_MorphingStrokeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$morph = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  late _StrokeFrame _from = _StrokeFrame.of(widget.painter);
  late _StrokeFrame _to = _from;

  _StrokeFrame get _frame =>
      _StrokeFrame.lerp(_from, _to, widget.curve.transform(_$morph.value));

  @override
  void didUpdateWidget(_MorphingStrokeIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _$morph.duration = widget.duration;
    if (widget.painter == oldWidget.painter) return;
    _from = _frame;
    _to = _StrokeFrame.of(widget.painter);
    _$morph.forward(from: 0);
  }

  @override
  void dispose() {
    _$morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _$morph,
    builder: (context, _) => _PaintedIcon(
      paint: _frame.paint,
      size: widget.size,
      color: widget.color,
      semanticLabel: widget.semanticLabel,
    ),
  );
}
