import 'package:chrome_foundation/src/sheet/chrome_sheet_route.dart'
    show ChromeTextRoot;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What a host lays over one surface's page: [child] is the page, and the
/// builder returns it with the host's layer for [surface] (its feedback
/// host).
typedef ChromeSurfaceLayerBuilder =
    Widget Function(BuildContext context, ChromeSurface surface, Widget child);

/// The host's **surface layer**: what every surface's page gets laid over
/// it, put once above the host's navigators.
///
/// Feedback (a bulletin, a toast, a denial) belongs on the surface the user
/// is looking at. A host that mounts one feedback host on its main screen
/// shows everything a sheet, a viewer or a dialog raises behind it. With a
/// layer, each surface mounts its own: the [ChromeSurfaceRoot] at the root
/// of every surface's page (every [ChromeTextRoot] a route's page puts
/// there) calls [builder] once for its route, and the host's layer
/// registers that surface wherever its feedback goes.
///
/// The layer knows no feedback type: a host with a bulletin package lays a
/// bulletin host there, a host with none puts no layer.
class ChromeSurfaceLayer extends InheritedWidget {
  /// Lays [builder]'s layer over each surface's page below [child].
  const ChromeSurfaceLayer({
    required this.builder,
    required super.child,
    super.key,
  });

  /// Builds the host's layer over one surface's page.
  final ChromeSurfaceLayerBuilder builder;

  /// The nearest layer, or null where the host puts none.
  static ChromeSurfaceLayer? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChromeSurfaceLayer>();

  @override
  bool updateShouldNotify(ChromeSurfaceLayer oldWidget) =>
      builder != oldWidget.builder;
}

/// One **surface**: the page of a route (a sheet, a viewer, a dialog, a
/// popup, a pushed page) as the host's [ChromeSurfaceLayer] sees it.
///
/// Made by the [ChromeSurfaceRoot] of its route, once; a surface's own
/// chrome reports what covers its edges into it ([ChromeSurfaceBar]), so a
/// notice over it keeps clear of its bars as one over a screen keeps clear
/// of its composer.
final class ChromeSurface {
  ChromeSurface._(this.route, {ValueListenable<bool>? closing})
    : closing = closing ?? const _$Open();

  /// The route whose page this is; null for a surface in an overlay entry
  /// ([ChromeSurfaceRoot.overlay]).
  final Route<Object?>? route;

  /// Whether the surface has started to close. Always false for a route's
  /// page, whose route's animation says it; an overlay entry's surface
  /// plays its own leave, and its root reports it here
  /// ([ChromeSurfaceRoot.overlay]) so a layer leaves as the leave starts.
  final ValueListenable<bool> closing;

  final ValueNotifier<EdgeInsets> _$bars = ValueNotifier(EdgeInsets.zero);
  Object? _$bottomReporter;

  /// What the surface's own bars cover, from each edge of the screen: at
  /// the bottom, from the screen's bottom edge to the top of its bottom bar
  /// (a raised keyboard under the bar included). Zero until a bar reports;
  /// a layer then keeps clear of the view padding and the keyboard alone.
  ValueListenable<EdgeInsets> get bars => _$bars;

  /// The surface of the page above [context], or null outside a surface (a
  /// host's screen without a root, or no [ChromeSurfaceLayer]).
  static ChromeSurface? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ChromeSurfaceScope>()?.surface;

  bool _$disposed = false;

  void _reportBottom(Object reporter, double? extent) {
    if (_$disposed) return;
    if (extent == null) {
      if (!identical(_$bottomReporter, reporter)) return;
      _$bottomReporter = null;
    } else {
      _$bottomReporter = reporter;
    }
    final bars = _$bars.value.copyWith(bottom: extent ?? 0);
    if (bars == _$bars.value) return;
    // A bar that goes away goes in the middle of a frame (its render object
    // detaches while the tree builds), and a layer listening would be
    // changed while it builds: that report lands after the frame.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_$disposed) _$bars.value = bars;
      });
      return;
    }
    _$bars.value = bars;
  }

  void _dispose() {
    _$disposed = true;
    _$bars.dispose();
  }
}

/// The root of a surface's page: under a [ChromeSurfaceLayer], lays the
/// host's layer over [child] for its route, once ([ChromeSurfaceRoot.overlay]
/// for an overlay entry that covers the screen).
///
/// [ChromeTextRoot] puts one at every page root it is used at, so a package
/// whose routes keep the text-root rule gives every surface it opens a
/// layer without knowing the host's feedback. It does nothing outside a
/// route (a root above the navigator), without a layer, or below another
/// root of the same route (a root nested in a page, a popup's root inside
/// the route that opened it): one surface per route.
class ChromeSurfaceRoot extends StatefulWidget {
  /// A root over [child].
  const ChromeSurfaceRoot({required this.child, super.key})
    : overlay = false,
      closing = null;

  /// The root of an overlay entry that is a surface of its own: one that
  /// covers what is under it (a scrim, a modal box), drawn in an overlay
  /// rather than pushed as a route. It makes a surface wherever it is not
  /// under another root's surface, route or not.
  ///
  /// [closing] turns true as the entry starts its leave, before it is
  /// removed ([ChromeSurface.closing]). A small popup that covers nothing
  /// (a pointer menu) puts none: a notice raised while it is up stays on
  /// the surface it opened over, which the user still sees.
  const ChromeSurfaceRoot.overlay({
    required this.child,
    this.closing,
    super.key,
  }) : overlay = true;

  /// The page.
  final Widget child;

  /// Whether this root makes a surface outside a route
  /// ([ChromeSurfaceRoot.overlay]).
  final bool overlay;

  /// Whether the overlay's surface has started to close; null never.
  final ValueListenable<bool>? closing;

  @override
  State<ChromeSurfaceRoot> createState() => _ChromeSurfaceRootState();
}

class _ChromeSurfaceRootState extends State<ChromeSurfaceRoot> {
  ChromeSurface? _$surface;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Without a layer the root reads nothing more: no route dependency.
    final route = ChromeSurfaceLayer.maybeOf(context) == null
        ? null
        : ModalRoute.of(context);
    final outer = context
        .getInheritedWidgetOfExactType<_ChromeSurfaceScope>()
        ?.surface;
    if (widget.overlay) {
      // An overlay's surface is its own, inside no other surface.
      final owns = ChromeSurfaceLayer.maybeOf(context) != null && outer == null;
      if (!owns) {
        _$surface?._dispose();
        _$surface = null;
      } else {
        _$surface ??= ChromeSurface._(null, closing: widget.closing);
      }
      return;
    }
    final owns = route != null && !identical(outer?.route, route);
    if (!owns) {
      _$surface?._dispose();
      _$surface = null;
    } else if (!identical(_$surface?.route, route)) {
      _$surface?._dispose();
      _$surface = ChromeSurface._(route);
    }
  }

  @override
  void dispose() {
    _$surface?._dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = _$surface;
    final layer = ChromeSurfaceLayer.maybeOf(context);
    if (surface == null || layer == null) return widget.child;
    return _ChromeSurfaceScope(
      surface: surface,
      child: Builder(
        builder: (context) => layer.builder(context, surface, widget.child),
      ),
    );
  }
}

// The closing state of a route's page: never, its route's animation says.
final class _$Open implements ValueListenable<bool> {
  const _$Open();

  @override
  bool get value => false;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

class _ChromeSurfaceScope extends InheritedWidget {
  const _ChromeSurfaceScope({required this.surface, required super.child});

  final ChromeSurface surface;

  @override
  bool updateShouldNotify(_ChromeSurfaceScope oldWidget) =>
      !identical(surface, oldWidget.surface);
}

/// Reports [child] as its surface's bottom bar: how far up from the
/// screen's bottom edge its top stands ([ChromeSurface.bars]), after each
/// layout, so a notice over the surface stands above it.
///
/// For the bar a surface keeps at its bottom (tabs, a caption and a send
/// button, a viewer's controls). Outside a surface it only lays [child] out.
/// The report lands after the frame: a layer reading it in a build would
/// otherwise be changed while the frame builds.
class ChromeSurfaceBar extends SingleChildRenderObjectWidget {
  /// Reports [child] as the bottom bar.
  const ChromeSurfaceBar({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSurfaceBar(ChromeSurface.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSurfaceBar).surface = ChromeSurface.maybeOf(
        context,
      );
}

class _RenderSurfaceBar extends RenderProxyBox {
  _RenderSurfaceBar(this._surface);

  ChromeSurface? _surface;
  bool _$scheduled = false;

  set surface(ChromeSurface? value) {
    if (identical(value, _surface)) return;
    _surface?._reportBottom(this, null);
    _surface = value;
    markNeedsPaint();
  }

  // The position is known once painted; a bar that moves without laying
  // out again (it slides with its sheet) is painted again, so the report
  // follows it.
  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (_surface == null || _$scheduled) return;
    _$scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _$scheduled = false;
      _report();
    });
  }

  void _report() {
    final surface = _surface;
    if (surface == null || !attached || !hasSize) return;
    // From the bottom of the view the bar is drawn in: a notice host lays
    // out over the whole view.
    if (owner?.rootNode case RenderView(:final size)) {
      final top = localToGlobal(Offset.zero).dy;
      surface._reportBottom(this, (size.height - top).clamp(0, size.height));
    }
  }

  @override
  void detach() {
    _surface?._reportBottom(this, null);
    super.detach();
  }
}
