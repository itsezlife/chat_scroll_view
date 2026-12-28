import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// What the popup of who chose a chip's reaction measures, and what stands
/// behind it: on a phone the chat blurred, but for the chip, and the
/// reaction's picture, large and playing.
@immutable
final class ReactorsPopupStyle {
  /// A style; the defaults are the package's.
  const ReactorsPopupStyle({
    this.width = 240,
    this.cornerRadius = 12,
    this.chipGap = 8,
    this.startOffset = 20,
    this.screenMargin = 14,
    this.scrim = blurred,
    this.dimWithoutBlur = 0.2,
    this.pictureExtent = 140,
    this.pictureGap = 14,
    this.pictureCardGap = 7,
    this.pictureLead = 12,
    this.pictureMargin = 24,
    this.pictureMinExtent = 48,
  });

  static const Curve _quint = Cubic(0.23, 1, 0.32, 1);

  /// The chat blurred and toned, without a dim, in and out over 320 ms
  /// ease-out-quint. The popup takes the presses and the back itself.
  static const ChromeScrimPreset blurred = ChromeScrimPreset(
    name: 'reactors',
    still: ChromeScrimStill(
      toneDark: ChromeScrimTone(saturation: 0.04, brightness: -0.04),
      toneLight: ChromeScrimTone(saturation: 0.25, brightness: -0.07),
    ),
    dimDark: Color(0x00000000),
    dimLight: Color(0x00000000),
    dimFade: MotionSpec(Duration(milliseconds: 320), _quint),
    dimFadeOut: MotionSpec(Duration(milliseconds: 320), FlippedCurve(_quint)),
    closeOn: ChromeScrimCloseOn.up,
    closesOnBack: false,
  );

  /// The card's width. The list fills it, edge to edge.
  final double width;

  /// The card's corners.
  final double cornerRadius;

  /// Between the card and the chip.
  final double chipGap;

  /// How far the card starts before the chip.
  final double startOffset;

  /// The least room to a side of the screen.
  final double screenMargin;

  /// What is behind the popup on a phone, and the picture's own time: it
  /// comes and goes on the scrim's fades.
  final ChromeScrimPreset scrim;

  /// How dark the chat gets where it cannot be blurred.
  final double dimWithoutBlur;

  /// The large picture's side; 0 shows none.
  final double pictureExtent;

  /// Between the large picture and the chip's own, with the card below.
  final double pictureGap;

  /// Between the large picture and the card, with the card above.
  final double pictureCardGap;

  /// How far the large picture starts before the chip's own.
  final double pictureLead;

  /// The least room between the large picture and a side of the screen.
  final double pictureMargin;

  /// The smallest a large picture gets where the room above is short; with
  /// less room than that there is none.
  final double pictureMinExtent;

  /// Where the large picture stands on a [screen] whose bars leave free what
  /// is under [top], from the chip's own [picture]: over it, or over a
  /// [card] that is above the chip. Null when there is no room for one.
  Rect? pictureRect({
    required Rect picture,
    required Rect? card,
    required Size screen,
    double top = 0,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    final bottom = switch (card) {
      final card? => card.top - pictureCardGap,
      null => picture.top - pictureGap,
    };
    final extent = math.min(pictureExtent, bottom - top);
    if (extent <= 0 || extent < math.min(pictureMinExtent, pictureExtent)) {
      return null;
    }
    final start = switch (textDirection) {
      TextDirection.ltr => picture.left - pictureLead,
      TextDirection.rtl => picture.right + pictureLead - extent,
    };
    final most = math.max(pictureMargin, screen.width - extent - pictureMargin);
    return Rect.fromLTWH(
      start.clamp(pictureMargin, most),
      bottom - extent,
      extent,
      extent,
    );
  }

  /// This style with the given fields replaced.
  ReactorsPopupStyle copyWith({
    double? width,
    double? cornerRadius,
    double? chipGap,
    double? startOffset,
    double? screenMargin,
    ChromeScrimPreset? scrim,
    double? dimWithoutBlur,
    double? pictureExtent,
    double? pictureGap,
    double? pictureCardGap,
    double? pictureLead,
    double? pictureMargin,
    double? pictureMinExtent,
  }) => ReactorsPopupStyle(
    width: width ?? this.width,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    chipGap: chipGap ?? this.chipGap,
    startOffset: startOffset ?? this.startOffset,
    screenMargin: screenMargin ?? this.screenMargin,
    scrim: scrim ?? this.scrim,
    dimWithoutBlur: dimWithoutBlur ?? this.dimWithoutBlur,
    pictureExtent: pictureExtent ?? this.pictureExtent,
    pictureGap: pictureGap ?? this.pictureGap,
    pictureCardGap: pictureCardGap ?? this.pictureCardGap,
    pictureLead: pictureLead ?? this.pictureLead,
    pictureMargin: pictureMargin ?? this.pictureMargin,
    pictureMinExtent: pictureMinExtent ?? this.pictureMinExtent,
  );
}
