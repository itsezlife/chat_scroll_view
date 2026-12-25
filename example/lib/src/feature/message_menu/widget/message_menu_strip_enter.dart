import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// How the Android message menu's reaction strip comes in, on its own while
/// the menu pops: over 250 ms on an overshoot (tension 0.5), it scales up
/// from nothing about a point an eighth of its width from its end, at mid
/// height, while its shape opens from its end: its start edge comes from
/// three quarters of the way across (a quarter of it shows from the first
/// frame).
class MessageMenuStripEnter extends StatefulWidget {
  /// Brings [child], the strip, in.
  const MessageMenuStripEnter({required this.child, super.key});

  /// How long the entry takes.
  static const Duration duration = Duration(milliseconds: 250);

  /// Its curve.
  static const Curve curve = OvershootCurve(0.5);

  /// The share of the strip that shows from the first frame.
  static const double startShown = 0.25;

  /// The strip.
  final Widget child;

  @override
  State<MessageMenuStripEnter> createState() => _MessageMenuStripEnterState();
}

class _MessageMenuStripEnterState extends State<MessageMenuStripEnter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this);
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final speed =
        (ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard).speed;
    _clock
      ..duration = speed.scale(MessageMenuStripEnter.duration)
      ..forward().ignore();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (context, child) {
      if (_clock.isCompleted) return child!;
      final p = MessageMenuStripEnter.curve.transform(_clock.value);
      final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
      return Transform.scale(
        scale: p,
        // An eighth of the width from the end, at mid height.
        alignment: Alignment(rtl ? -0.75 : 0.75, 0),
        child: ClipRect(
          clipper: _StripClip(
            shown: math.max(MessageMenuStripEnter.startShown, p),
            rtl: rtl,
          ),
          child: child,
        ),
      );
    },
    child: widget.child,
  );
}

class _StripClip extends CustomClipper<Rect> {
  const _StripClip({required this.shown, required this.rtl});

  final double shown;
  final bool rtl;

  @override
  Rect getClip(Size size) {
    final width = size.width * shown.clamp(0.0, 1.0);
    return rtl
        ? Rect.fromLTWH(0, 0, width, size.height)
        : Rect.fromLTWH(size.width - width, 0, width, size.height);
  }

  @override
  bool shouldReclip(_StripClip oldClipper) =>
      oldClipper.shown != shown || oldClipper.rtl != rtl;
}
