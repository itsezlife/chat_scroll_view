import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A row of a sound picker that was not there before, fading in once.
class SoundPickerAppear extends StatefulWidget {
  /// [child] fading in over [duration].
  const SoundPickerAppear({
    required this.duration,
    required this.onEnd,
    required this.child,
    super.key,
  });

  /// How long it takes.
  final Duration duration;

  /// Called once it is whole.
  final VoidCallback onEnd;

  /// The row.
  final Widget child;

  @override
  State<SoundPickerAppear> createState() => _SoundPickerAppearState();
}

class _SoundPickerAppearState extends State<SoundPickerAppear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown.isAnimating || _shown.isCompleted) return;
    _shown.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(widget.duration);
    _shown.forward().whenComplete(widget.onEnd).ignore();
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _shown, child: widget.child);
}
