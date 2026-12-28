import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A part of a sound picker that folds away to nothing and back.
class SoundPickerFold extends StatefulWidget {
  /// [child], whole while [isOpen].
  const SoundPickerFold({
    required this.isOpen,
    required this.duration,
    required this.child,
    super.key,
  });

  /// Whether it is there.
  final bool isOpen;

  /// How long it takes to go and to come.
  final Duration duration;

  /// The part.
  final Widget child;

  @override
  State<SoundPickerFold> createState() => _SoundPickerFoldState();
}

class _SoundPickerFoldState extends State<SoundPickerFold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: widget.isOpen ? 1 : 0,
  );

  @override
  void didUpdateWidget(SoundPickerFold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOpen == widget.isOpen) return;
    _shown
      ..duration = ChromeMotionScope.of(context).speed.scale(widget.duration)
      ..animateTo(widget.isOpen ? 1 : 0).ignore();
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: !widget.isOpen,
    child: IgnorePointer(
      ignoring: !widget.isOpen,
      child: SizeTransition(sizeFactor: _shown, child: widget.child),
    ),
  );
}
