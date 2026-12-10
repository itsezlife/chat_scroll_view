import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/widgets.dart';

/// The chrome's **box**: the palette's surface, 12 round, with the palette's
/// shadow, around [child]; the face of a box on a `ChromeBoxLayer` (an
/// alert, a field, a progress).
///
/// [width] fixes its width, or [maxWidth] caps it (and [maxHeight]): a box
/// sizes itself, and its child is laid out inside.
class ChromeBox extends StatelessWidget {
  /// A box around [child].
  const ChromeBox({
    required this.child,
    this.width,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
    super.key,
  });

  /// The box's width; null for the child's.
  final double? width;

  /// The widest the box grows when it has no [width].
  final double maxWidth;

  /// The tallest the box grows.
  final double maxHeight;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: width ?? maxWidth,
        maxHeight: maxHeight,
      ).tighten(width: width),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: palette.shadow, blurRadius: 24)],
        ),
        child: child,
      ),
    );
  }
}
