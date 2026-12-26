import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How a row of a header panel stack is drawn at one moment of its enter or
/// leave.
@immutable
final class HeaderPanelFrame {
  /// A frame; every part at rest unless given.
  const HeaderPanelFrame({
    this.opacity = 1,
    this.scale = 1,
    this.revealed = 1,
    this.rise = 0,
  });

  /// A row in place.
  static const HeaderPanelFrame rest = HeaderPanelFrame();

  /// The row's opacity, 0 to 1.
  final double opacity;

  /// The row's scale about its centre.
  final double scale;

  /// The share of the row's height that shows, from its top.
  final double revealed;

  /// How far above its place the row stands, a share of its height.
  final double rise;

  /// This frame with the row's whole height showing: a row that stands in
  /// another's place takes a height that is there already.
  HeaderPanelFrame get inPlace =>
      HeaderPanelFrame(opacity: opacity, scale: scale);

  @override
  bool operator ==(Object other) =>
      other is HeaderPanelFrame &&
      other.opacity == opacity &&
      other.scale == scale &&
      other.revealed == revealed &&
      other.rise == rise;

  @override
  int get hashCode => Object.hash(opacity, scale, revealed, rise);

  @override
  String toString() =>
      'HeaderPanelFrame(opacity: $opacity, scale: $scale, '
      'revealed: $revealed, rise: $rise)';
}

/// The motion of a header panel stack: one clock moves everything a change
/// touches (the rows that enter and leave, the rows that make way, the
/// stack's height), and [frameOf] draws a row by how much of it is there.
///
/// | Preset | Clock | A row comes by |
/// | --- | --- | --- |
/// | [android] | 420 ms, decelerating sharply | a fade and a scale from 0.95 |
/// | [iOS] | 400 ms, cubic (0.38, 0.7, 0.125, 1) | a fade as its height opens |
/// | [desktop] | 150 ms, linear | its height opening, no fade |
/// | [web] | 250 ms, cubic (0.4, 0, 0.2, 1) | a slide down from above its place |
@immutable
final class HeaderPanelMotion {
  /// A motion running [change] and drawing its rows with [frameOf].
  const HeaderPanelMotion({required this.change, required this.frameOf});

  /// The motion of [platform]'s family; [web] is the browser on any platform.
  factory HeaderPanelMotion.forPlatform(
    TargetPlatform platform, {
    bool web = kIsWeb,
  }) => web
      ? HeaderPanelMotion.web
      : switch (platform) {
          TargetPlatform.android ||
          TargetPlatform.fuchsia => HeaderPanelMotion.android,
          TargetPlatform.iOS => HeaderPanelMotion.iOS,
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => HeaderPanelMotion.desktop,
        };

  /// A fade and a small scale.
  static const HeaderPanelMotion android = HeaderPanelMotion(
    change: MotionSpec(Duration(milliseconds: 420), Curves.easeOutQuint),
    frameOf: fadeAndScale,
  );

  /// A fade as the row's height opens.
  static const HeaderPanelMotion iOS = HeaderPanelMotion(
    change: MotionSpec(Duration(milliseconds: 400), Cubic(0.38, 0.7, 0.125, 1)),
    frameOf: fadeAndOpen,
  );

  /// The row's height opening.
  static const HeaderPanelMotion desktop = HeaderPanelMotion(
    change: MotionSpec(Duration(milliseconds: 150), Curves.linear),
    frameOf: open,
  );

  /// A slide from above the row's place.
  static const HeaderPanelMotion web = HeaderPanelMotion(
    change: MotionSpec(Duration(milliseconds: 250), Cubic(0.4, 0, 0.2, 1)),
    frameOf: slide,
  );

  /// How long the 'finish, then leave' of a row takes, for a row that plays
  /// something of its own before it goes: 200 ms
  /// (`HeaderPanelRow.leaveHold`).
  static const Duration leaveHold = Duration(milliseconds: 200);

  /// The clock of one change; a change during another starts it over from
  /// where everything is.
  final MotionSpec change;

  /// The row's frame when [shown] of it is there, 0 to 1 and eased already.
  final HeaderPanelFrame Function(double shown) frameOf;

  /// [frameOf] of [android].
  static HeaderPanelFrame fadeAndScale(double shown) =>
      HeaderPanelFrame(opacity: shown, scale: lerpDouble(0.95, 1, shown)!);

  /// [frameOf] of [iOS].
  static HeaderPanelFrame fadeAndOpen(double shown) =>
      HeaderPanelFrame(opacity: shown, revealed: shown);

  /// [frameOf] of [desktop].
  static HeaderPanelFrame open(double shown) =>
      HeaderPanelFrame(revealed: shown);

  /// [frameOf] of [web].
  static HeaderPanelFrame slide(double shown) =>
      HeaderPanelFrame(rise: 1 - shown);

  @override
  bool operator ==(Object other) =>
      other is HeaderPanelMotion &&
      other.change == change &&
      other.frameOf == frameOf;

  @override
  int get hashCode => Object.hash(change, frameOf);
}
