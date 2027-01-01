import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// A curve that starts and ends at rest, the same both ways.
final class RecordSmoothCurve extends Curve {
  /// Creates the curve.
  const RecordSmoothCurve();

  @override
  double transformInternal(double t) => t * t * (3 - 2 * t);

  @override
  bool operator ==(Object other) => other is RecordSmoothCurve;

  @override
  int get hashCode => (RecordSmoothCurve).hashCode;
}

/// What is in an action over the field of a recording's words: its glyphs, its
/// words and the room between them.
@immutable
final class RecordTranscriptActionLook extends Equatable {
  /// Creates a look.
  const RecordTranscriptActionLook({
    this.inset = 12,
    this.nameEnd = 16,
    this.nameGap = 8,
    this.nameIconSize = 20,
    this.languageEnd = 11,
    this.languageGap = 6,
    this.languageIconSize = 18,
    this.expandIconSize = 14,
    this.settingsIconSize = 18.5,
    this.takeBackIconSize = 18,
    this.textWeight = FontWeight.w500,
    this.textScaleMost = 1.3,
    this.pressAlpha = 0.1,
    this.enterScale = 0.9,
    this.sendEnterScale = 0.6,
  });

  /// Before what it shows.
  final double inset;

  /// After its words.
  final double nameEnd;

  /// Between its glyph and its words.
  final double nameGap;

  /// The glyph beside words.
  final double nameIconSize;

  /// After what the language's chip shows.
  final double languageEnd;

  /// Beside the name of the language.
  final double languageGap;

  /// The glyph of the language.
  final double languageIconSize;

  /// The arrow that says the chip opens a menu.
  final double expandIconSize;

  /// The glyph of the settings.
  final double settingsIconSize;

  /// The glyph of what takes the wait back.
  final double takeBackIconSize;

  /// The weight of the words.
  final FontWeight textWeight;

  /// How much larger text may get: an action keeps its height.
  final double textScaleMost;

  /// How strong a press is.
  final double pressAlpha;

  /// The scale an action comes from.
  final double enterScale;

  /// The same for the one that sends the words.
  final double sendEnterScale;

  @override
  List<Object?> get props => [
    inset,
    nameEnd,
    nameGap,
    nameIconSize,
    languageEnd,
    languageGap,
    languageIconSize,
    expandIconSize,
    settingsIconSize,
    takeBackIconSize,
    textWeight,
    textScaleMost,
    pressAlpha,
    enterScale,
    sendEnterScale,
  ];
}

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
    this.sendTextIcon = ChromeIconId.send,
    this.markAlpha = 0.16,
    this.markRadius = 5,
    this.glowAlpha = 0.35,
    this.glowBlur = 9,
    this.enter = const MotionSpec(
      Duration(milliseconds: 300),
      RecordSmoothCurve(),
    ),
    this.leave = const MotionSpec(
      Duration(milliseconds: 260),
      RecordSmoothCurve(),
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
    this.markEase = const Duration(milliseconds: 100),
    this.leaveWidth = 0.92,
    this.leaveHeight = 0.35,
    this.heightHolds = const Duration(milliseconds: 34),
    this.wordRevised = 0.8,
    this.wordStaggerMost = 5,
    this.wordsChange = const Duration(milliseconds: 220),
    this.wordGlow = 7,
    this.wordGlowAlpha = 0.55,
    this.stands = const Duration(milliseconds: 320),
    this.resumes = const Duration(milliseconds: 200),
    this.listenEase = const Duration(milliseconds: 140),
    this.levelRise = const Duration(milliseconds: 120),
    this.levelFall = const Duration(milliseconds: 400),
    this.scrollEase = const Duration(milliseconds: 120),
    this.edgeFade = 18,
    this.sendEase = const Duration(milliseconds: 60),
    this.sendFrom = 0.6,
    this.sendPressAlpha = 0.2,
    this.enterTip = -0.84,
    this.actionHeight = 36,
    this.actionGap = 8,
    this.actionInset = 2,
    this.actionTextSize = 15,
    this.actionRise = 6,
    this.actionEase = const Duration(milliseconds: 100),
    this.action = const RecordTranscriptActionLook(),
    this.labelEase = const Duration(milliseconds: 110),
    this.knownEase = const Duration(milliseconds: 90),
    this.detectingAlpha = 0.5,
    this.glint = const Duration(milliseconds: 1100),
    this.glintWidth = 36,
    this.glintAlpha = 0.55,
    this.noteAlpha = 0.58,
    this.noteInset = 4,
    this.noteLines = 3,
    this.note = const MotionSpec(
      Duration(milliseconds: 420),
      Curves.easeOutQuint,
    ),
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

  /// The icon of the action that sends the words at once.
  final ChromeIconId sendTextIcon;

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

  /// How the marks come and go: two thirds of the way in this time.
  final Duration markEase;

  /// The width it goes to.
  final double leaveWidth;

  /// The height it goes to: it folds down into the row.
  final double leaveHeight;

  /// How long a new height has to last before the field takes it: a text that
  /// wraps anew and back moves nothing.
  final Duration heightHolds;

  /// How much of a word shows that is there and is heard anew.
  final double wordRevised;

  /// After how many words of one change the rest come together.
  final int wordStaggerMost;

  /// How long a text takes that goes for another one.
  final Duration wordsChange;

  /// How soft the light of a new word is on a dark field.
  final double wordGlow;

  /// How strong that light is at first.
  final double wordGlowAlpha;

  /// How long the field takes to stand still once it is paused.
  final Duration stands;

  /// How long it takes to listen again.
  final Duration resumes;

  /// How its light and its caret follow: two thirds of the way in this time, as
  /// for every ease here.
  final Duration listenEase;

  /// How its light follows a louder voice.
  final Duration levelRise;

  /// How its light follows a quieter one.
  final Duration levelFall;

  /// How the words go up for a new line once the field is full.
  final Duration scrollEase;

  /// How far the words fade at an edge with more behind it.
  final double edgeFade;

  /// How a button that sends the words comes.
  final Duration sendEase;

  /// The scale that button comes from.
  final double sendFrom;

  /// How strong a press on it is.
  final double sendPressAlpha;

  /// Where along its width it comes from: -1 at its start, 1 at its end.
  final double enterTip;

  /// The height of the actions over the field.
  final double actionHeight;

  /// Between the field and its actions, and between two of them.
  final double actionGap;

  /// How far inside the field the first of them starts.
  final double actionInset;

  /// The size of their words.
  final double actionTextSize;

  /// How far under its place an action comes from.
  final double actionRise;

  /// How it comes.
  final Duration actionEase;

  /// What is in an action.
  final RecordTranscriptActionLook action;

  /// How the chip takes the width of another language.
  final Duration labelEase;

  /// How a language comes in place of none.
  final Duration knownEase;

  /// How much of the words shows that stand for a language not heard yet.
  final double detectingAlpha;

  /// How long a glint takes over those words; it rests as long.
  final Duration glint;

  /// How wide it is.
  final double glintWidth;

  /// How strong it is.
  final double glintAlpha;

  /// How much of the words shows that stand for those not heard yet.
  final double noteAlpha;

  /// Before those words, beside [padding].
  final double noteInset;

  /// How many lines those take that the user has to read.
  final int noteLines;

  /// How those words change.
  final MotionSpec note;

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
    ChromeIconId? sendTextIcon,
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
    Duration? markEase,
    double? leaveWidth,
    double? leaveHeight,
    Duration? heightHolds,
    double? wordRevised,
    int? wordStaggerMost,
    Duration? wordsChange,
    double? wordGlow,
    double? wordGlowAlpha,
    Duration? stands,
    Duration? resumes,
    Duration? listenEase,
    Duration? levelRise,
    Duration? levelFall,
    Duration? scrollEase,
    double? edgeFade,
    Duration? sendEase,
    double? sendFrom,
    double? sendPressAlpha,
    double? enterTip,
    double? actionHeight,
    double? actionGap,
    double? actionInset,
    double? actionTextSize,
    double? actionRise,
    Duration? actionEase,
    RecordTranscriptActionLook? action,
    Duration? labelEase,
    Duration? knownEase,
    double? detectingAlpha,
    Duration? glint,
    double? glintWidth,
    double? glintAlpha,
    double? noteAlpha,
    double? noteInset,
    int? noteLines,
    MotionSpec? note,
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
    sendTextIcon: sendTextIcon ?? this.sendTextIcon,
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
    markEase: markEase ?? this.markEase,
    leaveWidth: leaveWidth ?? this.leaveWidth,
    leaveHeight: leaveHeight ?? this.leaveHeight,
    heightHolds: heightHolds ?? this.heightHolds,
    wordRevised: wordRevised ?? this.wordRevised,
    wordStaggerMost: wordStaggerMost ?? this.wordStaggerMost,
    wordsChange: wordsChange ?? this.wordsChange,
    wordGlow: wordGlow ?? this.wordGlow,
    wordGlowAlpha: wordGlowAlpha ?? this.wordGlowAlpha,
    stands: stands ?? this.stands,
    resumes: resumes ?? this.resumes,
    listenEase: listenEase ?? this.listenEase,
    levelRise: levelRise ?? this.levelRise,
    levelFall: levelFall ?? this.levelFall,
    scrollEase: scrollEase ?? this.scrollEase,
    edgeFade: edgeFade ?? this.edgeFade,
    sendEase: sendEase ?? this.sendEase,
    sendFrom: sendFrom ?? this.sendFrom,
    sendPressAlpha: sendPressAlpha ?? this.sendPressAlpha,
    enterTip: enterTip ?? this.enterTip,
    actionHeight: actionHeight ?? this.actionHeight,
    actionGap: actionGap ?? this.actionGap,
    actionInset: actionInset ?? this.actionInset,
    actionTextSize: actionTextSize ?? this.actionTextSize,
    actionRise: actionRise ?? this.actionRise,
    actionEase: actionEase ?? this.actionEase,
    action: action ?? this.action,
    labelEase: labelEase ?? this.labelEase,
    knownEase: knownEase ?? this.knownEase,
    detectingAlpha: detectingAlpha ?? this.detectingAlpha,
    glint: glint ?? this.glint,
    glintWidth: glintWidth ?? this.glintWidth,
    glintAlpha: glintAlpha ?? this.glintAlpha,
    noteAlpha: noteAlpha ?? this.noteAlpha,
    noteInset: noteInset ?? this.noteInset,
    noteLines: noteLines ?? this.noteLines,
    note: note ?? this.note,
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
    sendTextIcon,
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
    markEase,
    leaveWidth,
    leaveHeight,
    heightHolds,
    wordRevised,
    wordStaggerMost,
    wordsChange,
    wordGlow,
    wordGlowAlpha,
    stands,
    resumes,
    listenEase,
    levelRise,
    levelFall,
    scrollEase,
    edgeFade,
    sendEase,
    sendFrom,
    sendPressAlpha,
    enterTip,
    actionHeight,
    actionGap,
    actionInset,
    actionTextSize,
    actionRise,
    actionEase,
    action,
    labelEase,
    knownEase,
    detectingAlpha,
    glint,
    glintWidth,
    glintAlpha,
    noteAlpha,
    noteInset,
    noteLines,
    note,
  ];
}
