import 'package:chat_ui/src/speech_settings/skin/speech_privacy_frame.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The picture over the privacy text: [SpeechPrivacyFrame] in a loop.
///
/// It asks for no frame while it is not seen: scrolled out of its list, on a
/// page under another one, or in an app that is away. Under an instant motion
/// speed it stands at the text.
class SpeechPrivacyPicture extends StatefulWidget {
  /// A picture in [style].
  const SpeechPrivacyPicture({
    this.style = const SpeechSettingsStyle(),
    super.key,
  });

  /// Its colours, its height and how long a loop is.
  final SpeechSettingsStyle style;

  @override
  State<SpeechPrivacyPicture> createState() => _SpeechPrivacyPictureState();
}

class _SpeechPrivacyPictureState extends State<SpeechPrivacyPicture>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this);
  ScrollPosition? _scroll;
  bool _isSeen = true;
  bool _isLooking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (!identical(scroll, _scroll)) {
      _scroll?.removeListener(_look);
      _scroll = scroll?..addListener(_look);
    }
    _sync();
  }

  @override
  void didUpdateWidget(SpeechPrivacyPicture old) {
    super.didUpdateWidget(old);
    if (old.style.privacy.loop != widget.style.privacy.loop) {
      _loop.stop();
      _sync();
    }
  }

  @override
  void dispose() {
    _scroll?.removeListener(_look);
    _loop.dispose();
    super.dispose();
  }

  // The list tells of a scroll before it lays itself out for it, so the look
  // waits for the frame.
  void _look() {
    if (_isLooking) return;
    _isLooking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isLooking = false;
      if (mounted) _lookNow();
    });
  }

  // Whether any of it is in the list's window.
  void _lookNow() {
    final box = context.findRenderObject();
    final window = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || window is! RenderBox) return;
    if (!box.hasSize || !window.hasSize) return;
    final placed = MatrixUtils.transformRect(
      box.getTransformTo(window),
      Offset.zero & box.size,
    );
    final isSeen = placed.overlaps(Offset.zero & window.size);
    if (isSeen == _isSeen) return;
    _isSeen = isSeen;
    _sync();
  }

  void _sync() {
    if (ChromeMotionScope.of(context).speed.isInstant) {
      _loop
        ..stop()
        ..value = SpeechPrivacyFrame.still;
    } else if (!_isSeen) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat(period: widget.style.privacy.loop);
    }
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        height: widget.style.privacy.pictureHeight,
        width: double.infinity,
        child: CustomPaint(
          painter: _PicturePainter(
            _loop,
            widget.style.colors(ChromeThemeScope.paletteOf(context)),
          ),
        ),
      ),
    ),
  );
}

final class _PicturePainter extends CustomPainter {
  _PicturePainter(this.time, this.colors) : super(repaint: time);

  final Animation<double> time;
  final SpeechSettingsColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = SpeechPrivacyFrame.at(time.value, size);
    canvas.drawRRect(
      frame.device,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = colors.idle.withValues(alpha: 0.5),
    );
    final pen = Paint();
    for (final (:shape, :tint, :opacity) in frame.marks) {
      final color = Color.lerp(colors.accent, colors.second, tint)!;
      canvas.drawRRect(
        shape,
        pen..color = color.withValues(alpha: color.a * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.time != time || old.colors != colors;
}
