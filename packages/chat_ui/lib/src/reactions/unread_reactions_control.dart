import 'dart:async';

import 'package:chat_ui/src/reactions/reaction_menu_look.dart';
import 'package:chat_ui/src/reactions/unread_reactions_controller.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The control of a chat's **unread reactions**, a glass circle with a heart
/// and the count: a press goes to the next one, a long press or a secondary
/// click opens a menu that reads them all.
///
/// It draws one slot of the host's side controls: a box of [extent] by
/// [frameHeight], the circle of [glassExtent] at the bottom and the count over
/// its top edge. The host shows it while the count is above 0 and moves it
/// (`UnreadReactionsState.data.count`); on its way out it keeps still and
/// takes no press.
class UnreadReactionsControl extends StatelessWidget {
  /// The control of [controller]'s chat.
  const UnreadReactionsControl({
    required this.controller,
    this.badgeColor,
    this.badgeTextColor,
    this.iconColor,
    super.key,
  });

  /// The chat's.
  final UnreadReactionsController controller;

  /// The count's pill; the accent colour by default.
  final Color? badgeColor;

  /// The count's digits; the accent's own text colour by default.
  final Color? badgeTextColor;

  /// The heart; the idle icon colour by default.
  final Color? iconColor;

  /// The circle's diameter.
  static const double glassExtent = 44;

  /// The side of the box that takes the press.
  static const double extent = 56;

  /// The room over that box the count stands in.
  static const double countBand = 8;

  /// The slot's height.
  static const double frameHeight = extent + countBand;

  static const double _countHeight = 23;
  static const double _iconSize = 24;
  static const ChromeInkBounce _press = ChromeInkBounce(
    factor: 0.87,
    pressDuration: Duration(milliseconds: 80),
    pressCurve: Curves.linear,
    releaseDuration: Duration(milliseconds: 350),
  );

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.of(context).reaction;
    return ChromeMenuAnchor(
      look: ReactionMenuLook.of(
        context,
        ChromeMenuStyle.standard.copyWith(minWidth: 200),
      ),
      placement: const ChromeMenuPlacement(side: ChromeMenuSide.above),
      // The finger that held the control lets go beside the entry.
      pinsOnLift: true,
      entries: () => [
        ChromeMenuEntry.action(
          id: 'readAllReactions',
          label: strings.readAll,
          icon: const ChromeIcon(ChromeIconId.markRead),
          onSelected: controller.readAll,
        ),
      ],
      child: ValueListenableBuilder(
        valueListenable: controller.select((state) => state.data.count),
        builder: (context, count, _) => _button(context, strings, count),
      ),
    );
  }

  Widget _button(BuildContext context, ReactionStrings strings, int count) {
    final palette = ChromeThemeScope.paletteOf(context);
    void open() => unawaited(ChromeMenuAnchor.of(context).open());
    final button = SizedBox(
      width: extent,
      height: extent,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: GlassSurface(
              material: GlassMaterial.button,
              cornerRadius: glassExtent / 2,
              child: SizedBox.square(
                dimension: glassExtent,
                child: Center(
                  child: ChromeIcon(
                    ChromeIconId.nextReaction,
                    size: _iconSize,
                    color: iconColor ?? palette.iconIdle,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 2.5 - countBand,
            height: _countHeight,
            child: ChromeCounterBadge(
              count: count,
              fill: badgeColor ?? palette.accent,
              textStyle: ChromeTypography.of(context).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: badgeTextColor ?? palette.onAccent,
              ),
              height: _countHeight,
              padding: 5.5,
              minTextWidth: 12,
              motion: ChromeCounterMotion.sideControl,
              anchor: ChromeCounterAnchor.center,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: countBand),
      child: Semantics(
        container: true,
        button: true,
        enabled: count > 0,
        label: count > 0 ? strings.unread(count) : null,
        onLongPress: count > 0 ? open : null,
        child: IgnorePointer(
          ignoring: count == 0,
          child: GestureDetector(
            excludeFromSemantics: true,
            onSecondaryTap: open,
            child: ChromeMenuTrigger(
              child: ChromeInk(
                color: ChromeButtonInks.pressOf(palette),
                hoverColor: ChromeButtonInks.hoverOf(palette),
                circleRadius: glassExtent / 2,
                scale: _press,
                onTap: controller.next,
                child: button,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
