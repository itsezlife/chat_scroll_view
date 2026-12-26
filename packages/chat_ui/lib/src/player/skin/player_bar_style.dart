import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaPlayMorph;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// How the player bar's row looks and moves: every size, motion and part of it
/// a value. Its colours are `PlayerBarTokens`, its words `PlayerStrings` and
/// `PlayerControlStrings`; which controls there are is the bar's
/// `PlayerBarPolicy`.
///
/// | Preset | Row | From the start | Text | From the end |
/// | --- | --- | --- | --- | --- |
/// | [android] | 36 | play | one line | close, speed |
/// | [ios] | 40 | play | two lines in the middle | close, speed |
/// | [desktop] | 36 | previous, play, next | one line, the time after it | close, speed, repeat, order, volume |
/// | [web] | 48 | previous, play, next | two lines | close, repeat, speed, volume |
@immutable
final class PlayerBarStyle extends Equatable {
  /// A style of the given parts.
  const PlayerBarStyle({
    required this.extent,
    required this.leading,
    required this.trailing,
    required this.menu,
    this.orderMenu,
    this.startInset = 0,
    this.text = const PlayerBarTextSpec(),
    this.textSwitch,
    this.toggle = const PlayerBarToggleSpec(),
    this.speed = const PlayerBarSpeedSpec(),
    this.line = const PlayerBarLineSpec(),
    this.swipe = const PlayerBarSwipeSpec(),
    this.hint = const PlayerBarHintSpec(),
    this.volume = const PlayerBarVolumeSpec(),
    this.collapse,
    this.showsCompact = true,
    this.leaveHold = Duration.zero,
    this.tapGuard = const Duration(milliseconds: 500),
  });

  /// The preset of [platform].
  factory PlayerBarStyle.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// Android.
  static const PlayerBarStyle android = PlayerBarStyle(
    extent: 36,
    leading: [
      PlayerBarPartSpec(
        part: PlayerBarPart.toggle,
        width: 36,
        height: 36,
        gap: 3,
        textGap: -2,
      ),
    ],
    trailing: [
      PlayerBarPartSpec(
        part: PlayerBarPart.close,
        width: 36,
        height: 36,
        gap: 4,
        textGap: -4,
        glyph: 18,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.speed,
        width: 36,
        height: 36,
        gap: -4,
        textGap: 8,
      ),
    ],
    textSwitch: PlayerBarTextSwitch(),
    // The morph's square of 44 at 1.45 and 1.5 times 16 of 28.
    toggle: PlayerBarToggleSpec(size: Size(36.457, 37.714)),
    menu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        style: ChromeMenuStyle(gapHeight: 6.5, cards: ChromeMenuCards()),
        dim: 0.3,
        pinsOnLift: true,
        placement: ChromeMenuPlacement(offset: 2),
      ),
      hasSliderLabel: false,
      stops: [],
    ),
    hint: PlayerBarHintSpec(gap: -6),
    leaveHold: HeaderPanelMotion.leaveHold,
  );

  /// iOS.
  static const PlayerBarStyle ios = PlayerBarStyle(
    extent: 40,
    leading: [
      PlayerBarPartSpec(
        part: PlayerBarPart.toggle,
        width: 40,
        height: 40,
        textGap: 17,
        ink: 18,
      ),
    ],
    trailing: [
      PlayerBarPartSpec(
        part: PlayerBarPart.close,
        width: 44,
        height: 40,
        textGap: 13,
        glyph: 20.5,
        ink: 18,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.speed,
        width: 30,
        height: 40,
        gap: -5,
        drop: -1,
        textGap: 40,
        ink: 15,
      ),
    ],
    text: PlayerBarTextSpec(
      titleSize: 12,
      secondSize: 10,
      lineGap: 1.5,
      drop: -1,
      isCentred: true,
      isStrong: true,
      edgeFade: 12,
    ),
    toggle: PlayerBarToggleSpec(
      morph: MediaPlayMorph(duration: Duration(milliseconds: 350)),
      size: Size(40, 40),
    ),
    speed: PlayerBarSpeedSpec(
      fontSize: 11,
      suffix: 'X',
      stroke: 1,
      height: 15,
      radius: 4,
      roll: null,
    ),
    menu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        pinsOnLift: true,
        placement: ChromeMenuPlacement(),
      ),
      hasNames: false,
      hasIcons: false,
      mark: PlayerBarMenuMark.check,
      stops: [0.5, 1, 1.5, 2],
    ),
  );

  /// The desktop.
  static const PlayerBarStyle desktop = PlayerBarStyle(
    extent: 36,
    startInset: 8,
    leading: [
      PlayerBarPartSpec(
        part: PlayerBarPart.previous,
        width: 24,
        height: 30,
        gap: 1,
        drop: -1,
        glyph: 16,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.toggle,
        width: 24,
        height: 30,
        gap: 1,
        drop: -1,
        textGap: 8,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.next,
        width: 24,
        height: 30,
        gap: 1,
        drop: -1,
        textGap: 8,
        glyph: 16,
        ink: 12,
      ),
    ],
    trailing: [
      PlayerBarPartSpec(
        part: PlayerBarPart.close,
        width: 39,
        height: 30,
        drop: -1,
        textGap: 8,
        glyph: 16,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.speed,
        width: 30,
        height: 30,
        drop: -1,
        textGap: 8,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.repeat,
        width: 30,
        height: 30,
        drop: -1,
        textGap: 8,
        glyph: 18,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.order,
        width: 30,
        height: 30,
        drop: -1,
        textGap: 8,
        glyph: 18,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.volume,
        width: 34,
        height: 30,
        drop: -1,
        textGap: 8,
        glyph: 18,
        ink: 12,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.time,
        width: 0,
        height: 30,
        gap: 4,
        drop: -1,
        textGap: 8,
      ),
    ],
    text: PlayerBarTextSpec(
      titleSize: 13,
      strongWeight: FontWeight.w600,
      drop: -1,
      isStrong: true,
      fillsRow: false,
    ),
    toggle: PlayerBarToggleSpec(
      morph: MediaPlayMorph(duration: Duration(milliseconds: 200)),
      size: Size(36, 36),
      ring: 20,
    ),
    speed: PlayerBarSpeedSpec(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      suffix: 'X',
      stroke: 0,
      roll: null,
    ),
    line: PlayerBarLineSpec(
      radius: 0,
      overhang: 0,
      heightOver: 6,
      hitHeight: 6,
      hasTrack: true,
    ),
    menu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(
        cornerRadius: 8,
        placement: ChromeMenuPlacement(),
        style: ChromeMenuStyle(
          rowHeight: 34,
          rowInset: 14,
          labelInset: 34,
          iconSize: 20,
          fontSize: 13,
          minWidth: 160,
        ),
      ),
      mark: PlayerBarMenuMark.check,
    ),
    orderMenu: PlayerBarMenuSpec(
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
    collapse: PlayerBarCollapse(
      below: 460,
      parts: {
        PlayerBarPart.volume,
        PlayerBarPart.order,
        PlayerBarPart.repeat,
        PlayerBarPart.speed,
        PlayerBarPart.time,
      },
    ),
  );

  /// The web. Its volume opens upright under the button; there is no bar in a
  /// window as narrow as a phone.
  static const PlayerBarStyle web = PlayerBarStyle(
    extent: 48,
    leading: [
      PlayerBarPartSpec(
        part: PlayerBarPart.previous,
        width: 40,
        height: 40,
        gap: 4,
        glyph: 22,
        ink: 20,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.toggle,
        width: 40,
        height: 40,
        textGap: 4,
        ink: 20,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.next,
        width: 40,
        height: 40,
        textGap: 4,
        glyph: 22,
        ink: 20,
      ),
    ],
    trailing: [
      PlayerBarPartSpec(
        part: PlayerBarPart.close,
        width: 40,
        height: 40,
        gap: 4,
        textGap: 8,
        ink: 20,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.repeat,
        width: 40,
        height: 40,
        textGap: 8,
        ink: 20,
        hasPlate: true,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.speed,
        width: 40,
        height: 40,
        textGap: 8,
        ink: 20,
        hasPlate: true,
      ),
      PlayerBarPartSpec(
        part: PlayerBarPart.volume,
        width: 40,
        height: 40,
        textGap: 8,
        ink: 20,
      ),
    ],
    text: PlayerBarTextSpec(
      titleSize: 14,
      titleWeight: FontWeight.w500,
      secondSize: 14,
      lineGap: 0,
      plate: EdgeInsetsDirectional.fromSTEB(8, 4, 4, 4),
      plateRadius: 8,
      isStrong: true,
      fillsRow: false,
    ),
    speed: PlayerBarSpeedSpec(suffix: 'x', roll: null),
    line: PlayerBarLineSpec(
      radius: 0,
      overhang: 0,
      hitHeight: 8,
      hasTrack: true,
    ),
    menu: PlayerBarMenuSpec(
      look: ChromeMenuLook.classic(placement: ChromeMenuPlacement()),
      hasNames: false,
      hasIcons: false,
      mark: PlayerBarMenuMark.check,
    ),
    showsCompact: false,
  );

  /// How tall the row is.
  final double extent;

  /// The parts before the text, from the row's start inwards. One the bar does not
  /// have now takes no room.
  final List<PlayerBarPartSpec> leading;

  /// The parts after the text, from the row's end inwards.
  final List<PlayerBarPartSpec> trailing;

  /// The speed menu.
  final PlayerBarMenuSpec menu;

  /// The menu of the orders; null for one like [menu].
  final PlayerBarMenuSpec? orderMenu;

  /// From the row's start to its first part, whichever that is.
  final double startInset;

  /// The lines of text.
  final PlayerBarTextSpec text;

  /// How one title gives way to the next; null for at once.
  final PlayerBarTextSwitch? textSwitch;

  /// The glyph of play and pause.
  final PlayerBarToggleSpec toggle;

  /// The speed on its button.
  final PlayerBarSpeedSpec speed;

  /// The line that tells how far the item is.
  final PlayerBarLineSpec line;

  /// The swipe to a neighbour, where the policy has it.
  final PlayerBarSwipeSpec swipe;

  /// The hint under the speed button, where the policy has it.
  final PlayerBarHintSpec hint;

  /// The volume, where the policy has it.
  final PlayerBarVolumeSpec volume;

  /// What a narrow row hides; null for nothing.
  final PlayerBarCollapse? collapse;

  /// Whether there is a bar in a window as narrow as a phone.
  final bool showsCompact;

  /// How long the row stays once nothing plays, before it leaves its stack.
  final Duration leaveHold;

  /// How long after a press on the text another one does nothing.
  final Duration tapGuard;

  /// Whether there is a bar in a window of [width].
  bool showsAt(ChromeWidthClass width) => showsCompact || !width.isCompact;

  /// This style with [spec] in place of the part it is of.
  PlayerBarStyle withPart(PlayerBarPartSpec spec) {
    List<PlayerBarPartSpec> swapped(List<PlayerBarPartSpec> parts) => [
      for (final part in parts) part.part == spec.part ? spec : part,
    ];
    return copyWith(leading: swapped(leading), trailing: swapped(trailing));
  }

  /// A copy with the given parts replaced.
  PlayerBarStyle copyWith({
    double? extent,
    List<PlayerBarPartSpec>? leading,
    List<PlayerBarPartSpec>? trailing,
    PlayerBarMenuSpec? menu,
    PlayerBarMenuSpec? Function()? orderMenu,
    double? startInset,
    PlayerBarTextSpec? text,
    PlayerBarTextSwitch? Function()? textSwitch,
    PlayerBarToggleSpec? toggle,
    PlayerBarSpeedSpec? speed,
    PlayerBarLineSpec? line,
    PlayerBarSwipeSpec? swipe,
    PlayerBarHintSpec? hint,
    PlayerBarVolumeSpec? volume,
    PlayerBarCollapse? Function()? collapse,
    bool? showsCompact,
    Duration? leaveHold,
    Duration? tapGuard,
  }) => PlayerBarStyle(
    extent: extent ?? this.extent,
    leading: leading ?? this.leading,
    trailing: trailing ?? this.trailing,
    menu: menu ?? this.menu,
    orderMenu: orderMenu == null ? this.orderMenu : orderMenu(),
    startInset: startInset ?? this.startInset,
    text: text ?? this.text,
    textSwitch: textSwitch == null ? this.textSwitch : textSwitch(),
    toggle: toggle ?? this.toggle,
    speed: speed ?? this.speed,
    line: line ?? this.line,
    swipe: swipe ?? this.swipe,
    hint: hint ?? this.hint,
    volume: volume ?? this.volume,
    collapse: collapse == null ? this.collapse : collapse(),
    showsCompact: showsCompact ?? this.showsCompact,
    leaveHold: leaveHold ?? this.leaveHold,
    tapGuard: tapGuard ?? this.tapGuard,
  );

  @override
  List<Object?> get props => [
    extent,
    leading,
    trailing,
    menu,
    orderMenu,
    startInset,
    text,
    textSwitch,
    toggle,
    speed,
    line,
    swipe,
    hint,
    volume,
    collapse,
    showsCompact,
    leaveHold,
    tapGuard,
  ];
}
