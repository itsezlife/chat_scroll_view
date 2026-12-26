import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTextRoot;
import 'package:flutter/widgets.dart';

/// Where pictures float: over [child], the whole app.
///
/// It is mounted once a window, above the navigator (an app's `builder`), so
/// that a picture stays in its place while screens come and go; never by a
/// screen. Each of [floats] fills the window and shows one picture in it, the
/// later over the earlier; each keeps a place of its own.
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => FloatingMediaHost(
///     floats: [FloatingRound(controller: float, style: style)],
///     child: child!,
///   ),
/// )
/// ```
class FloatingMediaHost extends StatelessWidget {
  /// The [floats] over [child].
  const FloatingMediaHost({
    required this.floats,
    required this.child,
    super.key,
  });

  /// The floats.
  final List<Widget> floats;

  /// The app under them.
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      for (final float in floats)
        Positioned.fill(child: ChromeTextRoot(child: float)),
    ],
  );
}
