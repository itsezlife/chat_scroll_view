import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// The example's bottom sheet: the chrome sheet route
/// ([ChromeSheetRoute]) with a plain surface, for the demo's own sheets
/// (debug switches, link actions, a paste's preview).
///
/// The page reads the chrome face (the route's [ChromeSheetRoot]); the
/// surface is a [Material], so the content's buttons, switches and chips
/// work as on a screen. Content taller than the room left under the status
/// bar and above the keyboard scrolls inside the sheet, and its end clears
/// the bottom safe area. A tap on the barrier closes the sheet.
class ExampleSheet extends StatelessWidget {
  /// A sheet around [child].
  const ExampleSheet({required this.child, super.key});

  /// The content, laid out at its own height up to the room there is.
  final Widget child;

  /// How long the sheet takes to slide up.
  static const Duration openDuration = Duration(milliseconds: 300);

  /// How long the sheet takes to slide down.
  static const Duration closeDuration = Duration(milliseconds: 200);

  /// The gap kept between the sheet's top and the status bar.
  static const double topGap = 24;

  /// The widest the sheet grows on a wide window.
  static const double maxWidth = 640;

  /// Pushes the sheet [builder] builds over [context]'s navigator;
  /// completes with what the sheet pops, once it has gone.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) => ChromeSheetRoute.show<T>(
    context,
    opening: const ChromeSheetOpening.slide(
      open: openDuration,
      close: closeDuration,
    ),
    barrierColor: Colors.black54,
    settings: settings,
    builder: (context) => ExampleSheet(child: Builder(builder: builder)),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, constraints) => ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: math.max(0, constraints.maxHeight - padding.top - topGap),
        ),
        child: Material(
          color: colors.surfaceContainerLow,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: 8, bottom: padding.bottom + 8),
            child: child,
          ),
        ),
      ),
    );
  }
}
