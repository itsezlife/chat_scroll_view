import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/motion/media_play_morph.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaStatus, MediaStatusControl, MediaStatusIcon;

/// A status control whose play and pause are one glyph turning into the
/// other by [morph]; every other status is the stock control's, and the two
/// change places by a fade.
@internal
class MediaPlayMorphView extends StatefulWidget {
  /// The control at [status], [diameter] wide.
  const MediaPlayMorphView({
    required this.status,
    required this.morph,
    required this.diameter,
    required this.color,
    super.key,
  });

  /// What the control shows.
  final MediaStatus status;

  /// The glyph and its motion.
  final MediaPlayMorph morph;

  /// The control's side.
  final double diameter;

  /// The glyph's colour.
  final Color color;

  @override
  State<MediaPlayMorphView> createState() => _MediaPlayMorphViewState();
}

class _MediaPlayMorphViewState extends State<MediaPlayMorphView>
    with SingleTickerProviderStateMixin {
  late bool _pause = widget.status.icon == MediaStatusIcon.pause;
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: widget.morph.duration,
    value: 1,
  );

  // A play or a pause with nothing around it; one in an arc is the stock
  // control's.
  static bool _isGlyph(MediaStatus status) =>
      status == const MediaStatus.icon(MediaStatusIcon.play) ||
      status == const MediaStatus.icon(MediaStatusIcon.pause);

  @override
  void didUpdateWidget(MediaPlayMorphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _turn.duration = widget.morph.duration;
    if (!_isGlyph(widget.status)) return;
    final pause = widget.status.icon == MediaStatusIcon.pause;
    if (pause == _pause) return;
    _pause = pause;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still || !_isGlyph(oldWidget.status)) {
      _turn.value = 1;
    } else {
      _turn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glyph = _isGlyph(widget.status);
    final swap = MediaQuery.maybeDisableAnimationsOf(context) ?? false
        ? Duration.zero
        : widget.morph.swap;
    return SizedBox.square(
      dimension: widget.diameter,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaStatusControl(
            status: glyph ? MediaStatus.none : widget.status,
            diameter: widget.diameter,
          ),
          AnimatedOpacity(
            opacity: glyph ? 1 : 0,
            duration: swap,
            child: AnimatedScale(
              scale: glyph ? 1 : 0,
              duration: swap,
              child: CustomPaint(
                key: const ValueKey('voice-morph'),
                painter: _MorphPainter(
                  widget.morph,
                  _turn,
                  pause: _pause,
                  color: widget.color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MorphPainter extends CustomPainter {
  _MorphPainter(
    this.morph,
    this.turn, {
    required this.pause,
    required this.color,
  }) : super(repaint: turn);

  final MediaPlayMorph morph;
  final Animation<double> turn;
  final bool pause;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    morph.glyphOf(morph.at(turn.value, toPause: pause), size),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_MorphPainter oldDelegate) =>
      oldDelegate.morph != morph ||
      oldDelegate.pause != pause ||
      oldDelegate.color != color;
}
