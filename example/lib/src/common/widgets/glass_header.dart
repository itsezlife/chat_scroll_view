import 'dart:async';
import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The geometry of the app's page header ([GlassHeaderBar]): a bar of
/// [barHeight] below the safe area holding floating glass pills, not a
/// solid strip, so the page scrolls on behind them.
abstract final class GlassHeaderMetrics {
  /// The bar's height below the top safe area.
  static const double barHeight = 56;

  /// The painted height of every pill, centred in the bar.
  static const double pillHeight = 46;

  /// From the screen's side edge to the first or last pill.
  static const double edgeInset = 6;

  /// Between two neighbouring pills.
  static const double pillGap = 6;

  /// The width of one action inside a pill of several; a pill of one action
  /// is round, [pillHeight] wide.
  static const double actionExtent = 38;

  /// The size of an action's icon.
  static const double iconSize = 24;

  /// The largest text scale the header's words take: a title and a
  /// subtitle fit the pill's height up to it, and the header stays a bar,
  /// not a page of its own, at the largest accessibility sizes.
  static const double maxTextScale = 1.2;
}

/// One pill of the header: [child] on the floating button glass, a stadium
/// [GlassHeaderMetrics.pillHeight] tall, as wide as [child] and at least
/// round.
class GlassHeaderPill extends StatelessWidget {
  /// A pill around [child].
  const GlassHeaderPill({required this.child, super.key});

  /// The pill's content.
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassSurface(
    material: GlassMaterial.button,
    cornerRadius: GlassHeaderMetrics.pillHeight / 2,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: GlassHeaderMetrics.pillHeight,
        minHeight: GlassHeaderMetrics.pillHeight,
        maxHeight: GlassHeaderMetrics.pillHeight,
      ),
      // Centred down the pill, as wide as the content.
      child: Center(widthFactor: 1, child: child),
    ),
  );
}

/// The page header: an optional [leading] pill (the back button), the
/// [title] pill wrapped to its content and starting after it, and the
/// [actions] in one pill at the end, laid over the page below the top safe
/// area.
///
/// The bar paints nothing between the pills: the page shows through.
class GlassHeaderBar extends StatelessWidget {
  /// A header of [title] with an optional [leading] button and [actions].
  const GlassHeaderBar({
    required this.title,
    this.leading,
    this.actions = const [],
    super.key,
  });

  /// The button before the title (typically [GlassHeaderButton.back]),
  /// alone in a round pill.
  final Widget? leading;

  /// What the middle pill holds.
  final Widget title;

  /// The buttons in the end pill, [GlassHeaderMetrics.actionExtent] apart;
  /// none leaves the pill out.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: GlassHeaderMetrics.maxTextScale,
      child: SizedBox(
        height: GlassHeaderMetrics.barHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GlassHeaderMetrics.edgeInset,
          ),
          child: Row(
            children: [
              if (leading case final leading?) ...[
                GlassHeaderPill(child: leading),
                const SizedBox(width: GlassHeaderMetrics.pillGap),
              ],
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GlassHeaderPill(child: title),
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: GlassHeaderMetrics.pillGap),
                GlassHeaderPill(
                  child: Padding(
                    // One action is centred in a round pill; several sit
                    // [GlassHeaderMetrics.actionExtent] apart, inset by what
                    // makes the end ones as round as the lone one.
                    padding: EdgeInsets.symmetric(
                      horizontal: actions.length == 1
                          ? 0
                          : (GlassHeaderMetrics.pillHeight -
                                    GlassHeaderMetrics.actionExtent) /
                                2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: actions,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// One header action: [icon] in a [GlassHeaderMetrics.actionExtent] (or,
/// as a [lone] button, [GlassHeaderMetrics.pillHeight]) wide cell with the
/// chrome's press ink, named [label] to assistive technology.
class GlassHeaderButton extends StatelessWidget {
  /// A button that calls [onPressed].
  const GlassHeaderButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.lone = false,
    super.key,
  });

  /// The back button: a lone button with the back arrow.
  const GlassHeaderButton.back({
    required this.onPressed,
    this.label = 'Back',
    super.key,
  }) : icon = const _BackArrow(),
       lone = true;

  /// What the button is called to assistive technology.
  final String label;

  /// The glyph, [GlassHeaderMetrics.iconSize] square.
  final Widget icon;

  /// Called on a tap.
  final VoidCallback? onPressed;

  /// Whether the button is alone in its pill (round, the pill's size).
  final bool lone;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final extent = lone
        ? GlassHeaderMetrics.pillHeight
        : GlassHeaderMetrics.actionExtent;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: ChromeInk(
        color: ChromeButtonInks.pressOf(palette),
        hoverColor: ChromeButtonInks.hoverOf(palette),
        circleRadius: GlassHeaderMetrics.pillHeight / 2,
        onTap: onPressed,
        child: SizedBox(
          width: extent,
          height: GlassHeaderMetrics.pillHeight,
          child: Center(
            child: IconTheme.merge(
              data: IconThemeData(
                color: palette.onSurface,
                size: GlassHeaderMetrics.iconSize,
              ),
              child: SizedBox.square(
                dimension: GlassHeaderMetrics.iconSize,
                child: icon,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The more-options glyph of a header's menu button.
class GlassHeaderDots extends StatelessWidget {
  /// Three dots in the icon colour.
  const GlassHeaderDots({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: ChromeDotsPainter(
      IconTheme.of(context).color ??
          ChromeThemeScope.paletteOf(context).onSurface,
    ),
  );
}

class _BackArrow extends StatelessWidget {
  const _BackArrow();

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BackArrowPainter(
      IconTheme.of(context).color ??
          ChromeThemeScope.paletteOf(context).onSurface,
      mirrored: Directionality.of(context) == TextDirection.rtl,
    ),
  );
}

/// A back arrow on a 24 square: a shaft and two wings, stroke 2 with round
/// caps and join, pointing to the start edge.
class _BackArrowPainter extends CustomPainter {
  const _BackArrowPainter(this.color, {required this.mirrored});

  final Color color;
  final bool mirrored;

  // The wings are one stroke through the tip, so the tip is a round join.
  static const ChromeStrokeGlyph _glyph = ChromeStrokeGlyph.polylines([
    [Offset(11.5, 5.5), Offset(5, 12), Offset(11.5, 18.5)],
    [Offset(19, 12), Offset(5.5, 12)],
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    _glyph.paint(canvas, size, color);
  }

  @override
  bool shouldRepaint(_BackArrowPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.mirrored != mirrored;
}

/// The back arrow that turns into a close X, [progress] 0 the arrow and 1
/// the X: its shaft and wings turn by 135 degrees as the wings fold into a
/// line across the shaft. Turning back ([returning]) it goes on round, by
/// 225 degrees, rather than unwinding.
class GlassHeaderBackMorph extends StatelessWidget {
  /// The glyph at [progress].
  const GlassHeaderBackMorph({
    required this.progress,
    this.returning = false,
    super.key,
  });

  /// From the arrow (0) to the X (1).
  final double progress;

  /// Whether the X is turning back into the arrow.
  final bool returning;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BackMorphPainter(
      IconTheme.of(context).color ??
          ChromeThemeScope.paletteOf(context).onSurface,
      progress: progress,
      returning: returning,
      mirrored: Directionality.of(context) == TextDirection.rtl,
    ),
  );
}

/// The morph on a 24 square, stroke 2 with round caps and joins.
///
/// The arrow and the X are polylines about the turn's pivot, and the glyph
/// between them is their point-by-point mix, turned. The wings are one
/// stroke through the tip: drawn as two segments with round caps, their
/// ends (a quarter unit off the axis, which a whole-pixel renderer rounds
/// away) leave a bump at the tip.
class _BackMorphPainter extends CustomPainter {
  const _BackMorphPainter(
    this.color, {
    required this.progress,
    required this.returning,
    required this.mirrored,
  });

  final Color color;
  final double progress;
  final bool returning;
  final bool mirrored;

  // The arrow: the wings 6.5 out from a tip 7.25 behind the pivot, the
  // shaft from just inside the tip to 7 ahead (its end held a half stroke
  // short of 8, the wings a quarter stroke short of 7).
  static const ChromeStrokeGlyph _arrow = ChromeStrokeGlyph.polylines([
    [Offset(0, -6.5), Offset(-7.25, 0), Offset(0, 6.5)],
    [Offset(-6.75, 0), Offset(7, 0)],
  ]);

  // The X before its turn: the wings folded into one line across the
  // shaft, both 16 long.
  static const ChromeStrokeGlyph _cross = ChromeStrokeGlyph.polylines([
    [Offset(0, -8), Offset.zero, Offset(0, 8)],
    [Offset(-8, 0), Offset(8, 0)],
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    final r = progress.clamp(0.0, 1.0);
    canvas.save();
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas
      ..scale(size.width / 24)
      ..translate(12 - 0.66, 12)
      ..rotate(r * (returning ? -225 : 135) * math.pi / 180)
      ..drawPath(
        ChromeStrokeGlyph.lerp(_arrow, _cross, r).path,
        ChromeStrokeGlyph.strokePaint(color),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BackMorphPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.progress != progress ||
      oldDelegate.returning != returning ||
      oldDelegate.mirrored != mirrored;
}

/// The header's guard against a burst of taps: one action at a time.
///
/// An action that opens something (a menu, a page, a sheet) runs until
/// what it opened has gone; a tap on any of the header's buttons meanwhile
/// does nothing, so a double tap opens one menu, not two stacked. A back
/// that left the page keeps the guard shut: the page is on its way out,
/// and a second back would leave the page under it too.
final class HeaderTapGuard {
  bool _busy = false;
  bool _closed = false;

  /// Whether a tap would be dropped now.
  bool get isBusy => _busy || _closed;

  /// Runs [action] unless one is running; a [leaves] action whose future
  /// completes with true shuts the guard for good.
  void run<T>(Future<T> Function() action, {bool leaves = false}) {
    if (isBusy) return;
    _busy = true;
    unawaited(
      action()
          .then((result) {
            if (leaves && result == true) _closed = true;
          })
          .whenComplete(() => _busy = false),
    );
  }
}
