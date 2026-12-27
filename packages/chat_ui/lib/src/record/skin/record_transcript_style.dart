import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// The field over the row that shows the words of a recording as they are
/// said: its measures and its motion. It is there only where the session
/// writes them down (`RecordSpeech`).
@immutable
final class RecordTranscriptSpec extends Equatable {
  /// Creates a spec.
  const RecordTranscriptSpec({
    this.gap = 8,
    this.lockGap = 8,
    this.height = 44,
    this.radius = 22,
    this.padding = 16,
    this.textSize = 16,
    this.maxLines = 6,
    this.sendSize = 38,
    this.sendInset = 3,
    this.sendGap = 8,
    this.sendIconSize = 24,
    this.sendIcon = ChromeIconId.send,
    this.markAlpha = 0.16,
    this.markRadius = 5,
    this.glowAlpha = 0.35,
    this.glowBlur = 9,
    this.enter = const MotionSpec(
      Duration(milliseconds: 300),
      Curves.easeInOut,
    ),
    this.leave = const MotionSpec(
      Duration(milliseconds: 260),
      Curves.easeInOut,
    ),
    this.rise = 10,
    this.enterScale = 0.94,
    this.resize = const MotionSpec(
      Duration(milliseconds: 320),
      Curves.easeOutCubic,
    ),
    this.wordEnter = const MotionSpec(
      Duration(milliseconds: 360),
      Curves.easeOutCubic,
    ),
    this.wordSettles = const Duration(milliseconds: 1500),
    this.wordStagger = const Duration(milliseconds: 40),
    this.caretPeriod = const Duration(milliseconds: 1060),
  });

  /// Between the field and the row.
  final double gap;

  /// Between the field and the pill over the record button.
  final double lockGap;

  /// Its height with one line.
  final double height;

  /// The radius of its corners.
  final double radius;

  /// Beside the words.
  final double padding;

  /// The size of the words.
  final double textSize;

  /// How many lines show; more scroll, the last in sight.
  final int maxLines;

  /// The diameter of the button that sends the words.
  final double sendSize;

  /// How far that button is from the edges.
  final double sendInset;

  /// Between the words and that button.
  final double sendGap;

  /// The side of its glyph.
  final double sendIconSize;

  /// Its glyph.
  final ChromeIconId sendIcon;

  /// How strong the mark behind words is that a trim takes away.
  final double markAlpha;

  /// The radius of that mark.
  final double markRadius;

  /// How strong the light around the field is while the loudest is heard; in
  /// silence it is a third of that.
  final double glowAlpha;

  /// How soft that light is.
  final double glowBlur;

  /// How the field comes.
  final MotionSpec enter;

  /// How it goes.
  final MotionSpec leave;

  /// How far below its place it comes from.
  final double rise;

  /// The scale it comes from.
  final double enterScale;

  /// How it takes another size.
  final MotionSpec resize;

  /// How a new word comes.
  final MotionSpec wordEnter;

  /// How long a new word takes from the colour of the button to its own.
  final Duration wordSettles;

  /// How much later than the word before one comes that is heard with it.
  final Duration wordStagger;

  /// How long the caret takes to go and come again.
  final Duration caretPeriod;

  /// A copy with the given values replaced.
  RecordTranscriptSpec copyWith({
    double? gap,
    double? lockGap,
    double? height,
    double? radius,
    double? padding,
    double? textSize,
    int? maxLines,
    double? sendSize,
    double? sendInset,
    double? sendGap,
    double? sendIconSize,
    ChromeIconId? sendIcon,
    double? markAlpha,
    double? markRadius,
    double? glowAlpha,
    double? glowBlur,
    MotionSpec? enter,
    MotionSpec? leave,
    double? rise,
    double? enterScale,
    MotionSpec? resize,
    MotionSpec? wordEnter,
    Duration? wordSettles,
    Duration? wordStagger,
    Duration? caretPeriod,
  }) => RecordTranscriptSpec(
    gap: gap ?? this.gap,
    lockGap: lockGap ?? this.lockGap,
    height: height ?? this.height,
    radius: radius ?? this.radius,
    padding: padding ?? this.padding,
    textSize: textSize ?? this.textSize,
    maxLines: maxLines ?? this.maxLines,
    sendSize: sendSize ?? this.sendSize,
    sendInset: sendInset ?? this.sendInset,
    sendGap: sendGap ?? this.sendGap,
    sendIconSize: sendIconSize ?? this.sendIconSize,
    sendIcon: sendIcon ?? this.sendIcon,
    markAlpha: markAlpha ?? this.markAlpha,
    markRadius: markRadius ?? this.markRadius,
    glowAlpha: glowAlpha ?? this.glowAlpha,
    glowBlur: glowBlur ?? this.glowBlur,
    enter: enter ?? this.enter,
    leave: leave ?? this.leave,
    rise: rise ?? this.rise,
    enterScale: enterScale ?? this.enterScale,
    resize: resize ?? this.resize,
    wordEnter: wordEnter ?? this.wordEnter,
    wordSettles: wordSettles ?? this.wordSettles,
    wordStagger: wordStagger ?? this.wordStagger,
    caretPeriod: caretPeriod ?? this.caretPeriod,
  );

  @override
  List<Object?> get props => [
    gap,
    lockGap,
    height,
    radius,
    padding,
    textSize,
    maxLines,
    sendSize,
    sendInset,
    sendGap,
    sendIconSize,
    sendIcon,
    markAlpha,
    markRadius,
    glowAlpha,
    glowBlur,
    enter,
    leave,
    rise,
    enterScale,
    resize,
    wordEnter,
    wordSettles,
    wordStagger,
    caretPeriod,
  ];
}
