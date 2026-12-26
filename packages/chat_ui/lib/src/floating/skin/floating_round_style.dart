import 'package:chat_ui/src/floating/skin/floating_media_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// The ring that tells how much of a floating round video has played: from
/// the top, clockwise.
@immutable
final class FloatingRoundRing {
  /// See the fields.
  const FloatingRoundRing({
    required this.color,
    this.inset = 1.5,
    this.width = 3,
    this.track,
    this.fullWhenUnknown = false,
  });

  /// Its colour.
  final Color color;

  /// From the circle's edge to the middle of the line.
  final double inset;

  /// How wide the line is.
  final double width;

  /// The colour of what has not played; null for none.
  final Color? track;

  /// Whether it is full, not empty, while the length is not known.
  final bool fullWhenUnknown;
}

/// How a floating round video looks and moves; its size and place are the
/// policy's.
///
/// | Value | [android] | [ios] | [desktop] |
/// | --- | --- | --- | --- |
/// | [ring] | 3 wide at the edge | 4 wide, 6 inside | 3 wide at the edge |
/// | [pictureOutset] | 1 | .5 | 0 |
/// | [shadows] | close, dark | soft | soft, light |
/// | [motion] | see `FloatingMediaMotion` | | |
@immutable
final class FloatingRoundStyle {
  /// A style of the given parts.
  const FloatingRoundStyle({
    required this.motion,
    required this.ring,
    this.shadows = const [],
    this.pictureOutset = 0,
    this.disc,
    this.discInset = 0,
    this.ink = const Color(0x1AFFFFFF),
    this.doubleTap = const Duration(milliseconds: 300),
    this.revealGuard = const Duration(milliseconds: 500),
  });

  /// The preset of [platform]; the web has no float, and gets the desktop's.
  factory FloatingRoundStyle.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop || SoundPlatform.web => desktop,
  };

  /// See the table.
  static const FloatingRoundStyle android = FloatingRoundStyle(
    motion: FloatingMediaMotion.android,
    ring: FloatingRoundRing(color: Color(0x9FFFFFFF)),
    shadows: [
      BoxShadow(
        color: Color(0x5F000000),
        offset: Offset(0, -1),
        blurRadius: 4,
        spreadRadius: -1,
      ),
    ],
    pictureOutset: 1,
    discInset: 1.5,
  );

  /// See the table.
  static const FloatingRoundStyle ios = FloatingRoundStyle(
    motion: FloatingMediaMotion.ios,
    ring: FloatingRoundRing(color: Color(0x99FFFFFF), inset: 6, width: 4),
    shadows: [
      BoxShadow(color: Color(0x40000000), offset: Offset(0, 1), blurRadius: 3),
    ],
    pictureOutset: .5,
    disc: Color(0xFFFFFFFF),
  );

  /// See the table.
  static const FloatingRoundStyle desktop = FloatingRoundStyle(
    motion: FloatingMediaMotion.desktop,
    ring: FloatingRoundRing(color: Color(0xB8FFFFFF), fullWhenUnknown: true),
    shadows: [
      BoxShadow(color: Color(0x18000000), blurRadius: 4, spreadRadius: 2),
    ],
  );

  /// How it moves.
  final FloatingMediaMotion motion;

  /// Its ring.
  final FloatingRoundRing ring;

  /// The shadows of its circle.
  final List<BoxShadow> shadows;

  /// How far the picture reaches past the circle that clips it.
  final double pictureOutset;

  /// The disc under the picture; null for the theme's surface.
  final Color? disc;

  /// How far inside the circle the disc ends.
  final double discInset;

  /// The colour of the press feedback.
  final Color ink;

  /// The longest time between the two taps of a double tap.
  final Duration doubleTap;

  /// For how long after a double tap no tap counts.
  final Duration revealGuard;

  /// This style with some parts replaced.
  FloatingRoundStyle copyWith({
    FloatingMediaMotion? motion,
    FloatingRoundRing? ring,
    List<BoxShadow>? shadows,
    double? pictureOutset,
    Color? disc,
    double? discInset,
    Color? ink,
    Duration? doubleTap,
    Duration? revealGuard,
  }) => FloatingRoundStyle(
    motion: motion ?? this.motion,
    ring: ring ?? this.ring,
    shadows: shadows ?? this.shadows,
    pictureOutset: pictureOutset ?? this.pictureOutset,
    disc: disc ?? this.disc,
    discInset: discInset ?? this.discInset,
    ink: ink ?? this.ink,
    doubleTap: doubleTap ?? this.doubleTap,
    revealGuard: revealGuard ?? this.revealGuard,
  );
}
