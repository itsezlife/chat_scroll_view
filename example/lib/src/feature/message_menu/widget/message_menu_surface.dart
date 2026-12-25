import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// One message menu's page as a **surface**: the feedback raised while the
/// menu is up shows over it, not on the chat behind (a denial, a job's
/// outcome); what the chosen row reports shows on the chat it uncovers.
///
/// The menu's route is the viewport package's, which knows no chrome, so
/// the surface's root goes in the transition the host hands it
/// ([transition]), around the menu. That route plays its own leave and is
/// removed after it, with no route animation for the surface to read, so
/// the session takes it off the surface stack as the menu starts to close
/// ([leave]); a notice raised by the chosen row then goes to the chat.
/// Without it, the row's notice would land on the closing menu and vanish
/// with it a moment later.
final class MessageMenuSurface {
  /// The surface of one menu in [chrome].
  MessageMenuSurface(this.chrome);

  /// How the menu looks and moves.
  final MessageMenuChrome chrome;

  Route<Object?>? _$route;

  /// [MessageMenuChrome.transition] at the root of the menu's surface.
  Widget transition(
    BuildContext context,
    ChatMessageMenuTransition transition,
    Widget menu,
  ) {
    _$route ??= ModalRoute.of(context);
    return ChromeSurfaceRoot(
      child: chrome.transition(context, transition, menu),
    );
  }

  /// Takes the menu's surface off [surfaces], once its session has an
  /// outcome (a chosen row, a dismissal).
  void leave(BulletinSurfaces? surfaces) {
    if (_$route case final route?) surfaces?.leave(route);
  }
}
