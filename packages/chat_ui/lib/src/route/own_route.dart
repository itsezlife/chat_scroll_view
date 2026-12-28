import 'package:flutter/widgets.dart';

/// The route a surface of this package is on.
abstract final class OwnRoute {
  /// Takes the route of [surface] away, whatever lies over it: with its way
  /// out where it is the uppermost, at once where it is under another one.
  /// Nothing where it is gone or on its way.
  static void leave(BuildContext? surface) {
    if (surface == null || !surface.mounted) return;
    final route = ModalRoute.of(surface);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(surface);
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }
}
