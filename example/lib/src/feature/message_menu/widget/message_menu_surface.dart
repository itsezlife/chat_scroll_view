import 'package:bulletins/bulletins.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// One message menu's page as a **surface**: the feedback raised while the
/// menu is up shows over it, not on the chat behind (a denial, a job's
/// outcome); what the chosen row reports shows on the chat it uncovers.
///
/// The menu's route is the viewport package's, which knows no chrome, so
/// the surface's root goes around the session the host hands it
/// ([root]), around the menu and its full reaction picker. That route plays its own leave and is
/// removed after it, with no route animation for the surface to read, so
/// the session takes it off the surface stack as the menu starts to close
/// ([leave]); a notice raised by the chosen row then goes to the chat.
/// Without it, the row's notice would land on the closing menu and vanish
/// with it a moment later.
final class MessageMenuSurface {
  Route<Object?>? _$route;

  /// The root of the menu's surface, around its [session].
  Widget root(BuildContext context, Widget session) {
    _$route ??= ModalRoute.of(context);
    return ChromeSurfaceRoot(child: session);
  }

  /// Takes the menu's surface off [surfaces], once its session has an
  /// outcome (a chosen row, a dismissal).
  void leave(BulletinSurfaces? surfaces) {
    if (_$route case final route?) surfaces?.leave(route);
  }
}
