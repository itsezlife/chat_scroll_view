import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// How the Gallery page draws what stands around its grid, per platform: the
/// banners over it, the states in its place, and the camera cell's mark.
/// Plain values the sheet policy carries.
///
/// A host takes [AttachGalleryStyle.$Android] or [AttachGalleryStyle.$IOS]
/// from its `AttachSheetPolicy.galleryStyle`.
@immutable
final class AttachGalleryStyle {
  /// A style; every field is a host choice.
  const AttachGalleryStyle({
    required this.placeholder,
    required this.checkIdleFill,
    required this.banner,
    required this.cameraDeniedRow,
    required this.state,
    required this.cameraIcon,
    required this.hidden,
  });

  /// A cell without its picture and an idle check are a light dimming of the
  /// sheet; the camera denied is a row from side to side that asks again.
  // ignore: constant_identifier_names
  static const AttachGalleryStyle $Android = AttachGalleryStyle(
    placeholder: Color(0x0C000000),
    checkIdleFill: Color(0x0C000000),
    banner: AttachBannerStyle(
      minHeight: 64,
      textSize: 15,
      start: 16,
      gap: 12,
      end: 16,
      vertical: 12,
      buttonHeight: 28,
      buttonPadding: 14,
      buttonTextSize: 14,
      buttonWeight: FontWeight.w500,
      upperCase: false,
    ),
    cameraDeniedRow: AttachCameraRowStyle(
      height: 44,
      side: 10,
      bottom: 12,
      padding: 28,
      iconSize: 24,
      iconGap: 7,
      textSize: 14,
      textWeight: FontWeight.w500,
      scale: _button,
    ),
    state: AttachGalleryStateStyle(
      pictureExtent: 110,
      narrowPictureExtent: 110,
      pictureOnTablet: false,
      pictureInLandscape: true,
      pictureGap: 15,
      extent: 400,
      side: 24,
      titleSize: 20,
      titleGap: 7,
      textSize: 14,
      textHeight: 1.31,
      textWidth: 260,
      buttonsGap: 14,
      buttonHeight: 44,
      buttonWidth: null,
      buttonPadding: 40,
      buttonTextSize: 14,
      buttonWeight: FontWeight.w500,
      buttonGap: 8,
      cameraHeight: 44,
      cameraIconGap: 8,
      cameraTextSize: 14,
      scale: _button,
    ),
    cameraIcon: AttachCameraIconStyle(size: 24, top: 7, end: 7),
    hidden: GalleryHiddenStyle(
      look: MediaSpoilerLook.android(),
      toggle: Duration(milliseconds: 250),
      curve: Curves.ease,
      openDelay: Duration(milliseconds: 250),
      returnDelay: Duration(milliseconds: 150),
      returnFade: Duration(milliseconds: 250),
    ),
  );

  /// A cell without its picture keeps the theme's placeholder and an idle
  /// check is its ring alone; every banner is words and one capital button.
  // ignore: constant_identifier_names
  static const AttachGalleryStyle $IOS = AttachGalleryStyle(
    placeholder: null,
    checkIdleFill: Color(0x00000000),
    banner: AttachBannerStyle(
      minHeight: 64,
      textSize: 15,
      start: 16,
      gap: 16,
      end: 10,
      vertical: 12,
      buttonHeight: 28,
      buttonPadding: 13,
      buttonTextSize: 15,
      buttonWeight: FontWeight.w600,
      upperCase: true,
    ),
    cameraDeniedRow: null,
    state: AttachGalleryStateStyle(
      pictureExtent: 144,
      narrowPictureExtent: 112,
      pictureOnTablet: true,
      pictureInLandscape: false,
      pictureGap: 12,
      extent: null,
      side: 20,
      titleSize: 17,
      titleGap: 12,
      textSize: 15,
      textHeight: 1.3,
      textWidth: double.infinity,
      buttonsGap: 20,
      buttonHeight: 52,
      buttonWidth: 248,
      buttonPadding: 16,
      buttonTextSize: 17,
      buttonWeight: FontWeight.w600,
      buttonGap: 13,
      cameraHeight: 44,
      cameraIconGap: 10,
      cameraTextSize: 17,
      scale: null,
    ),
    cameraIcon: AttachCameraIconStyle(size: 24, top: 2, end: 3),
    hidden: GalleryHiddenStyle(
      look: MediaSpoilerLook.ios(),
      toggle: Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      openDelay: Duration.zero,
      returnDelay: Duration.zero,
      returnFade: Duration(milliseconds: 300),
    ),
  );

  // 0.98 in 80 ms, back in 350 ms with an overshoot of 1.2.
  static const ChromeInkScale _button = ChromeInkBounce(
    factor: 0.98,
    pressDuration: Duration(milliseconds: 80),
    releaseDuration: Duration(milliseconds: 350),
    releaseCurve: OvershootCurve(1.2),
  );

  /// Over the sheet, a cell before its picture; null for the theme's own.
  final Color? placeholder;

  /// Inside an idle check's ring.
  final Color checkIdleFill;

  /// A banner over the grid.
  final AttachBannerStyle banner;

  /// The camera's denial as a row that is one button; null for a banner as
  /// the others.
  final AttachCameraRowStyle? cameraDeniedRow;

  /// A state in the grid's place.
  final AttachGalleryStateStyle state;

  /// The icon over the camera cell's live picture.
  final AttachCameraIconStyle cameraIcon;

  /// A cell whose item goes hidden; null to show its picture as it is.
  final GalleryHiddenStyle? hidden;
}

/// The veil over a cell whose item goes hidden: its look, and how it fades as
/// the item is hidden, shown again and opened in the viewer.
@immutable
final class GalleryHiddenStyle {
  /// Every value given, on the budget of a fast device by default.
  const GalleryHiddenStyle({
    required this.look,
    required this.toggle,
    required this.curve,
    required this.openDelay,
    required this.returnDelay,
    required this.returnFade,
    this.quality = const MediaSpoilerQuality.high(),
  });

  /// The blur and the particles.
  final MediaSpoilerLook look;

  /// What the particles may cost.
  final MediaSpoilerQuality quality;

  /// How long it fades in or out.
  final Duration toggle;

  /// The curve of its fades.
  final Curve curve;

  /// How long a tap waits for it to fade before the viewer opens; zero opens at
  /// once, from the bare picture.
  final Duration openDelay;

  /// How long it waits before it comes back, once the viewer has left the item.
  final Duration returnDelay;

  /// How long it takes to come back.
  final Duration returnFade;
}

/// The measures of a banner over the grid: words, then one button.
@immutable
final class AttachBannerStyle {
  /// Measures.
  const AttachBannerStyle({
    required this.minHeight,
    required this.textSize,
    required this.start,
    required this.gap,
    required this.end,
    required this.vertical,
    required this.buttonHeight,
    required this.buttonPadding,
    required this.buttonTextSize,
    required this.buttonWeight,
    required this.upperCase,
  });

  /// The least height.
  final double minHeight;

  /// The words' size.
  final double textSize;

  /// The room before the words.
  final double start;

  /// The room between the words and the button.
  final double gap;

  /// The room after the button.
  final double end;

  /// The room over and under the words.
  final double vertical;

  /// The button's height; its corners are half of it.
  final double buttonHeight;

  /// The room at either side of the button's word.
  final double buttonPadding;

  /// The button's word's size.
  final double buttonTextSize;

  /// The button's word's weight.
  final FontWeight buttonWeight;

  /// Whether the button's word is in capitals.
  final bool upperCase;
}

/// The measures of the row a denied camera is: one button from side to side.
@immutable
final class AttachCameraRowStyle {
  /// Measures.
  const AttachCameraRowStyle({
    required this.height,
    required this.side,
    required this.bottom,
    required this.padding,
    required this.iconSize,
    required this.iconGap,
    required this.textSize,
    required this.textWeight,
    required this.scale,
  });

  /// The button's height; its corners are half of it.
  final double height;

  /// The room at either side of the button.
  final double side;

  /// The room under it.
  final double bottom;

  /// The room at either side of the icon and the word.
  final double padding;

  /// The camera icon's size.
  final double iconSize;

  /// The room between the icon and the word.
  final double iconGap;

  /// The word's size.
  final double textSize;

  /// The word's weight.
  final FontWeight textWeight;

  /// How it shrinks under a press; null for not at all.
  final ChromeInkScale? scale;
}

/// The measures of a state in the grid's place: a picture, a title, a text,
/// a button and a way to the camera, one under another.
@immutable
final class AttachGalleryStateStyle {
  /// Measures.
  const AttachGalleryStateStyle({
    required this.pictureExtent,
    required this.narrowPictureExtent,
    required this.pictureOnTablet,
    required this.pictureInLandscape,
    required this.pictureGap,
    required this.extent,
    required this.side,
    required this.titleSize,
    required this.titleGap,
    required this.textSize,
    required this.textHeight,
    required this.textWidth,
    required this.buttonsGap,
    required this.buttonHeight,
    required this.buttonWidth,
    required this.buttonPadding,
    required this.buttonTextSize,
    required this.buttonWeight,
    required this.buttonGap,
    required this.cameraHeight,
    required this.cameraIconGap,
    required this.cameraTextSize,
    required this.scale,
  });

  /// A screen up to this wide is narrow.
  static const double narrowWidth = 320;

  /// The shortest side from which a screen is a tablet's.
  static const double tabletSide = 600;

  /// The picture's side.
  final double pictureExtent;

  /// The picture's side on a narrow screen.
  final double narrowPictureExtent;

  /// Whether a tablet shows the picture.
  final bool pictureOnTablet;

  /// Whether a phone in landscape shows the picture.
  final bool pictureInLandscape;

  /// The room between the picture and the words.
  final double pictureGap;

  /// The most of the page the state is centred in, from its top; null for
  /// all the sheet at rest shows.
  final double? extent;

  /// The room at either side.
  final double side;

  /// The title's size; its weight is medium.
  final double titleSize;

  /// The room under the title.
  final double titleGap;

  /// The text's size.
  final double textSize;

  /// The text's line height, in text sizes.
  final double textHeight;

  /// How wide the text runs at most.
  final double textWidth;

  /// The room over the buttons.
  final double buttonsGap;

  /// The access button's height; its corners are half of it.
  final double buttonHeight;

  /// The access button's width; null for the widest label with
  /// [buttonPadding] at either side.
  final double? buttonWidth;

  /// The room at either side of a button's label.
  final double buttonPadding;

  /// The access button's label's size.
  final double buttonTextSize;

  /// The access button's label's weight.
  final FontWeight buttonWeight;

  /// The room between the buttons.
  final double buttonGap;

  /// The camera button's height.
  final double cameraHeight;

  /// The room between the camera's icon and its label.
  final double cameraIconGap;

  /// The camera's label's size.
  final double cameraTextSize;

  /// How a button shrinks under a press; null for not at all.
  final ChromeInkScale? scale;

  /// The picture's side on a screen of [size]; 0 for none.
  double pictureExtentFor(Size size) => switch (size) {
    _ when size.shortestSide >= tabletSide =>
      pictureOnTablet ? pictureExtent : 0,
    _ when size.width > size.height => pictureInLandscape ? pictureExtent : 0,
    _ when size.width <= narrowWidth => narrowPictureExtent,
    _ => pictureExtent,
  };
}

/// Where the camera's icon stands over the camera cell's live picture.
@immutable
final class AttachCameraIconStyle {
  /// An icon of [size], [top] and [end] from the cell's top-end corner.
  const AttachCameraIconStyle({
    required this.size,
    required this.top,
    required this.end,
  });

  /// The icon's size.
  final double size;

  /// The room over it.
  final double top;

  /// The room after it.
  final double end;
}
