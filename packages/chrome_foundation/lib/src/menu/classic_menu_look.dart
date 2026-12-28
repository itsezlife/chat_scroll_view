import 'dart:async';

import 'package:chrome_foundation/src/menu/chrome_menu.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_fit.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_look.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/motion/appear_controller.dart';
import 'package:chrome_foundation/src/motion/appear_motion.dart';
import 'package:chrome_foundation/src/motion/chrome_appear.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How a **classic popup** opens and closes, per platform family: an
/// [AppearMotion] played about the popup's corner at its control.
abstract final class ClassicMenuMotion {
  /// The popup's motion on [platform]: the phone popup's unfold on Android
  /// and on iOS alike (one look for both phones), the desktop panel's grow
  /// on a desktop.
  static AppearMotion forPlatform(TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.android ||
        TargetPlatform.fuchsia ||
        TargetPlatform.iOS => const AppearMotion.unfold(),
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => const AppearMotion.grow(),
      };
}

/// The **classic popup** look: a raised card with rounded corners and a
/// soft shadow, opening from its corner at the control that opened it, by
/// [motion] (the platform family's, [ClassicMenuMotion.forPlatform], when
/// null). The screen is not dimmed unless [dim] says so. A [palette] of its
/// own colours the card, the rows and their custom rows (a dark popup over
/// a dark viewer in a light app); the theme's palette when null.
///
/// Its default placement drops it down from the control's end corner,
/// covering the control ([dropDown]), and turns it up when it does not fit
/// below.
@immutable
final class ClassicMenuLook extends ChromeMenuLook {
  /// The classic look.
  const ClassicMenuLook({
    this.style = ChromeMenuStyle.standard,
    this.placement = dropDown,
    this.motion,
    this.cornerRadius = 12,
    this.dim = 0,
    this.palette,
    this.pinsOnLift = false,
    this.shadows,
  });

  /// Over the control, its top end corner on the control's, turned up when
  /// it does not fit below: the popup of a bar's more-options button.
  static const ChromeMenuPlacement dropDown = ChromeMenuPlacement(covers: true);

  /// Above the control, beside it: the popup of a button at the bottom of
  /// the screen (a send button held).
  static const ChromeMenuPlacement popUp = ChromeMenuPlacement(
    side: ChromeMenuSide.above,
    offset: 8,
  );

  @override
  final ChromeMenuStyle style;

  @override
  final ChromeMenuPlacement placement;

  /// The open and close; null is the platform family's.
  final AppearMotion? motion;

  /// The card's corner radius.
  final double cornerRadius;

  /// How dark the screen behind the open popup is (black at this opacity).
  final double dim;

  /// The popup's own palette; the theme's when null.
  final ChromePalette? palette;

  /// False by default: the classic popup a held press opened goes when the
  /// press ends, on a row (chosen) or past the rows (closed).
  @override
  final bool pinsOnLift;

  /// The card's shadow; null is the popup's soft one ([shadowsOf]).
  final List<BoxShadow>? shadows;

  /// The card's shadow over [palette]: [shadows], or the palette's shadow
  /// colour at 18 % blurred by 12, 2 down.
  List<BoxShadow> shadowsOf(ChromePalette palette) =>
      shadows ??
      [
        BoxShadow(
          color: palette.shadow.withValues(alpha: 0.18),
          blurRadius: 12,
          offset: const Offset(0, 2),
        ),
      ];

  /// The motion this look plays on the running platform.
  AppearMotion get motionNow =>
      motion ?? ClassicMenuMotion.forPlatform(defaultTargetPlatform);

  @override
  ChromeMenuColors colorsOf(ChromePalette palette) =>
      ChromeMenuColors.classic(this.palette ?? palette);

  @override
  Widget buildMenu(BuildContext context, ChromeMenuStage stage, Widget rows) {
    final view = _ClassicMenuView(look: this, stage: stage, rows: rows);
    // The rows are built under the view, so a custom row (the speed
    // slider) reads the popup's palette, not the screen's.
    return switch (palette) {
      final palette? => ChromeThemeScope(palette: palette, child: view),
      null => view,
    };
  }
}

class _ClassicMenuView extends StatefulWidget {
  const _ClassicMenuView({
    required this.look,
    required this.stage,
    required this.rows,
  });

  final ClassicMenuLook look;
  final ChromeMenuStage stage;
  final Widget rows;

  @override
  State<_ClassicMenuView> createState() => _ClassicMenuViewState();
}

class _ClassicMenuViewState extends State<_ClassicMenuView>
    with TickerProviderStateMixin {
  late final AppearController _$clock = AppearController(vsync: this);
  late final AppearMotion _motion = widget.look.motionNow;
  bool _started = false;
  bool _closing = false;

  ChromeMenuStage get _stage => widget.stage;

  ChromeMotionData get _speed =>
      ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard;

  @override
  void initState() {
    super.initState();
    _stage.addListener(_onStage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(
      _$clock.show(
        showDuration: _motion.showDuration(_speed, rows: _rowCount),
        hideDuration: _motion.hideDuration(_speed),
      ),
    );
  }

  int get _rowCount =>
      (_stage.menu.height / widget.look.style.rowHeight).floor();

  @override
  void dispose() {
    _stage.removeListener(_onStage);
    _$clock.dispose();
    super.dispose();
  }

  void _onStage() {
    if (!_stage.closing || _closing) return;
    _closing = true;
    _stage.closedFrom = _$clock.showProgress;
    unawaited(
      _$clock.hide(hideDuration: _motion.hideDuration(_speed)).then((_) {
        if (mounted && _$clock.hideProgress >= 1) _stage.gone();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final palette = ChromeThemeScope.paletteOf(context);
    final radius = BorderRadius.circular(look.cornerRadius);
    // The groups that stand apart bring their own cards.
    final isParted = look.style.cards != null;
    final card = isParted
        ? widget.rows
        : ClipRRect(
            borderRadius: radius,
            child: ColoredBox(color: palette.surface, child: widget.rows),
          );
    return AnimatedBuilder(
      animation: Listenable.merge([_$clock, _stage]),
      builder: (context, child) {
        final menu = _stage.menu;
        final anchor = _stage.anchor;
        final below = _stage.side == ChromeMenuSide.below;
        // The corner at the control: the end the menu lines up with.
        final atRight =
            (menu.right - anchor.right).abs() <=
            (menu.left - anchor.left).abs();
        final origin = Alignment(atRight ? 1 : -1, below ? -1 : 1);
        final frame = _$clock.frameOf(_motion);
        return Stack(
          children: [
            if (look.dim > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Color.fromRGBO(
                      0,
                      0,
                      0,
                      look.dim * frame.opacity.clamp(0.0, 1.0),
                    ),
                  ),
                ),
              ),
            Positioned.fromRect(
              rect: menu,
              child: AppearFrameView(
                frame: frame,
                origin: origin,
                borderRadius: radius,
                revealColor: isParted ? null : palette.surface,
                shadows: isParted ? const [] : look.shadowsOf(palette),
                child: child!,
              ),
            ),
          ],
        );
      },
      child: card,
    );
  }
}
