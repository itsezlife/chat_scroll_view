import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// How the strip of an edit lies as a bar with the message's media on it: a
/// glyph, the picture, two lines and the dismiss control.
///
/// A host gives it to `ComposerHeader.edit`; without one the strip keeps its
/// buttons and lines. [forPlatform] has the bar of each platform.
@immutable
final class ComposerEditBarStyle {
  /// Every value given.
  const ComposerEditBarStyle({
    required this.height,
    required this.glyphInset,
    required this.glyph,
    required this.contentStart,
    required this.preview,
    required this.previewRadius,
    required this.previewGap,
    required this.cover,
    required this.pencil,
    required this.pencilColor,
    required this.hover,
    required this.title,
    required this.subtitle,
    required this.lineGap,
    required this.closeGlyph,
  });

  /// 49 tall, the picture 32 at 53, two lines of 13; the pencil comes over the
  /// picture in 160 ms.
  static const ComposerEditBarStyle $Desktop = ComposerEditBarStyle(
    height: 49,
    glyphInset: 14,
    glyph: 24,
    contentStart: 53,
    preview: 32,
    previewRadius: 3,
    previewGap: 10,
    cover: Color(0x7F000000),
    pencil: 18,
    pencilColor: Color(0xFFFFFFFF),
    hover: MotionSpec(Duration(milliseconds: 160), Curves.linear),
    title: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
    subtitle: TextStyle(fontSize: 13, height: 1.2),
    lineGap: 2,
    closeGlyph: 22,
  );

  /// The bar of [platform]: a desktop's, or null on a phone and on the web,
  /// whose strip is another.
  static ComposerEditBarStyle? forPlatform(
    TargetPlatform platform, {
    bool isWeb = false,
  }) => switch (platform) {
    _ when isWeb => null,
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => $Desktop,
    TargetPlatform.android ||
    TargetPlatform.fuchsia ||
    TargetPlatform.iOS => null,
  };

  /// The height of the bar, and the side of its dismiss control.
  final double height;

  /// The space before the glyph.
  final double glyphInset;

  /// The size of the glyph.
  final double glyph;

  /// Where the picture starts, or the lines without one.
  final double contentStart;

  /// The side of the picture.
  final double preview;

  /// Its corners.
  final double previewRadius;

  /// The space between it and the lines.
  final double previewGap;

  /// What lies over the picture under the pointer.
  final Color cover;

  /// The size of the pencil on the cover.
  final double pencil;

  /// Its colour.
  final Color pencilColor;

  /// The cover coming and going, and the picture's veil with it.
  final MotionSpec hover;

  /// The first line; its colour is the composer's.
  final TextStyle title;

  /// The second line and the time left; their colour is the composer's.
  final TextStyle subtitle;

  /// The space between the lines.
  final double lineGap;

  /// The size of the cross.
  final double closeGlyph;

  /// This with some values changed.
  ComposerEditBarStyle copyWith({
    double? height,
    double? glyphInset,
    double? glyph,
    double? contentStart,
    double? preview,
    double? previewRadius,
    double? previewGap,
    Color? cover,
    double? pencil,
    Color? pencilColor,
    MotionSpec? hover,
    TextStyle? title,
    TextStyle? subtitle,
    double? lineGap,
    double? closeGlyph,
  }) => ComposerEditBarStyle(
    height: height ?? this.height,
    glyphInset: glyphInset ?? this.glyphInset,
    glyph: glyph ?? this.glyph,
    contentStart: contentStart ?? this.contentStart,
    preview: preview ?? this.preview,
    previewRadius: previewRadius ?? this.previewRadius,
    previewGap: previewGap ?? this.previewGap,
    cover: cover ?? this.cover,
    pencil: pencil ?? this.pencil,
    pencilColor: pencilColor ?? this.pencilColor,
    hover: hover ?? this.hover,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    lineGap: lineGap ?? this.lineGap,
    closeGlyph: closeGlyph ?? this.closeGlyph,
  );

  @override
  bool operator ==(Object other) =>
      other is ComposerEditBarStyle &&
      other.height == height &&
      other.glyphInset == glyphInset &&
      other.glyph == glyph &&
      other.contentStart == contentStart &&
      other.preview == preview &&
      other.previewRadius == previewRadius &&
      other.previewGap == previewGap &&
      other.cover == cover &&
      other.pencil == pencil &&
      other.pencilColor == pencilColor &&
      other.hover == hover &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.lineGap == lineGap &&
      other.closeGlyph == closeGlyph;

  @override
  int get hashCode => Object.hash(
    height,
    glyphInset,
    glyph,
    contentStart,
    preview,
    previewRadius,
    previewGap,
    cover,
    pencil,
    pencilColor,
    hover,
    title,
    subtitle,
    lineGap,
    closeGlyph,
  );
}
