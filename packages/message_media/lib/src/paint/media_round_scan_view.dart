import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_round_scan_session.dart';
import 'package:message_media/src/policy/row/media_round_row_look.dart';

/// Gives the cells below it the hold on a side of a round of their message,
/// so a slot or a cell of a host's shows it as the stock one does.
class MediaRoundScanScope extends InheritedWidget {
  /// Provides [scan] to [child] and below.
  const MediaRoundScanScope({
    required this.scan,
    required super.child,
    super.key,
  });

  /// What is held now; null for nothing.
  final ValueListenable<MediaRoundScanState?> scan;

  /// The hold there is in the nearest scope, or null without one.
  static ValueListenable<MediaRoundScanState?>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MediaRoundScanScope>()?.scan;

  @override
  bool updateShouldNotify(MediaRoundScanScope oldWidget) =>
      !identical(scan, oldWidget.scan);
}

/// What a round video shows while a side of it is held: a lens over the
/// side, three marks that run over it, and how far the item was run.
class MediaRoundScanView extends StatefulWidget {
  /// The marks over [itemId], drawn as [look].
  const MediaRoundScanView({
    required this.itemId,
    required this.look,
    super.key,
  });

  /// The item.
  final MediaItemId itemId;

  /// Its look.
  final MediaRoundScanLook look;

  @override
  State<MediaRoundScanView> createState() => _MediaRoundScanViewState();
}

class _MediaRoundScanViewState extends State<MediaRoundScanView>
    with TickerProviderStateMixin {
  late final AnimationController _shown;
  late final AnimationController _runs;
  ValueListenable<MediaRoundScanState?>? _scan;

  // The hold drawn, which stays as it was on its way out.
  MediaRoundScanState? _drawn;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(vsync: this, duration: widget.look.fade)
      ..addStatusListener(_onShown);
    _runs = AnimationController(vsync: this, duration: widget.look.run);
  }

  @override
  void didUpdateWidget(MediaRoundScanView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _shown.duration = widget.look.fade;
    _runs.duration = widget.look.run;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scan = MediaRoundScanScope.maybeOf(context);
    if (identical(scan, _scan)) return;
    _scan?.removeListener(_onScan);
    _scan = scan?..addListener(_onScan);
  }

  @override
  void dispose() {
    _scan?.removeListener(_onScan);
    _shown.dispose();
    _runs.dispose();
    super.dispose();
  }

  void _onScan() {
    final now = _scan?.value;
    if (now != null && now.itemId == widget.itemId) {
      final starts = !_shown.isForwardOrCompleted || _drawn == null;
      setState(() => _drawn = now);
      if (starts) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _shown.value = 1;
        } else {
          _shown.forward();
          _runs.repeat();
        }
      }
    } else if (_drawn != null) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _shown.value = 0;
      } else {
        _shown.reverse();
      }
    }
  }

  void _onShown(AnimationStatus status) {
    if (!status.isDismissed) return;
    _runs.stop();
    setState(() => _drawn = null);
  }

  @override
  Widget build(BuildContext context) {
    final drawn = _drawn;
    if (drawn == null) return const SizedBox.shrink();
    final seconds = drawn.moved.inSeconds;
    final text = seconds < 1
        ? null
        : ChromeStringsScope.mediaOf(context).scanSeconds?.call(seconds);
    return ClipOval(
      child: FadeTransition(
        opacity: _shown,
        child: RepaintBoundary(
          child: CustomPaint(
            key: const ValueKey('round-scan'),
            painter: _ScanPainter(
              runs: _runs,
              look: widget.look,
              forward: drawn.forward,
              text: text,
              style: ChromeTypography.of(context).copyWith(
                fontSize: widget.look.textSize,
                color: widget.look.color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanPainter extends CustomPainter {
  _ScanPainter({
    required this.runs,
    required this.look,
    required this.forward,
    required this.text,
    required this.style,
  }) : super(repaint: runs);

  final AnimationController runs;
  final MediaRoundScanLook look;
  final bool forward;
  final String? text;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(forward ? size.width : 0, size.height / 2),
      size.longestSide / 2,
      Paint()..color = look.lens,
    );
    final opacities = look.markOpacities(look.run * runs.value);
    final side = forward ? 1 : -1;
    for (final (index, at) in look.marksAt(size, forward: forward).indexed) {
      if (opacities[index] == 0) continue;
      final top = at.dy + (look.box - look.mark.height) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, top)
          ..lineTo(at.dx + look.mark.width * side, top + look.mark.height / 2)
          ..lineTo(at.dx, top + look.mark.height)
          ..close(),
        Paint()
          ..color = look.color.withValues(
            alpha: look.color.a * opacities[index],
          ),
      );
    }
    if (text case final text?) {
      final line = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final at = look.textAt(size, forward: forward);
      line
        ..paint(
          canvas,
          Offset(
            at.dx - line.width / 2,
            at.dy -
                line.computeDistanceToActualBaseline(TextBaseline.alphabetic),
          ),
        )
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_ScanPainter oldDelegate) =>
      oldDelegate.look != look ||
      oldDelegate.forward != forward ||
      oldDelegate.text != text ||
      oldDelegate.style != style;
}
