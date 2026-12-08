import 'package:chrome_foundation/src/menu/chrome_menu.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_fit.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/menu/classic_menu_look.dart';
import 'package:chrome_foundation/src/menu/glass_menu_look.dart';
import 'package:chrome_foundation/src/motion/appear_motion.dart';
import 'package:chrome_foundation/src/motion/chrome_menu_timing.dart';
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:flutter/widgets.dart';

/// How a **chrome menu** looks and moves: the skin over the menu's one
/// gesture policy, fit and rows.
///
/// Two looks ship, the reference's two menu generations:
///
/// - [ChromeMenuLook.glass]: the glass menu of a control on glass, one glass
///   shape that grows out of the control and pours back into it.
/// - [ChromeMenuLook.classic]: the classic popup, a raised card that opens
///   from the corner at its control, with its motion picked per platform
///   family ([ClassicMenuMotion]).
///
/// A host draws its own by extending this class: the menu hands [buildMenu]
/// the stage (where the anchor and the menu are, whether it is closing) and
/// the rows it built, and the look tells the stage when its close is over.
abstract class ChromeMenuLook {
  /// A look.
  const ChromeMenuLook();

  /// The glass menu. See [GlassMenuLook].
  const factory ChromeMenuLook.glass({
    ChromeMenuStyle style,
    ChromeMenuPlacement placement,
    Widget? content,
    double? anchorRadius,
    bool anchorGlass,
    bool pinsOnLift,
  }) = GlassMenuLook;

  /// The classic popup. See [ClassicMenuLook].
  const factory ChromeMenuLook.classic({
    ChromeMenuStyle style,
    ChromeMenuPlacement placement,
    AppearMotion? motion,
    double cornerRadius,
    double dim,
    ChromePalette? palette,
    bool pinsOnLift,
  }) = ClassicMenuLook;

  /// What the rows measure.
  ChromeMenuStyle get style;

  /// Where the menu stands against its anchor unless a host says otherwise.
  ChromeMenuPlacement get placement;

  /// Whether a held press that opened the menu, lifted with no row under it,
  /// leaves the menu open (pins it) or closes it, unless the site says
  /// otherwise (`ChromeMenu.show`'s and `ChromeMenuAnchor`'s `pinsOnLift`).
  /// Lifted on a row, the press chooses it either way.
  bool get pinsOnLift;

  /// How a page of the menu opens and closes.
  MotionSpec get page => ChromeMenuTiming.page;

  /// How long the anchor settles after the menu has gone; zero for none.
  Duration get settleDuration => Duration.zero;

  /// The rows' colours from [palette].
  ChromeMenuColors colorsOf(ChromePalette palette);

  /// The menu over the screen: its surface at the stage's rectangle around
  /// [rows], its open and close, any dim; it calls [ChromeMenuStage.gone]
  /// once its close has played. It fills the overlay.
  Widget buildMenu(BuildContext context, ChromeMenuStage stage, Widget rows);

  /// The anchor's control as the menu's state has it: as is by default.
  Widget buildAnchor(
    BuildContext context,
    ChromeMenuAnchorView view,
    Widget child,
  ) => child;
}

/// What an anchor's control knows of its menu, for
/// [ChromeMenuLook.buildAnchor].
@immutable
final class ChromeMenuAnchorView {
  /// A view.
  const ChromeMenuAnchorView({
    required this.open,
    required this.closedFrom,
    required this.settle,
  });

  /// Whether the menu is up.
  final bool open;

  /// How far the menu had grown when its last close began.
  final double closedFrom;

  /// The settle after the last close, 0 to 1, or null when none is
  /// playing.
  final double? settle;
}
