import 'package:attach_sheet/src/drop/drop_zone.dart';
import 'package:attach_sheet/src/policy/drop_zone_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The stock **drop card**: a filled card with a shadow and two lines, whose
/// colour moves to the accent while it is the target. It fills the place it
/// is given.
class DropZoneCard extends StatelessWidget {
  /// The card of [zone] in [style].
  const DropZoneCard({
    required this.zone,
    required this.isTarget,
    required this.style,
    required this.textScale,
    super.key,
  });

  /// What the card says.
  final DropZone zone;

  /// Whether the pointer is over it.
  final bool isTarget;

  /// How it looks.
  final DropZoneStyle style;

  /// How much the words shrink, the same for all cards shown together; see
  /// `DropZoneLayout.textScale`.
  final double textScale;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.attachOf(context);
    final motion = style.target.withSpeed(ChromeMotionScope.of(context).speed);
    final base = ChromeTypography.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.dropCard,
        borderRadius: BorderRadius.circular(style.radius),
        boxShadow: [
          BoxShadow(
            color: tokens.dropShadow,
            blurRadius: style.shadowBlur,
            offset: style.shadowOffset,
          ),
        ],
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: isTarget ? 1 : 0),
        duration: motion.duration,
        curve: motion.curve,
        builder: (context, lit, _) {
          final color = Color.lerp(
            tokens.dropText,
            tokens.dropTextTarget,
            lit,
          )!;
          final inked = base.copyWith(color: color);
          return CustomPaint(
            painter: switch (style.outline) {
              final outline? => _OutlinePainter(outline, color),
              null => null,
            },
            // Laid out whole and then scaled, past the card if need be.
            child: Padding(
              padding: style.textPadding,
              child: OverflowBox(
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: Transform.scale(
                  scale: textScale,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: style.textHeight),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(zone.title, style: inked.merge(style.title)),
                        if (zone.subtitle case final subtitle?)
                          Text(subtitle, style: inked.merge(style.subtitle)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  _OutlinePainter(this.outline, this.color);

  final DropZoneOutline outline;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = (Offset.zero & size).deflate(outline.inset);
    if (line.isEmpty) return;
    final edge = Path()
      ..addRRect(
        RRect.fromRectAndRadius(line, Radius.circular(outline.radius)),
      );
    final dashes = Path();
    for (final metric in edge.computeMetrics()) {
      // A whole number of steps, so that the last dash meets the first.
      final steps = (metric.length / (outline.dash + outline.gap)).round();
      if (steps == 0) return;
      final step = metric.length / steps;
      for (var i = 0; i < steps; i++) {
        final from = step * i;
        dashes.addPath(
          metric.extractPath(from, from + outline.dash),
          Offset.zero,
        );
      }
    }
    canvas.drawPath(
      dashes,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outline.width
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) =>
      old.outline != outline || old.color != color;
}
