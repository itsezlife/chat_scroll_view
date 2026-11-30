import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:panel_presentation/src/policy/panel_os_family.dart';
import 'package:panel_presentation/src/policy/panel_window.dart';

/// The content height the keyboard-replacement panel opens at when no
/// keyboard height is known: a keyboard never raised in this orientation,
/// a hardware keyboard, a reading refused as too tall for the window.
///
/// A remembered keyboard height, or a keyboard up beneath the panel, always
/// wins over it; this is only the first guess. Its variants differ in what
/// they guess from:
///
/// * [KeyboardFallbackHeight$WindowClass]: a chosen height for each window
///   class, read from the window's shorter side so a turned phone keeps its
///   phone height. The default on every family but iOS.
/// * [KeyboardFallbackHeight$IOS]: the standard height of the iOS keyboard
///   (keys plus suggestion bar) on the device the window fills, in its
///   orientation. iOS reports no keyboard height before a keyboard has risen,
///   and none at all with a hardware keyboard, so a panel the height of the
///   one the user would have seen is the closest guess.
/// * [KeyboardFallbackHeight$Platform]: one of the two by the family this
///   app runs on ([PanelOsFamily.current]). The tuning's default.
@immutable
sealed class KeyboardFallbackHeight {
  const KeyboardFallbackHeight();

  /// A height for each window class of the window's shorter side.
  const factory KeyboardFallbackHeight.windowClass({
    double compact,
    double medium,
    double expanded,
  }) = KeyboardFallbackHeight$WindowClass;

  /// The standard iOS keyboard height of the device the window fills.
  const factory KeyboardFallbackHeight.iOS() = KeyboardFallbackHeight$IOS;

  /// The default for the family this app runs on, resolved at each call.
  const factory KeyboardFallbackHeight.platform() =
      KeyboardFallbackHeight$Platform;

  /// The default for [family]: the standard keyboard height on iOS, the
  /// window class elsewhere.
  factory KeyboardFallbackHeight.forFamily(PanelOsFamily family) =>
      switch (family) {
        PanelOsFamily.iOS => const KeyboardFallbackHeight.iOS(),
        PanelOsFamily.android ||
        PanelOsFamily.macOS ||
        PanelOsFamily.windows ||
        PanelOsFamily.linux ||
        PanelOsFamily.fuchsia ||
        PanelOsFamily.web => const KeyboardFallbackHeight.windowClass(),
      };

  /// The panel's content height (without the bottom safe area) in [window],
  /// whose bottom safe area is [safeBottom].
  double contentHeight(PanelWindow window, {required double safeBottom});
}

/// A chosen content height for each window class, the class read from the
/// window's shorter side.
///
/// The window class proper is read from the width, which classes a phone
/// turned to landscape (956 wide, 440 tall) as expanded: its panel would
/// take a tablet's height in a window less than half as tall. The shorter
/// side is the same in both orientations, so a phone keeps its phone height
/// when turned. A remembered keyboard height is still kept per orientation.
final class KeyboardFallbackHeight$WindowClass extends KeyboardFallbackHeight {
  /// Heights for a compact, a medium and an expanded shorter side.
  const KeyboardFallbackHeight$WindowClass({
    this.compact = 200,
    this.medium = 260,
    this.expanded = 320,
  });

  /// The content height when the shorter side is compact (a phone).
  final double compact;

  /// The content height when the shorter side is medium.
  final double medium;

  /// The content height when the shorter side is expanded.
  final double expanded;

  @override
  double contentHeight(PanelWindow window, {required double safeBottom}) =>
      switch (PanelWindowClass.fromWidth(
        math.min(window.width, window.height),
      )) {
        PanelWindowClass.compact => compact,
        PanelWindowClass.medium => medium,
        PanelWindowClass.expanded => expanded,
      };

  @override
  bool operator ==(Object other) =>
      other is KeyboardFallbackHeight$WindowClass &&
      other.compact == compact &&
      other.medium == medium &&
      other.expanded == expanded;

  @override
  int get hashCode => Object.hash(compact, medium, expanded);
}

/// The standard iOS keyboard height of the device the window fills, in the
/// window's orientation: the keys plus the suggestion bar, with the
/// home-indicator band in it, less the bottom safe area.
///
/// The device is found by the window's size, portrait-normalised, in a
/// table of the iPhone and iPad screen sizes; a window 20 points shorter
/// than a screen (an in-call bar) still finds it. A window with a bottom
/// safe area (a home indicator) passes over the sizes of devices without
/// one, except the 768 × 1024 iPad, and so the 744 × 1133 and the
/// 1024 × 1366 tablets resolve by whether they have the band. A window of
/// no known size (a split-screen iPad, a new device) takes a 216 keyboard
/// and a suggestion bar of 44 in portrait, 37 in landscape.
///
/// The heights are those of iOS 26, whose portrait keyboard is one point
/// shorter than earlier releases'. The table matches the window, not the
/// screen, so an iPad app in a split window falls to the unknown height.
final class KeyboardFallbackHeight$IOS extends KeyboardFallbackHeight {
  /// The standard iOS keyboard height.
  const KeyboardFallbackHeight$IOS();

  @override
  double contentHeight(PanelWindow window, {required double safeBottom}) {
    final landscape = window.width > window.height;
    final short = math.min(window.width, window.height);
    final long = math.max(window.width, window.height);
    final device = _$devices.firstWhere(
      (device) => device.matches(short, long, hasBand: safeBottom > 0),
      orElse: () => _$unknown,
    );
    final total = landscape
        ? device.keyboardLandscape + device.suggestionsLandscape
        : device.keyboardPortrait - 1 + device.suggestionsPortrait;
    return math.max(0, total - safeBottom);
  }

  @override
  bool operator ==(Object other) => other is KeyboardFallbackHeight$IOS;

  @override
  int get hashCode => (KeyboardFallbackHeight$IOS).hashCode;

  static const _$unknown = _IOSDevice(0, 0, 216, 216, 44, 37, band: true);

  /// Portrait size, keyboard (portrait, landscape), suggestion bar
  /// (portrait, landscape), and whether the device has a home-indicator
  /// band. Order matters: the first match wins, as two tablets share each
  /// of two sizes and differ by the band.
  static const _$devices = <_IOSDevice>[
    _IOSDevice(320, 480, 216, 162, 37, 37),
    _IOSDevice(320, 568, 216, 162, 37, 37),
    _IOSDevice(375, 667, 216, 163, 44, 37),
    _IOSDevice(414, 736, 226, 163, 45, 37),
    _IOSDevice(375, 812, 292, 172, 44, 37, band: true),
    _IOSDevice(414, 896, 302, 172, 44, 37, band: true),
    _IOSDevice(360, 780, 292, 172, 44, 37, band: true),
    _IOSDevice(390, 844, 292, 172, 44, 37, band: true),
    _IOSDevice(428, 926, 302, 172, 44, 37, band: true),
    _IOSDevice(393, 852, 292, 172, 44, 37, band: true),
    _IOSDevice(320, 693, 292, 172, 44, 37, band: true),
    _IOSDevice(430, 932, 302, 172, 44, 37, band: true),
    _IOSDevice(402, 874, 292, 172, 44, 37, band: true),
    _IOSDevice(440, 956, 302, 172, 44, 37, band: true),
    _IOSDevice(420, 912, 292, 172, 44, 37, band: true),
    _IOSDevice(768, 1024, 263, 348, 50, 50, anyBand: true),
    _IOSDevice(744, 1133, 328, 368, 50, 50),
    _IOSDevice(810, 1080, 263, 348, 50, 50),
    _IOSDevice(834, 1112, 263, 348, 50, 50),
    _IOSDevice(834, 1194, 283, 368, 50, 50, band: true),
    _IOSDevice(1024, 1366, 328, 421, 50, 50),
    _IOSDevice(1024, 1366, 348, 441, 50, 50, band: true),
  ];
}

/// The default for the family this app runs on: [KeyboardFallbackHeight.forFamily]
/// of [PanelOsFamily.current], read at each call so a test that overrides the
/// target platform sees its family.
final class KeyboardFallbackHeight$Platform extends KeyboardFallbackHeight {
  /// The current family's default.
  const KeyboardFallbackHeight$Platform();

  @override
  double contentHeight(PanelWindow window, {required double safeBottom}) =>
      KeyboardFallbackHeight.forFamily(
        PanelOsFamily.current,
      ).contentHeight(window, safeBottom: safeBottom);

  @override
  bool operator ==(Object other) => other is KeyboardFallbackHeight$Platform;

  @override
  int get hashCode => (KeyboardFallbackHeight$Platform).hashCode;
}

/// One row of the iOS table.
@immutable
final class _IOSDevice {
  const _IOSDevice(
    this.width,
    this.height,
    this.keyboardPortrait,
    this.keyboardLandscape,
    this.suggestionsPortrait,
    this.suggestionsLandscape, {
    this.band = false,
    this.anyBand = false,
  });

  final double width;
  final double height;
  final double keyboardPortrait;
  final double keyboardLandscape;
  final double suggestionsPortrait;
  final double suggestionsLandscape;

  /// Whether the device has a home-indicator band.
  final bool band;

  /// Whether a window with a band still matches a device listed without one.
  final bool anyBand;

  /// Whether a portrait-normalised window [short] × [long] fills this
  /// device, or this device less a 20-point in-call bar.
  bool matches(double short, double long, {required bool hasBand}) {
    if (hasBand && !band && !anyBand) return false;
    if (!_same(short, width)) return false;
    return _same(long, height) || _same(long + 20, height);
  }

  /// Logical sizes come from physical pixels over the pixel ratio, which can
  /// land a fraction off the point size.
  static bool _same(double a, double b) => (a - b).abs() < 0.5;
}
