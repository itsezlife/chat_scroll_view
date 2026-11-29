import 'package:bulletins/src/controller/bulletin_controller.dart';
import 'package:bulletins/src/surface/bulletin_surfaces.dart';
import 'package:flutter/widgets.dart';

/// Where feedback raised under a context goes: the bulletin slot of the
/// surface that context is in.
///
/// A `BulletinHost` and a `BulletinSurface` put one over their content.
/// Code with a `BuildContext` (a tap's handler, a menu's action, a page's
/// callback) shows through [of], never through a controller captured where
/// a screen was built: the tap's context belongs to the surface the tap was
/// on, so the notice lands there, over that surface and above its bars.
///
/// Under a [BulletinSurfaces] stack the answer follows the surface's life:
/// its own slot while it is live; once it has started to close, the
/// topmost live surface's (what a sheet raises as it goes shows on the
/// screen it uncovers); and for a host whose route another host already
/// holds, that host's slot.
class BulletinScope extends InheritedWidget {
  /// The scope of [controller], the slot of the surface [owner] (its route)
  /// on [surfaces].
  const BulletinScope({
    required this.controller,
    required super.child,
    this.surfaces,
    this.owner,
    super.key,
  });

  /// The slot of the host that put this scope.
  final BulletinController controller;

  /// The app's stack, if any.
  final BulletinSurfaces? surfaces;

  /// The surface (route) the host is in; null outside a route.
  final Object? owner;

  /// The slot feedback raised now goes to.
  BulletinController get target {
    final stack = surfaces;
    if (stack == null) return controller;
    return stack.controllerOf(owner ?? controller) ?? stack.top ?? controller;
  }

  /// The slot feedback raised under [context] goes to now, or null outside
  /// any host.
  ///
  /// Without a scope the topmost live surface of the app's stack, if there
  /// is one: a context above every surface (a host's root) has no surface
  /// of its own.
  static BulletinController? maybeOf(BuildContext context) =>
      switch (context.getInheritedWidgetOfExactType<BulletinScope>()) {
        final scope? => scope.target,
        null => BulletinSurfaces.maybeOf(context)?.top,
      };

  /// [maybeOf], for a context that is in a surface with a host.
  static BulletinController of(BuildContext context) =>
      switch (maybeOf(context)) {
        final controller? => controller,
        null => throw FlutterError(
          'No BulletinHost or BulletinSurface above this context: the '
          'surface it is in shows no bulletins.',
        ),
      };

  @override
  bool updateShouldNotify(BulletinScope oldWidget) =>
      !identical(controller, oldWidget.controller) ||
      !identical(surfaces, oldWidget.surfaces) ||
      !identical(owner, oldWidget.owner);
}
