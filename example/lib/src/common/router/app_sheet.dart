import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/theme/app_sheet_tokens.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// The app's bottom sheet: the chrome sheet route
/// ([ChromeSheetRoute]) over a [ChromeSheet] with a Material-coloured
/// surface, for the app's own sheets (link actions, a paste's preview, debug
/// switches).
///
/// The page reads the chrome face (the route's [ChromeSheetRoot]); the body
/// sits on a transparent [Material], so the content's buttons, switches and
/// chips work as on a screen. Content taller than the room left under the
/// status bar and above the keyboard scrolls inside the sheet, and its end
/// clears the bottom safe area. A tap on the barrier closes the sheet, and
/// so does a pull down, which the chrome sheet takes by default.
class AppSheet extends StatelessWidget {
  /// A sheet around [child].
  const AppSheet({required this.child, super.key});

  /// The content, laid out at its own height up to the room there is.
  final Widget child;

  /// How long the sheet takes to slide up.
  static const Duration openDuration = Duration(milliseconds: 300);

  /// How long the sheet takes to slide down.
  static const Duration closeDuration = Duration(milliseconds: 200);

  /// The widest the sheet grows on a wide window.
  static const double maxWidth = 640;

  /// Pushes the sheet [builder] builds over [context]'s navigator;
  /// completes with what the sheet pops, once it has gone. A page opens one
  /// sheet at a time ([AppNavigator.open]): null at once for a second.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) => AppNavigator.open(
    context,
    () => ChromeSheetRoute.show<T>(
      context,
      opening: const ChromeSheetOpening.slide(
        open: openDuration,
        close: closeDuration,
      ),
      barrierColor: AppSheetTokens.barrier,
      settings: settings,
      builder: (context) => AppSheet(child: Builder(builder: builder)),
    ),
  );

  @override
  Widget build(BuildContext context) => ChromeSheet(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    radius: 16,
    maxWidth: maxWidth,
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Material(type: MaterialType.transparency, child: child),
  );
}
