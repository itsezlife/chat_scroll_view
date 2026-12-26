import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaPlayMorph;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// How the full player looks and moves: every size, motion and part of it a
/// value. Its colours are `FullPlayerTokens` (and `PlayerBarTokens` for the
/// speed button), its words `FullPlayerStrings` and `PlayerControlStrings`;
/// which controls there are is its `FullPlayerPolicy`.
///
/// | Preset | Track | The row under the line | List |
/// | --- | --- | --- | --- |
/// | [android] | the cover at the end | repeat and order in one menu, previous, play, next, actions | from edge to edge, with a bar and a search at the top |
/// | [ios] | the cover at the start, the action at the end | order, previous, play, next, repeat | a block on a sheet that floats |
/// | [desktop] | that of [android] | that of [android] | dense, in the panel |
@immutable
final class FullPlayerStyle extends Equatable {
  /// A style of the given parts.
  const FullPlayerStyle({
    required this.controls,
    required this.menu,
    this.sheet = const FullPlayerSheetSpec(),
    this.panel = const FullPlayerPanelSpec(),
    this.row = const FullPlayerRowSpec(),
    this.nothing = const FullPlayerNothingSpec(),
    this.modeMenu,
    this.speedMenu,
    this.hint = const PlayerBarHintSpec(),
  });

  /// The preset of [platform]; the web, which has no full player, gets that of
  /// the desktop.
  factory FullPlayerStyle.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop || SoundPlatform.web => desktop,
  };

  static const PlayerBarMenuSpec _menuUp = PlayerBarMenuSpec(
    look: ChromeMenuLook.classic(
      dim: 0.2,
      pinsOnLift: true,
      placement: ChromeMenuPlacement(
        side: ChromeMenuSide.above,
        offset: 8,
        inset: 4,
      ),
    ),
  );

  static const FullPlayerControlsSpec _androidControls = FullPlayerControlsSpec(
    head: FullPlayerHeadSpec(textSwitch: PlayerBarTextSwitch()),
    transport: FullPlayerTransportSpec(
      buttons: [
        FullPlayerButtonSpec(FullPlayerPart.modes, glyph: 21.5, ink: 18),
        FullPlayerButtonSpec(FullPlayerPart.previous),
        FullPlayerButtonSpec(FullPlayerPart.toggle, ink: 24),
        FullPlayerButtonSpec(FullPlayerPart.next),
        FullPlayerButtonSpec(FullPlayerPart.actions, glyph: 21, ink: 18),
      ],
    ),
    toggle: PlayerBarToggleSpec(size: Size(64, 64), ring: 40),
  );

  /// Android.
  static const FullPlayerStyle android = FullPlayerStyle(
    controls: _androidControls,
    menu: _menuUp,
    // The page does not go dark behind it.
    modeMenu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        style: ChromeMenuStyle(gapHeight: 4),
        pinsOnLift: true,
        placement: ChromeMenuPlacement(
          side: ChromeMenuSide.above,
          covers: true,
          align: ChromeMenuAlign.start,
          offset: 3,
          inset: 4,
        ),
      ),
    ),
    speedMenu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        style: ChromeMenuStyle(gapHeight: 6.5, cards: ChromeMenuCards()),
        dim: 0.15,
        pinsOnLift: true,
        placement: ChromeMenuPlacement(side: ChromeMenuSide.above),
      ),
      hasSliderLabel: false,
      stops: [],
    ),
  );

  /// iOS.
  static const FullPlayerStyle ios = FullPlayerStyle(
    sheet: FullPlayerSheetSpec(
      rest: FullPlayerRest$ByRows(3.5),
      header: null,
      headGap: 38,
      radius: 38,
      float: 6,
      handle: Size(36, 6),
      handleTop: 5,
      opening: ChromeSheetOpening.slide(
        open: Duration(milliseconds: 300),
        close: Duration(milliseconds: 300),
        openCurve: Cubic(0.23, 1, 0.32, 1),
        closeCurve: Cubic(0.23, 1, 0.32, 1),
      ),
      cover: FullPlayerCoverSpec(
        inset: 16,
        most: 360,
        radius: 4,
        flies: true,
        motion: MotionSpec(
          Duration(milliseconds: 400),
          Cubic(0.23, 1, 0.32, 1),
        ),
      ),
    ),
    controls: FullPlayerControlsSpec(
      height: 198,
      head: FullPlayerHeadSpec(
        cover: 46,
        coverTop: 18,
        coverInset: 16,
        coverRadius: 10,
        coverAtEnd: false,
        hasEmptyCover: true,
        start: 73,
        end: 52,
        endBesideCover: 52,
        titleTop: 21,
        titleHeight: 21,
        secondTop: 45,
        secondHeight: 18,
        secondSize: 15,
        coverSwitch: null,
      ),
      line: FullPlayerLineSpec(
        top: 71,
        room: 18,
        middle: 13,
        inset: 25,
        reach: 0,
        height: 7,
        radius: 3.5,
        knob: 0,
        knobHeld: 0,
        halo: 0,
        tone: FullPlayerTone.strong,
      ),
      time: FullPlayerTimeSpec(
        inset: 25,
        elapsedTop: 98,
        totalTop: 98,
        weight: FontWeight.w500,
        countsDown: true,
        unknown: '',
        speed: PlayerBarPartSpec(
          part: PlayerBarPart.speed,
          width: 30,
          height: 30,
          ink: 15,
        ),
        speedTop: 89,
      ),
      speed: PlayerBarSpeedSpec(
        fontSize: 11,
        stroke: 1,
        height: 15,
        radius: 4,
        roll: null,
      ),
      transport: FullPlayerTransportSpec(
        top: 113,
        band: FullPlayerBand(inset: 76, most: 320),
        buttons: [
          FullPlayerButtonSpec(FullPlayerPart.order, size: 64),
          FullPlayerButtonSpec(FullPlayerPart.previous, size: 64, glyph: 36),
          FullPlayerButtonSpec(FullPlayerPart.toggle, size: 64, ink: 30),
          FullPlayerButtonSpec(FullPlayerPart.next, size: 64, glyph: 36),
          FullPlayerButtonSpec(FullPlayerPart.repeat, size: 64),
        ],
      ),
      toggle: PlayerBarToggleSpec(
        morph: MediaPlayMorph(duration: Duration(milliseconds: 350)),
        size: Size(76, 76),
        ring: 56,
      ),
      action: FullPlayerCornerSpec(
        button: FullPlayerButtonSpec(FullPlayerPart.actions, size: 42, ink: 20),
        top: 21,
        end: 8,
      ),
      shadow: 30,
      hasDivider: false,
    ),
    row: FullPlayerRowSpec(
      extent: 62,
      cover: 40,
      coverRadius: 6,
      glyph: FullPlayerRowGlyph.playing,
      toggle: PlayerBarToggleSpec(size: Size(32, 32), ring: 28),
      start: 65,
      titleTop: 11,
      titleSize: 16,
      secondTop: 32,
      secondSize: 14,
      more: 0,
      dividerStart: 65,
      inset: 16,
      blockRadius: 26,
      endExtent: 62,
    ),
    menu: _menuUp,
    speedMenu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        pinsOnLift: true,
        placement: ChromeMenuPlacement(side: ChromeMenuSide.above),
      ),
      hasNames: false,
      hasIcons: false,
      mark: PlayerBarMenuMark.check,
      stops: [0.5, 1, 1.5, 2],
    ),
  );

  /// The desktop.
  static const FullPlayerStyle desktop = FullPlayerStyle(
    controls: _androidControls,
    row: FullPlayerRowSpec(
      extent: 49,
      cover: 36,
      coverInset: 17,
      coverRadius: 18,
      toggle: PlayerBarToggleSpec(
        morph: MediaPlayMorph(duration: Duration(milliseconds: 200)),
        size: Size(30, 30),
        ring: 30,
      ),
      start: 67,
      titleTop: 7,
      titleSize: 13,
      secondTop: 26,
      more: 0,
      end: 10,
      dividerStart: null,
      endExtent: 49,
    ),
    menu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        cornerRadius: 8,
        placement: ChromeMenuPlacement(),
        style: ChromeMenuStyle(
          rowHeight: 38,
          rowInset: 13,
          labelInset: 49,
          fontSize: 14,
          minWidth: 160,
        ),
      ),
    ),
  );

  /// The sheet.
  final FullPlayerSheetSpec sheet;

  /// The panel.
  final FullPlayerPanelSpec panel;

  /// The block of controls on the sheet.
  final FullPlayerControlsSpec controls;

  /// The rows of the list.
  final FullPlayerRowSpec row;

  /// What stands in it when a search finds nothing.
  final FullPlayerNothingSpec nothing;

  /// The menu of what can be done with a track.
  final PlayerBarMenuSpec menu;

  /// The menus of repeat and of the order; null for one like [menu].
  final PlayerBarMenuSpec? modeMenu;

  /// The speed menu; null for one like [menu].
  final PlayerBarMenuSpec? speedMenu;

  /// The hint under the speed button.
  final PlayerBarHintSpec hint;

  /// A copy with the given parts replaced.
  FullPlayerStyle copyWith({
    FullPlayerSheetSpec? sheet,
    FullPlayerPanelSpec? panel,
    FullPlayerControlsSpec? controls,
    FullPlayerRowSpec? row,
    FullPlayerNothingSpec? nothing,
    PlayerBarMenuSpec? menu,
    PlayerBarMenuSpec? Function()? modeMenu,
    PlayerBarMenuSpec? Function()? speedMenu,
    PlayerBarHintSpec? hint,
  }) => FullPlayerStyle(
    sheet: sheet ?? this.sheet,
    panel: panel ?? this.panel,
    controls: controls ?? this.controls,
    row: row ?? this.row,
    nothing: nothing ?? this.nothing,
    menu: menu ?? this.menu,
    modeMenu: modeMenu == null ? this.modeMenu : modeMenu(),
    speedMenu: speedMenu == null ? this.speedMenu : speedMenu(),
    hint: hint ?? this.hint,
  );

  @override
  List<Object?> get props => [
    sheet,
    panel,
    controls,
    row,
    nothing,
    menu,
    modeMenu,
    speedMenu,
    hint,
  ];
}
