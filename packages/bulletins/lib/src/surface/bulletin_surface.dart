import 'dart:math' as math;

import 'package:bulletins/src/controller/bulletin_clock.dart';
import 'package:bulletins/src/controller/bulletin_controller.dart';
import 'package:bulletins/src/policy/bulletin_policy.dart';
import 'package:bulletins/src/surface/bulletin_scope.dart';
import 'package:bulletins/src/surface/bulletin_surfaces.dart';
import 'package:bulletins/src/view/bulletin_builders.dart';
import 'package:bulletins/src/view/bulletin_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A surface's own bulletins: a slot of its own and a [BulletinHost] over
/// the whole surface, mounted from anywhere in its page.
///
/// For a route's page a host lays this over (a sheet, a viewer, a dialog, a
/// pushed page): the card is drawn in the route's overlay right above the
/// route, so it covers the page wherever in the page this sits (the root,
/// or only a bottom slot the host fills), neither moves nor fades with the
/// page's own transition, and stays under any route pushed later. It keeps
/// clear of [bars] (what the surface's own bars cover, from each screen
/// edge), of the view padding and of a raised keyboard.
///
/// The host it mounts registers the slot as its route's surface on the
/// app's [BulletinSurfaces], so feedback raised without a context shows
/// here while the surface is on top; [child] finds it through
/// [BulletinScope.of]. In a route another host already holds (the screen's
/// own, a sheet's own layer) it shows nothing, and its scope answers that
/// host's slot.
///
/// In an overlay entry (no route) it is the entry's surface: given
/// [closing], it leaves the stack as that turns true, the entry's own
/// leave starting, and its notice goes with it.
class BulletinSurface extends StatefulWidget {
  /// The bulletins of the surface [child] is the page of.
  const BulletinSurface({
    required this.child,
    this.bars,
    this.policy,
    this.clock,
    this.builders = const BulletinBuilders(),
    this.decorate,
    this.announce,
    this.closing,
    super.key,
  });

  /// Whether the surface has started to close, for one whose route's
  /// animation does not say it (an overlay entry's); null never. As it
  /// turns true the slot leaves the stack and its notice closes as
  /// `surfaceGone`: what is raised from then on shows on the surface below.
  final ValueListenable<bool>? closing;

  /// What the surface's own bars cover, from each edge of the screen (at
  /// the bottom: from the screen's bottom edge to its bar's top). Null for
  /// none: the view padding and the keyboard alone.
  final ValueListenable<EdgeInsets>? bars;

  /// The slot's policy; null for the running platform's.
  final BulletinPolicy? policy;

  /// The slot's clock; null for the system's.
  final BulletinClock? clock;

  /// How the card is drawn.
  final BulletinBuilders builders;

  /// Wraps the host's layer (the scopes the host's builders read: icons, a
  /// text style). The page itself is not wrapped.
  final TransitionBuilder? decorate;

  /// Speaks a bulletin when it shows; null uses the platform service.
  final BulletinAnnounce? announce;

  /// The surface's page.
  final Widget child;

  @override
  State<BulletinSurface> createState() => _BulletinSurfaceState();
}

class _BulletinSurfaceState extends State<BulletinSurface> {
  late final BulletinController _$controller = BulletinController(
    policy: widget.policy,
    clock: widget.clock,
  );
  final OverlayPortalController _$portal = OverlayPortalController();

  BulletinSurfaces? _$surfaces;
  ModalRoute<Object?>? _$route;

  @override
  void initState() {
    super.initState();
    _$portal.show();
    widget.closing?.addListener(_onClosing);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _$surfaces = BulletinSurfaces.maybeOf(context);
    _$route = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(BulletinSurface old) {
    super.didUpdateWidget(old);
    if (!identical(old.closing, widget.closing)) {
      old.closing?.removeListener(_onClosing);
      widget.closing?.addListener(_onClosing);
      _onClosing();
    }
  }

  @override
  void dispose() {
    widget.closing?.removeListener(_onClosing);
    _$controller.dispose();
    super.dispose();
  }

  // The surface starts its own leave: its slot leaves the stack now (the
  // host registered it for its route, or for itself outside one).
  void _onClosing() {
    if (widget.closing?.value ?? false) {
      _$surfaces?.leave(_$route ?? _$controller);
    }
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _$portal,
    overlayChildBuilder: _layer,
    child: BulletinScope(
      controller: _$controller,
      surfaces: BulletinSurfaces.maybeOf(context),
      owner: ModalRoute.of(context),
      child: widget.child,
    ),
  );

  // The host over the whole overlay, its card clear of the bars: the bars
  // join the view padding the host keeps clear of when it has no
  // obstruction of its own, beside the keyboard.
  Widget _layer(BuildContext context) {
    Widget host(EdgeInsets bars) {
      final media = MediaQuery.of(context);
      final padding = media.viewPadding;
      return MediaQuery(
        data: media.copyWith(
          viewPadding: padding.copyWith(
            top: math.max(padding.top, bars.top),
            bottom: math.max(padding.bottom, bars.bottom),
          ),
        ),
        child: BulletinHost(
          controller: _$controller,
          builders: widget.builders,
          announce: widget.announce,
          // Pointers outside the card reach the page under the layer.
          child: const SizedBox.expand(),
        ),
      );
    }

    final layer = switch (widget.bars) {
      final bars? => ValueListenableBuilder<EdgeInsets>(
        valueListenable: bars,
        builder: (context, value, _) => host(value),
      ),
      null => host(EdgeInsets.zero),
    };
    return switch (widget.decorate) {
      final decorate? => decorate(context, layer),
      null => layer,
    };
  }
}
