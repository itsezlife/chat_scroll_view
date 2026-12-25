import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// The app's button in words, on a sheet or a page of the Material theme's
/// look: a pill that presses as the chrome does ([ChromePillButton]).
///
/// It keeps the room the theme gives a button: 40 tall in a 48 target on a
/// touch platform, less where the theme is denser, its sides narrower as the
/// words grow.
class AppTextButton extends StatelessWidget {
  /// A button that says [label], in [color] (the scheme's primary without
  /// one).
  const AppTextButton({
    required this.label,
    required this.onPressed,
    this.color,
    this.density,
    super.key,
  }) : icon = null,
       _filled = false;

  /// The page's one main button, filled with the scheme's primary, [icon]
  /// before its [label].
  const AppTextButton.filled({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  }) : color = null,
       density = null,
       _filled = true;

  /// The words.
  final String label;

  /// Called on a tap.
  final VoidCallback onPressed;

  /// The colour of the words.
  final Color? color;

  /// How tight it is laid out; the theme's without one.
  final VisualDensity? density;

  /// What shows before the words.
  final IconData? icon;

  final bool _filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tighter = (density ?? theme.visualDensity).baseSizeAdjustment;
    final ink = _filled ? scheme.onPrimary : color ?? scheme.primary;
    final words = Text(
      label,
      style: ChromeTypography.of(context).copyWith(
        color: ink,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        height: 1.43,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    );
    // How much larger than usual the words are.
    final scaler = MediaQuery.textScalerOf(context);
    final scale = scaler.scale(14) / 14;
    final sides = _filled
        ? ButtonStyleButton.scaledPadding(
            const EdgeInsetsDirectional.only(start: 16, end: 24),
            const EdgeInsetsDirectional.only(start: 8, end: 12),
            const EdgeInsetsDirectional.only(start: 4, end: 6),
            scale,
          )
        : ButtonStyleButton.scaledPadding(
            const EdgeInsets.symmetric(horizontal: 12),
            const EdgeInsets.symmetric(horizontal: 8),
            const EdgeInsets.symmetric(horizontal: 4),
            scale,
          );
    final height = math.max(40 + tighter.dy, scaler.scale(14) * 1.43);
    final target = switch (theme.materialTapTargetSize) {
      MaterialTapTargetSize.padded => kMinInteractiveDimension + tighter.dy,
      MaterialTapTargetSize.shrinkWrap => 0.0,
    };
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: math.max(0, (target - height) / 2),
      ),
      child: IntrinsicWidth(
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: 64 + tighter.dx),
          child: ChromePillButton(
            onPressed: onPressed,
            height: height,
            padding: 0,
            fill: _filled ? scheme.primary : null,
            child: Padding(
              padding: sides,
              child: switch (icon) {
                final icon? => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: lerpDouble(8, 4, (scale - 1).clamp(0, 1))!,
                  children: [
                    Icon(icon, size: 18, color: ink),
                    Flexible(child: words),
                  ],
                ),
                null => words,
              },
            ),
          ),
        ),
      ),
    );
  }
}
