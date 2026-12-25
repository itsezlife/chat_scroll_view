import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

/// The app's bulletins on every surface it or a package opens: one stack
/// for the app, and each surface's own host.
///
/// [scope] goes above the navigator. It puts the app's [BulletinSurfaces]
/// there, and a [ChromeSurfaceLayer] whose layer is a [BulletinSurface]:
/// every route page with a chrome text root (a sheet, a viewer, a confirm
/// box, a dialog, a debug page) then mounts its own host, drawn over the
/// page and above the bar the page reports ([ChromeSurfaceBar]), in the
/// chat's look. A denial, a save's outcome or a notice raised while that
/// surface is up shows on it, not on the chat behind.
///
/// The chat screen keeps its own host over the chat region (its glass card
/// samples the chat); that host holds the chat's route, so a popup's text
/// root inside the chat mounts none.
abstract final class ChatSurfaceBulletins {
  /// The app's stack and the surfaces' layer over [child].
  static Widget scope({
    required BulletinSurfaces surfaces,
    required Widget child,
  }) => BulletinSurfacesScope(
    surfaces: surfaces,
    child: ChromeSurfaceLayer(builder: layer, child: child),
  );

  /// The bulletins of [surface], over [child], its page.
  static Widget layer(
    BuildContext context,
    ChromeSurface surface,
    Widget child,
  ) {
    final policy = BulletinPolicy.current();
    return BulletinSurface(
      policy: policy,
      bars: surface.bars,
      // An overlay entry's surface leaves as its own leave starts.
      closing: surface.closing,
      // The card a sheet shows: the reference shows the same notice over a
      // sheet as over the screen, but the glass card only over the chat.
      builders: ChatBulletins.buildersFor(policy, overChat: false),
      decorate: _decorate,
      child: child,
    );
  }

  // The chat's bulletins sit in the screen's `Material`, whose body style
  // their text inherits; a surface's layer may have none above it, so it
  // gets the same one, around the card only (the page keeps its own text
  // root). The icons are the chat's and the saves'.
  static Widget _decorate(BuildContext context, Widget? layer) => Material(
    type: MaterialType.transparency,
    child: ChromeIconScope(
      icons: const {...ChatBulletins.icons, ...ChatSaveFeedback.icons},
      child: layer ?? const SizedBox.shrink(),
    ),
  );
}
