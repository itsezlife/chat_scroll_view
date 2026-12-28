import 'dart:typed_data';

import 'package:chrome_foundation/src/sheet/chrome_sheet_route.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_typography.dart';
import 'package:chrome_foundation/src/tokens/panel_tokens.dart';
import 'package:flutter/widgets.dart';

/// The measures of a [ChromeTooltip]'s box, per use: the pointer's tooltip
/// by the cursor ([pointer]) and the hint at a control a tap was refused on
/// ([hint]).
///
/// Colours are the theme's (`PanelTokens.tooltipFill`, `tooltipText`,
/// `tooltipBorder`); only shape and text measures differ by use.
@immutable
final class ChromeTooltipMetrics {
  /// Tooltip measures.
  const ChromeTooltipMetrics({
    required this.padding,
    required this.radius,
    required this.fontSize,
    required this.maxWidth,
    this.edge = 1,
    this.maxLines,
    this.textAlign = TextAlign.start,
  });

  /// A mouse resting on an item: a 1 px edge, 5 and 2 px of padding and
  /// 13 px text, rounded at 3, wide enough for a long name, up to 12 lines.
  static const pointer = ChromeTooltipMetrics(
    padding: EdgeInsets.fromLTRB(5, 2, 5, 2),
    radius: 3,
    fontSize: 13,
    maxWidth: 800,
    maxLines: 12,
  );

  /// The hint at a control the user tried and may not use: 14 px text,
  /// centred, 10 and 6 px of padding, rounded at 8, at most 260 px wide.
  static const hint = ChromeTooltipMetrics(
    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    radius: 8,
    fontSize: 14,
    maxWidth: 260,
    textAlign: TextAlign.center,
  );

  /// Space between the edge and the text.
  final EdgeInsets padding;

  /// Corner radius of the box.
  final double radius;

  /// Size of the text.
  final double fontSize;

  /// The widest the box is laid out.
  final double maxWidth;

  /// Width of the box's edge.
  final double edge;

  /// Most lines the text takes before an ellipsis; null lets it wrap.
  final int? maxLines;

  /// How the text lines up in the box.
  final TextAlign textAlign;
}

/// The arrow of a [ChromeTooltip] at a control under it: a small beak that
/// grows out of the box's lower edge and points down, or up from its upper
/// edge at a control over it.
@immutable
final class ChromeTooltipArrow {
  /// An arrow whose tip is [fromEnd] from the box's end edge.
  const ChromeTooltipArrow({
    required this.fromEnd,
    this.width = 14,
    this.height = 6,
    this.tip = 2,
    this.pointsUp = false,
  });

  /// How far the tip is from the end edge of the box. It stays clear of the
  /// rounded corners.
  final double fromEnd;

  /// How wide the arrow is where it leaves the box.
  final double width;

  /// How far it reaches out of the box.
  final double height;

  /// How round the tip is.
  final double tip;

  /// Whether it grows out of the box's upper edge, at a control over it.
  final bool pointsUp;

  /// The box with its arrow as one line in [rect], the arrow's height
  /// included, its corners rounded by [radius].
  Path outline(
    Rect rect, {
    required double radius,
    required TextDirection direction,
  }) {
    final down = _downward(rect, radius: radius, direction: direction);
    if (!pointsUp) return down;
    return down.transform(
      Float64List.fromList([
        1, 0, 0, 0, //
        0, -1, 0, 0, //
        0, 0, 1, 0, //
        0, rect.top + rect.bottom, 0, 1, //
      ]),
    );
  }

  Path _downward(
    Rect rect, {
    required double radius,
    required TextDirection direction,
  }) {
    final bottom = rect.bottom - height;
    final half = width / 2;
    final clear = radius + half;
    final wanted = switch (direction) {
      TextDirection.ltr => rect.right - fromEnd,
      TextDirection.rtl => rect.left + fromEnd,
    };
    final x = rect.width <= clear * 2
        ? rect.center.dx
        : wanted.clamp(rect.left + clear, rect.right - clear);
    final corner = Radius.circular(radius);
    // The point the flanks aim at: the rounding takes half of its way back.
    final aim = rect.bottom + tip / 2;
    final back = tip / (height + tip / 2);
    return Path()
      ..moveTo(rect.left + radius, rect.top)
      ..lineTo(rect.right - radius, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + radius), radius: corner)
      ..lineTo(rect.right, bottom - radius)
      ..arcToPoint(Offset(rect.right - radius, bottom), radius: corner)
      ..lineTo(x + half, bottom)
      ..lineTo(x + half * back, aim - tip)
      ..quadraticBezierTo(x, aim, x - half * back, aim - tip)
      ..lineTo(x - half, bottom)
      ..lineTo(rect.left + radius, bottom)
      ..arcToPoint(Offset(rect.left, bottom - radius), radius: corner)
      ..lineTo(rect.left, rect.top + radius)
      ..arcToPoint(Offset(rect.left + radius, rect.top), radius: corner)
      ..close();
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeTooltipArrow &&
      other.fromEnd == fromEnd &&
      other.width == width &&
      other.height == height &&
      other.tip == tip &&
      other.pointsUp == pointsUp;

  @override
  int get hashCode => Object.hash(fromEnd, width, height, tip, pointsUp);
}

final class _ArrowBoxPainter extends CustomPainter {
  const _ArrowBoxPainter({
    required this.arrow,
    required this.metrics,
    required this.direction,
    required this.fill,
    required this.border,
  });

  final ChromeTooltipArrow arrow;
  final ChromeTooltipMetrics metrics;
  final TextDirection direction;
  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final line = arrow.outline(
      (Offset.zero & size).deflate(metrics.edge / 2),
      radius: metrics.radius,
      direction: direction,
    );
    canvas
      ..drawPath(line, Paint()..color = fill)
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = metrics.edge
          ..color = border,
      );
  }

  @override
  bool shouldRepaint(_ArrowBoxPainter oldDelegate) =>
      oldDelegate.arrow != arrow ||
      oldDelegate.metrics != metrics ||
      oldDelegate.direction != direction ||
      oldDelegate.fill != fill ||
      oldDelegate.border != border;
}

/// The chrome's one tooltip box: [text] in the theme's tooltip colours,
/// shaped by [metrics].
///
/// The box only: where it goes (by the cursor, at a tab) and when it shows
/// are its owner's. It takes no pointer, carries its own text root, so it
/// draws the chrome's text in an overlay entry too, and, as a [liveRegion],
/// is announced when it appears.
class ChromeTooltip extends StatelessWidget {
  /// A tooltip box showing [text].
  const ChromeTooltip({
    required this.text,
    this.metrics = ChromeTooltipMetrics.pointer,
    this.liveRegion = false,
    this.arrow,
    super.key,
  });

  /// What the tooltip says.
  final String text;

  /// Shape and text measures.
  final ChromeTooltipMetrics metrics;

  /// Whether assistive technology announces the text when it appears: a
  /// hint shown in answer to a tap is, a pointer's tooltip is not.
  final bool liveRegion;

  /// The arrow that points at a control under or over the box; null for none.
  final ChromeTooltipArrow? arrow;

  @override
  Widget build(BuildContext context) {
    final panel = ChromeThemeScope.panelOf(context);
    final m = metrics;
    return IgnorePointer(
      child: ChromeTextRoot(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: m.maxWidth),
          child: _boxed(
            context,
            panel,
            Padding(
              padding: m.padding + EdgeInsets.all(m.edge),
              child: Semantics(
                liveRegion: liveRegion,
                child: Text(
                  text,
                  maxLines: m.maxLines,
                  overflow: switch (m.maxLines) {
                    null => null,
                    _ => TextOverflow.ellipsis,
                  },
                  textAlign: m.textAlign,
                  style: ChromeTypography.of(
                    context,
                  ).copyWith(color: panel.tooltipText, fontSize: m.fontSize),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _boxed(BuildContext context, PanelTokens panel, Widget child) =>
      switch (arrow) {
        null => DecoratedBox(
          decoration: BoxDecoration(
            color: panel.tooltipFill,
            border: Border.all(color: panel.tooltipBorder, width: metrics.edge),
            borderRadius: BorderRadius.circular(metrics.radius),
          ),
          child: child,
        ),
        final arrow => CustomPaint(
          painter: _ArrowBoxPainter(
            arrow: arrow,
            metrics: metrics,
            direction: Directionality.of(context),
            fill: panel.tooltipFill,
            border: panel.tooltipBorder,
          ),
          child: Padding(
            padding: arrow.pointsUp
                ? EdgeInsets.only(top: arrow.height)
                : EdgeInsets.only(bottom: arrow.height),
            child: child,
          ),
        ),
      };
}
