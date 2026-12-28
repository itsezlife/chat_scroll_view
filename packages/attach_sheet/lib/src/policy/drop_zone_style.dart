import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A dashed line around a drop card, in the colour of its text.
@immutable
final class DropZoneOutline {
  /// An outline.
  const DropZoneOutline({
    required this.width,
    required this.dash,
    required this.gap,
    required this.radius,
    required this.inset,
  });

  /// How thick it is.
  final double width;

  /// How long a dash is.
  final double dash;

  /// The space between two dashes.
  final double gap;

  /// The radius of its corners.
  final double radius;

  /// How far inside the card's edge it runs.
  final double inset;

  @override
  bool operator ==(Object other) =>
      other is DropZoneOutline &&
      other.width == width &&
      other.dash == dash &&
      other.gap == gap &&
      other.radius == radius &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(width, dash, gap, radius, inset);
}

/// How the **drop cards** look, lie and move: plain values, one preset per
/// family. Colours come from the theme's `AttachTokens` (`dropCard`,
/// `dropText`, `dropTextTarget`, `dropShadow`) and words from the policy.
///
/// ```dart
/// const DropZoneStyle.desktop().copyWith(radius: 16, gap: 12)
/// ```
@immutable
final class DropZoneStyle {
  /// A style with every value given.
  const DropZoneStyle({
    required this.insets,
    required this.gap,
    required this.radius,
    required this.textPadding,
    required this.textHeight,
    required this.title,
    required this.subtitle,
    required this.shadowBlur,
    required this.shadowOffset,
    required this.outline,
    required this.fade,
    required this.target,
    required this.hidesAtOnceOnDrop,
  });

  /// Cards 20 from every edge and 20 apart, radius 8, a soft shadow; lines of
  /// 27 and 19 semibold in a block of 72; everything over 200 ms, and gone at
  /// once on a drop.
  const DropZoneStyle.desktop()
    : this(
        insets: const EdgeInsets.all(20),
        gap: 20,
        radius: 8,
        textPadding: const EdgeInsets.all(10),
        textHeight: 72,
        title: const TextStyle(fontSize: 27, fontWeight: FontWeight.w600),
        subtitle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        shadowBlur: 7.5,
        shadowOffset: const Offset(0, 1),
        outline: null,
        fade: const MotionSpec(Duration(milliseconds: 200), Curves.linear),
        target: const MotionSpec(Duration(milliseconds: 200), Curves.linear),
        hidesAtOnceOnDrop: true,
      );

  /// Cards 20 from every edge and 10 apart, radius 24, inside a dashed line;
  /// lines of 20 bold and 16; the cards fade out on a drop too.
  const DropZoneStyle.web()
    : this(
        insets: const EdgeInsets.all(20),
        gap: 10,
        radius: 24,
        textPadding: const EdgeInsets.all(20),
        textHeight: 0,
        title: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        subtitle: const TextStyle(fontSize: 16),
        shadowBlur: 4,
        shadowOffset: const Offset(0, 1),
        outline: const DropZoneOutline(
          width: 2,
          dash: 13.5,
          gap: 11,
          radius: 18,
          inset: 8,
        ),
        fade: const MotionSpec(Duration(milliseconds: 200), Curves.linear),
        target: const MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
        hidesAtOnceOnDrop: false,
      );

  /// The space between the region's edges and the cards.
  final EdgeInsets insets;

  /// The space between two cards. Like [insets], no place to drop on.
  final double gap;

  /// The radius of a card's corners.
  final double radius;

  /// The space around the text block, which shrinks to fit a small card, in
  /// all cards alike.
  final EdgeInsets textPadding;

  /// The least height of the text block: the first line at its top, the
  /// second at its bottom.
  final double textHeight;

  /// The first line, over the chrome's own text style; its colour is the
  /// theme's unless it has one.
  final TextStyle title;

  /// The second line, as [title].
  final TextStyle subtitle;

  /// How soft the card's shadow is; 0 for no blur.
  final double shadowBlur;

  /// Where the shadow falls.
  final Offset shadowOffset;

  /// The dashed line in the card; null for none.
  final DropZoneOutline? outline;

  /// How the cards come and go. A drag that comes back while they leave goes
  /// on from where they are.
  final MotionSpec fade;

  /// How the text takes its colour as the pointer comes over a card.
  final MotionSpec target;

  /// Whether a drop takes the cards away at once, without [fade].
  final bool hidesAtOnceOnDrop;

  /// Where [count] cards lie in a region of [size], from the top down.
  List<Rect> cardsIn(Size size, int count) {
    if (count == 0) return const [];
    final width = math.max<double>(0, size.width - insets.horizontal);
    final height = math.max<double>(
      0,
      (size.height - insets.vertical - gap * (count - 1)) / count,
    );
    return [
      for (var i = 0; i < count; i++)
        Rect.fromLTWH(
          insets.left,
          insets.top + (height + gap) * i,
          width,
          height,
        ),
    ];
  }

  /// A copy with the named values replaced.
  DropZoneStyle copyWith({
    EdgeInsets? insets,
    double? gap,
    double? radius,
    EdgeInsets? textPadding,
    double? textHeight,
    TextStyle? title,
    TextStyle? subtitle,
    double? shadowBlur,
    Offset? shadowOffset,
    ValueGetter<DropZoneOutline?>? outline,
    MotionSpec? fade,
    MotionSpec? target,
    bool? hidesAtOnceOnDrop,
  }) => DropZoneStyle(
    insets: insets ?? this.insets,
    gap: gap ?? this.gap,
    radius: radius ?? this.radius,
    textPadding: textPadding ?? this.textPadding,
    textHeight: textHeight ?? this.textHeight,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    shadowBlur: shadowBlur ?? this.shadowBlur,
    shadowOffset: shadowOffset ?? this.shadowOffset,
    outline: outline == null ? this.outline : outline(),
    fade: fade ?? this.fade,
    target: target ?? this.target,
    hidesAtOnceOnDrop: hidesAtOnceOnDrop ?? this.hidesAtOnceOnDrop,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DropZoneStyle &&
          other.insets == insets &&
          other.gap == gap &&
          other.radius == radius &&
          other.textPadding == textPadding &&
          other.textHeight == textHeight &&
          other.title == title &&
          other.subtitle == subtitle &&
          other.shadowBlur == shadowBlur &&
          other.shadowOffset == shadowOffset &&
          other.outline == outline &&
          other.fade == fade &&
          other.target == target &&
          other.hidesAtOnceOnDrop == hidesAtOnceOnDrop;

  @override
  int get hashCode => Object.hash(
    insets,
    gap,
    radius,
    textPadding,
    textHeight,
    title,
    subtitle,
    shadowBlur,
    shadowOffset,
    outline,
    fade,
    target,
    hidesAtOnceOnDrop,
  );
}
