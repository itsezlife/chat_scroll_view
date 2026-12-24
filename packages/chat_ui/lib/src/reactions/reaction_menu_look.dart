import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';

/// The look of the reactions' small menus: a phone's zooms out of its place
/// over a dimmed chat, a desktop's grows. The web goes by the window's input
/// class.
abstract final class ReactionMenuLook {
  /// The look under [context], its rows in [style].
  static ClassicMenuLook of(BuildContext context, ChromeMenuStyle style) {
    final phone = switch (defaultTargetPlatform) {
      _ when kIsWeb => ChromeInputClass.of(context).isTouch,
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    return ClassicMenuLook(
      style: style,
      motion: phone ? const AppearMotion.zoom() : const AppearMotion.grow(),
      dim: phone ? 0.2 : 0,
    );
  }
}
