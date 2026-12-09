import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/glass/glass_material.dart';
import 'package:chrome_foundation/src/glass/glass_surface.dart';
import 'package:chrome_foundation/src/menu/chrome_menu.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_fit.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_look.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/glass_menu_motion.dart';
import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:chrome_foundation/src/tokens/glass_material_tokens.dart';
import 'package:flutter/widgets.dart';

/// The **glass menu** look: the menu of a control on glass, as one glass
/// shape that starts on the control and grows into the menu, then pours back
/// into it ([GlassMenuMotion]).
///
/// While the menu is up the control is hidden: the shape draws [content]
/// (the control's content without its glass) fading and shrinking inside
/// it, so the control seems to stretch into the menu. A control on glass of
/// its own ([anchorGlass]) settles with a small squash once the menu has
/// poured back; one without has the menu's glass fade in over it instead.
///
/// It hangs from a control at the top ([hangFrom], its top end corner 8
/// above the control's, covering it) or stands on one at the bottom
/// ([standOn], centred).
@immutable
final class GlassMenuLook extends ChromeMenuLook {
  /// The glass look.
  const GlassMenuLook({
    this.style = ChromeMenuStyle.glass,
    this.placement = hangFrom,
    this.content,
    this.anchorRadius,
    this.anchorGlass = true,
    this.anchorMaterial = GlassMaterial.button,
    this.material = GlassMaterial.menu,
    this.pinsOnLift = true,
  });

  /// Hanging from a control at the top: the menu's top end corner 8 above
  /// the control's, so it covers the control and grows down and toward the
  /// start.
  static const ChromeMenuPlacement hangFrom = ChromeMenuPlacement(
    covers: true,
    offset: 8,
    flips: false,
  );

  /// Standing on a control at the bottom: the menu's bottom on the
  /// control's, centred on it, so it grows up.
  static const ChromeMenuPlacement standOn = ChromeMenuPlacement(
    side: ChromeMenuSide.above,
    covers: true,
    align: ChromeMenuAlign.center,
    flips: false,
  );

  @override
  final ChromeMenuStyle style;

  @override
  final ChromeMenuPlacement placement;

  /// The control's content as the shape draws it while it grows out of the
  /// control; none draws the bare glass.
  final Widget? content;

  /// The control's corner radius; null is half its shorter side (a pill).
  final double? anchorRadius;

  /// Whether the control is drawn on glass of its own, which the menu
  /// stretches.
  final bool anchorGlass;

  /// The glass of the control; the shape's glass moves from it to
  /// [material] as it grows.
  final GlassMaterial anchorMaterial;

  /// The open menu's glass.
  final GlassMaterial material;

  /// True by default: the glass menu a held press opened stays when the
  /// press lifts past the rows, for taps.
  @override
  final bool pinsOnLift;

  @override
  Duration get settleDuration => anchorGlass
      ? GlassMenuMotion.durationOf(GlassMenuMotion.settleSeconds)
      : Duration.zero;

  @override
  ChromeMenuColors colorsOf(ChromePalette palette) =>
      ChromeMenuColors.glass(palette);

  @override
  Widget buildMenu(BuildContext context, ChromeMenuStage stage, Widget rows) =>
      _GlassMenuView(look: this, stage: stage, rows: rows);

  @override
  Widget buildAnchor(
    BuildContext context,
    ChromeMenuAnchorView view,
    Widget child,
  ) {
    final wobble = switch (view.settle) {
      final t? => GlassMenuMotion.settleWobble(
        t * GlassMenuMotion.settleSeconds,
        from: view.closedFrom,
      ),
      null => 0.0,
    };
    final settled = wobble == 0
        ? child
        : Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(1 + wobble / 2, 1 - wobble, 1),
            child: child,
          );
    return Visibility(
      visible: !view.open,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: true,
      child: settled,
    );
  }
}

class _GlassMenuView extends StatefulWidget {
  const _GlassMenuView({
    required this.look,
    required this.stage,
    required this.rows,
  });

  final GlassMenuLook look;
  final ChromeMenuStage stage;
  final Widget rows;

  @override
  State<_GlassMenuView> createState() => _GlassMenuViewState();
}

class _GlassMenuViewState extends State<_GlassMenuView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$clock = AnimationController(vsync: this);

  // Where the clock and the shape stood when the close began.
  double _reverseFrom = 1;
  double _shapeFrom = 1;
  bool _closing = false;
  ({double width, double height}) _factors = (width: 0, height: 0);

  ChromeMenuStage get _stage => widget.stage;

  @override
  void initState() {
    super.initState();
    _stage.addListener(_onStage);
    _$clock.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && _closing) _stage.gone();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_$clock.duration != null) return;
    final speed = ChromeMotionScope.of(context).speed;
    _$clock
      ..duration = speed.scale(
        GlassMenuMotion.durationOf(GlassMenuMotion.openSeconds),
      )
      ..reverseDuration = speed.scale(
        GlassMenuMotion.durationOf(GlassMenuMotion.closeSeconds),
      );
    unawaited(_$clock.forward());
  }

  @override
  void dispose() {
    _stage.removeListener(_onStage);
    _$clock.dispose();
    super.dispose();
  }

  void _onStage() {
    if (!_stage.closing || _closing) return;
    // The close starts: the shape pours back from where it is.
    _closing = true;
    _reverseFrom = math.max(_$clock.value, 1e-6);
    _shapeFrom = math.max(_factors.width, _factors.height).clamp(0.0, 1.0);
    _stage.closedFrom = _shapeFrom;
    if (_$clock.value == 0) {
      _stage.gone();
      return;
    }
    unawaited(_$clock.reverse());
  }

  ({double width, double height}) _factorsNow() {
    final value = _$clock.value;
    if (_closing) {
      final t = (1 - value / _reverseFrom) * GlassMenuMotion.closeSeconds;
      return GlassMenuMotion.closeAt(t, from: _shapeFrom);
    }
    if (_$clock.status == AnimationStatus.completed) {
      return (width: 1, height: 1);
    }
    return GlassMenuMotion.openAt(value * GlassMenuMotion.openSeconds);
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final rows = widget.rows;
    return AnimatedBuilder(
      animation: Listenable.merge([_$clock, _stage]),
      builder: (context, _) {
        final end = _stage.menu;
        final factors = _factors = _factorsNow();
        final m = math.max(factors.width, factors.height).clamp(0.0, 1.0);
        final opening = !_closing;
        final anchor = _stage.anchor;
        final anchorRadius =
            look.anchorRadius ?? math.min(anchor.width, anchor.height) / 2;
        final shape = Rect.fromLTRB(
          lerpDouble(anchor.left, end.left, factors.width)!,
          lerpDouble(anchor.top, end.top, factors.height)!,
          lerpDouble(anchor.right, end.right, factors.width)!,
          lerpDouble(anchor.bottom, end.bottom, factors.height)!,
        );
        final radius = GlassMenuMotion.radiusOf(
          shape.size,
          factors.height,
          anchorRadius,
        );
        final glass = ChromeThemeScope.glassOf(context);
        final colorsT = look.anchorGlass ? m : 1.0;
        final material = GlassMaterial.lerp(
          look.anchorMaterial,
          look.material,
          colorsT,
        );
        final colors = GlassMaterialColors.lerp(
          glass.colorsOf(look.anchorMaterial),
          glass.colorsOf(look.material),
          colorsT,
        );
        final below = _stage.side == ChromeMenuSide.below;
        final contentOpacity = below
            ? GlassMenuMotion.contentOpacity(m, opening: opening)
            : GlassMenuMotion.contentOpacityAbove(m, opening: opening);
        final anchorOpacity = GlassMenuMotion.anchorContentOpacity(
          m,
          opening: opening,
        );
        final anchorScale = GlassMenuMotion.anchorContentScale(m);
        final contentScale = below
            ? math.max(
                GlassMenuMotion.minContentScale,
                shape.width / math.max(1, end.width),
              )
            : 1.0;
        final origin = below
            ? AlignmentDirectional.topEnd.resolve(Directionality.of(context))
            : Alignment.topCenter;
        return Stack(
          children: [
            // The light dim of the screen.
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Color.fromRGBO(
                    0,
                    0,
                    0,
                    GlassMenuMotion.dimOpacity * m,
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: shape,
              child: GlassSurface(
                material: material,
                colors: colors,
                cornerRadius: radius,
                opacity: look.anchorGlass
                    ? 1
                    : GlassMenuMotion.glassOpacityWithoutAnchorGlass(m),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (look.content case final content?
                          when anchorOpacity > 0.004)
                        Positioned(
                          left: anchor.left - shape.left,
                          top: anchor.top - shape.top,
                          width: anchor.width,
                          height: anchor.height,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: anchorOpacity,
                              child: Transform.scale(
                                scale: anchorScale,
                                child: content,
                              ),
                            ),
                          ),
                        ),
                      if (contentOpacity > 0.004)
                        Positioned.fill(
                          child: OverflowBox(
                            alignment: origin,
                            minWidth: end.width,
                            maxWidth: end.width,
                            minHeight: end.height,
                            maxHeight: end.height,
                            child: Transform.scale(
                              scale: contentScale,
                              alignment: origin,
                              child: Opacity(
                                opacity: contentOpacity,
                                child: rows,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
