import 'dart:ui' as ui;

import 'package:chat_ui/src/view_once/skin/view_once_dust.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Plays a [ViewOnceDust] of a [picture] once. It takes no touch, and paints
/// past its box.
class ViewOnceDustView extends StatefulWidget {
  /// The [dust] of [picture], which the view disposes.
  const ViewOnceDustView({
    required this.dust,
    required this.picture,
    required this.onDone,
    super.key,
  });

  /// Where the squares are.
  final ViewOnceDust dust;

  /// The message as it was.
  final ui.Image picture;

  /// Called once nothing is left.
  final VoidCallback onDone;

  @override
  State<ViewOnceDustView> createState() => _ViewOnceDustViewState();
}

class _ViewOnceDustViewState extends State<ViewOnceDustView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<Duration> _time = ValueNotifier(Duration.zero);

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _tick(Duration time) {
    _time.value = time;
    if (time < widget.dust.lasts) return;
    _ticker.stop();
    widget.onDone();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    widget.picture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: widget.dust.size,
        painter: _DustPainter(widget.dust, widget.picture, _time),
      ),
    ),
  );
}

class _DustPainter extends CustomPainter {
  const _DustPainter(this.dust, this.picture, this.time) : super(repaint: time);

  final ViewOnceDust dust;
  final ui.Image picture;
  final ValueNotifier<Duration> time;

  @override
  void paint(Canvas canvas, Size size) =>
      dust.paint(canvas, picture, time.value);

  @override
  bool shouldRepaint(_DustPainter oldDelegate) => oldDelegate.dust != dust;
}

/// A box whose last painted frame can be taken as a picture at any moment
/// between two frames.
class ViewOncePictured extends SingleChildRenderObjectWidget {
  /// Pictures [child].
  const ViewOncePictured({required Widget super.child, super.key});

  /// What the box of [context] last painted, or null when it has not.
  static ui.Image? of(BuildContext? context, {required double pixelRatio}) =>
      switch (context?.findRenderObject()) {
        final _RenderPictured box => box.capture(pixelRatio),
        _ => null,
      };

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPictured();
}

final class _RenderPictured extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  ui.Image? capture(double pixelRatio) {
    if (layer case final OffsetLayer layer
        when layer.attached && hasSize && !size.isEmpty) {
      return layer.toImageSync(Offset.zero & size, pixelRatio: pixelRatio);
    }
    return null;
  }
}
