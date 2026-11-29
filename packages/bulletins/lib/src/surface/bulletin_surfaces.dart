import 'package:bulletins/src/bulletin/bulletin.dart';
import 'package:bulletins/src/controller/bulletin_controller.dart';
import 'package:flutter/widgets.dart';

/// The **surface stack**: the live surfaces of an app, each with its
/// bulletin slot, the topmost last.
///
/// Feedback raised with a `BuildContext` finds its surface's slot from that
/// context (`BulletinScope.of`). Feedback raised without one (a denial a
/// controller reports, a job's outcome, a callback) has no surface of its
/// own: [show] puts it on the topmost live surface, the one the user is
/// looking at. One stack per app, above its navigators
/// ([BulletinSurfacesScope]), so one bulletin is visible app-wide.
///
/// A `BulletinHost` registers its slot here when it mounts in a route and
/// leaves when the route starts to close; the notice on it then leaves too
/// ([BulletinExit.surfaceGone], which commits an Undo) and does not jump to
/// the surface below. A route has one surface: the first slot registered
/// for it holds it, and a later one there is not registered (a popup's host
/// inside the route that opened it).
final class BulletinSurfaces {
  /// An empty stack.
  BulletinSurfaces();

  final List<BulletinSurfaceRegistration> _$live = [];

  /// The topmost live surface's slot, or null with none.
  BulletinController? get top => switch (_$live) {
    [..., final last] => last.controller,
    [] => null,
  };

  /// The slot of the live surface of [owner] (its route), or null when that
  /// surface is not live (not registered, or closing).
  BulletinController? controllerOf(Object owner) => _$live
      .where((registration) => identical(registration.owner, owner))
      .firstOrNull
      ?.controller;

  /// Shows [bulletin] on the topmost live surface; null when there is none,
  /// and then it shows nowhere.
  BulletinHandle? show(Bulletin bulletin) => top?.show(bulletin);

  /// Registers [controller] as the slot of the surface [owner] (its route;
  /// by default the controller itself, for a host with no route), on top.
  /// Null when [owner] already has a live surface or [controller] is
  /// disposed.
  BulletinSurfaceRegistration? register(
    BulletinController controller, {
    Object? owner,
  }) {
    final key = owner ?? controller;
    if (controller.isDisposed || controllerOf(key) != null) return null;
    final registration = BulletinSurfaceRegistration._(this, controller, key);
    _$live.add(registration);
    return registration;
  }

  /// Takes the live surface of [owner] (its route) off the stack now, and
  /// closes the notice on it as [BulletinExit.surfaceGone]; nothing when
  /// [owner] has no live surface.
  ///
  /// For a route whose closing its animation does not show: a session that
  /// plays its own leave and then removes its route (a message menu). Its
  /// host would leave only when the route goes, so a notice raised by what
  /// the user chose there would land on it and vanish a moment later. The
  /// session calls this as it starts to close, and that notice shows on
  /// the surface below, as one raised while a popped route closes does.
  void leave(Object owner) {
    for (final registration in List.of(_$live)) {
      if (!identical(registration.owner, owner)) continue;
      registration.remove();
      registration.controller.detach();
    }
  }

  /// The stack above [context], or null where the host puts none. Read
  /// without a dependency: the stack lives as long as the app.
  static BulletinSurfaces? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BulletinSurfacesScope>()?.surfaces;
}

/// One surface's place on a [BulletinSurfaces] stack.
final class BulletinSurfaceRegistration {
  BulletinSurfaceRegistration._(this._stack, this.controller, this.owner);

  final BulletinSurfaces _stack;

  /// The surface's slot.
  final BulletinController controller;

  /// What the surface is (its route).
  final Object owner;

  /// Whether it is still on the stack.
  bool get isLive => _stack._$live.contains(this);

  /// Takes the surface off the stack; idempotent.
  void remove() => _stack._$live.remove(this);
}

/// Puts the app's [BulletinSurfaces] above [child]: one, above the
/// navigators, so every surface registers on the same stack.
class BulletinSurfacesScope extends InheritedWidget {
  /// Provides [surfaces] to [child].
  const BulletinSurfacesScope({
    required this.surfaces,
    required super.child,
    super.key,
  });

  /// The app's stack.
  final BulletinSurfaces surfaces;

  @override
  bool updateShouldNotify(BulletinSurfacesScope oldWidget) =>
      !identical(surfaces, oldWidget.surfaces);
}
