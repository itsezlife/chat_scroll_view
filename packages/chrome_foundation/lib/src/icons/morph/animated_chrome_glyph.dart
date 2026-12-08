import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph_controller.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Draws a morph [glyph] in [state] and morphs when [state] changes.
///
/// A `ChromeMorphGlyphController` runs the states; this widget is its skin:
/// it ticks the controller from a ticker that runs only while something
/// moves (a morph, a waiting request, a spinner) and the glyph is visible
/// (a ticker under a disabled `TickerMode`, as offstage, is muted), and it
/// repaints without rebuilding. Durations follow the `ChromeMotionScope`'s
/// speed; under instant speed a state change lands at once and a spinner
/// stands still. A glyph that points to the start edge mirrors under a
/// right-to-left direction.
///
/// The glyph paints, nothing more: it takes no input.
class AnimatedChromeGlyph<S extends Enum> extends StatefulWidget {
  /// [glyph] in [state].
  const AnimatedChromeGlyph({
    required this.glyph,
    required this.state,
    this.size,
    this.color,
    this.semanticLabel,
    super.key,
  });

  /// The family and its look.
  final ChromeMorphGlyph<S> glyph;

  /// The state to show; a change morphs to it.
  final S state;

  /// Logical size; defaults to the icon theme size, then 24.
  final double? size;

  /// Stroke colour; defaults to the icon theme colour, then black.
  final Color? color;

  /// Label announced for the glyph, or null to exclude it from semantics.
  final String? semanticLabel;

  @override
  State<AnimatedChromeGlyph<S>> createState() => _AnimatedChromeGlyphState<S>();
}

class _AnimatedChromeGlyphState<S extends Enum>
    extends State<AnimatedChromeGlyph<S>>
    with SingleTickerProviderStateMixin {
  late final ChromeMorphGlyphController<S> _$controller =
      ChromeMorphGlyphController<S>(glyph: widget.glyph, state: widget.state);
  late final Ticker _$ticker = createTicker(_onTick);
  Duration _$last = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _$controller.speed = ChromeMotionScope.of(context).speed;
    _syncTicker();
  }

  @override
  void didUpdateWidget(AnimatedChromeGlyph<S> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _$controller
      ..glyph = widget.glyph
      ..go(widget.state);
    _syncTicker();
  }

  @override
  void dispose() {
    _$ticker.dispose();
    _$controller.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _$last;
    _$last = elapsed;
    _$controller.advance(delta);
    _syncTicker();
  }

  void _syncTicker() {
    if (_$controller.isActive) {
      if (!_$ticker.isActive) {
        _$last = Duration.zero;
        _$ticker.start();
      }
    } else if (_$ticker.isActive) {
      _$ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size ?? IconTheme.of(context).size ?? 24;
    final icon = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ControllerPainter<S>(
          _$controller,
          widget.color ??
              IconTheme.of(context).color ??
              const Color(0xFF000000),
          mirrored:
              widget.glyph.followsDirection &&
              Directionality.maybeOf(context) == TextDirection.rtl,
        ),
      ),
    );
    final label = widget.semanticLabel;
    if (label == null) return ExcludeSemantics(child: icon);
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(child: icon),
    );
  }
}

// Reads the pose at paint time, so a frame of the morph repaints without a
// rebuild.
class _ControllerPainter<S extends Enum> extends CustomPainter {
  _ControllerPainter(this.controller, this.color, {required this.mirrored})
    : super(repaint: controller);

  final ChromeMorphGlyphController<S> controller;
  final Color color;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) => controller.glyph.paint(
    canvas,
    size,
    color,
    controller.value,
    mirrored: mirrored,
  );

  @override
  bool shouldRepaint(_ControllerPainter<S> oldDelegate) =>
      !identical(oldDelegate.controller, controller) ||
      oldDelegate.color != color ||
      oldDelegate.mirrored != mirrored;
}
