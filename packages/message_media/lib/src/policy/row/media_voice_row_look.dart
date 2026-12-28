import 'dart:math' as math;
import 'dart:ui' show Offset, Path, PathOperation, Rect, Size;

import 'package:flutter/animation.dart' show Cubic;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/motion/media_level_blobs.dart';
import 'package:message_media/src/motion/media_play_morph.dart';
import 'package:message_media/src/motion/media_waveform_frame.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart'
    show MediaFileTimeGrowth;

/// Where the parts of a voice row are, from the row's top left corner; what
/// is at its end counts from the right edge.
@immutable
final class MediaVoiceRowMetrics {
  /// Metrics of the given values.
  const MediaVoiceRowMetrics({
    required this.height,
    required this.control,
    required this.waveformLeft,
    required this.waveformTop,
    required this.waveformTrailing,
    required this.clock,
    required this.buttonTop,
    required this.buttonTrailing,
    this.seekOutset = 0,
  });

  /// The row's height.
  final double height;

  /// The play control's box.
  final Rect control;

  /// Where the waveform starts.
  final double waveformLeft;

  /// The top of its box, as high as the loudest bar.
  final double waveformTop;

  /// What stays free between its end and the row's.
  final double waveformTrailing;

  /// How far above and under the bars a touch still moves the position.
  final double seekOutset;

  /// The time line's top left corner.
  final Offset clock;

  /// The transcribe button's top.
  final double buttonTop;

  /// What stays free between that button and the row's end.
  final double buttonTrailing;

  /// These metrics with some values replaced.
  MediaVoiceRowMetrics copyWith({
    double? height,
    Rect? control,
    double? waveformLeft,
    double? waveformTop,
    double? waveformTrailing,
    double? seekOutset,
    Offset? clock,
    double? buttonTop,
    double? buttonTrailing,
  }) => MediaVoiceRowMetrics(
    height: height ?? this.height,
    control: control ?? this.control,
    waveformLeft: waveformLeft ?? this.waveformLeft,
    waveformTop: waveformTop ?? this.waveformTop,
    waveformTrailing: waveformTrailing ?? this.waveformTrailing,
    seekOutset: seekOutset ?? this.seekOutset,
    clock: clock ?? this.clock,
    buttonTop: buttonTop ?? this.buttonTop,
    buttonTrailing: buttonTrailing ?? this.buttonTrailing,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowMetrics &&
      other.height == height &&
      other.control == control &&
      other.waveformLeft == waveformLeft &&
      other.waveformTop == waveformTop &&
      other.waveformTrailing == waveformTrailing &&
      other.seekOutset == seekOutset &&
      other.clock == clock &&
      other.buttonTop == buttonTop &&
      other.buttonTrailing == buttonTrailing;

  @override
  int get hashCode => Object.hash(
    height,
    control,
    waveformLeft,
    waveformTop,
    waveformTrailing,
    seekOutset,
    clock,
    buttonTop,
    buttonTrailing,
  );
}

/// What a voice row's width is found from.
typedef MediaVoiceRowNeeds = ({
  /// The most there is.
  double available,

  /// How long the item is.
  Duration length,

  /// The time line at its widest.
  double clock,

  /// The message's time and marks.
  double status,

  /// Whether the message is the user's own.
  bool outgoing,

  /// What the buttons at the row's end take.
  double buttons,

  /// The row with every bar the policy has: its waveform's own width, or its
  /// most bars; null where the bars take the room there is.
  double? full,
});

/// How wide a voice row alone in its message is.
@immutable
sealed class MediaVoiceRowWidth {
  const MediaVoiceRowWidth._();

  /// [base], the time line and the message's time, and [most] at most. The
  /// marks of an own message ([marks] wide) do not widen it.
  const factory MediaVoiceRowWidth.text({
    double base,
    double most,
    double marks,
  }) = MediaVoiceRowWidth$Text;

  /// Wider the longer the item is: [least] for [shortest], all but [free]
  /// for [longest]; [inset] is the row's own.
  const factory MediaVoiceRowWidth.length({
    double least,
    double free,
    double inset,
    Duration shortest,
    Duration longest,
  }) = MediaVoiceRowWidth$Length;

  /// As wide as all its bars need, and [least] at least.
  const factory MediaVoiceRowWidth.bars({double least, double most}) =
      MediaVoiceRowWidth$Bars;

  /// The width for [needs].
  double widthOf(MediaVoiceRowNeeds needs);
}

/// [MediaVoiceRowWidth.text].
final class MediaVoiceRowWidth$Text extends MediaVoiceRowWidth {
  /// See [MediaVoiceRowWidth.text].
  const MediaVoiceRowWidth$Text({
    this.base = 156,
    this.most = 252,
    this.marks = 20,
  }) : super._();

  /// What the row has beside its texts.
  final double base;

  /// The most it takes.
  final double most;

  /// The width of an own message's marks.
  final double marks;

  @override
  double widthOf(MediaVoiceRowNeeds needs) {
    final status = math.max(0, needs.status - (needs.outgoing ? marks : 0));
    return math.min(
      math.min(most, needs.available),
      base + needs.clock + status,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowWidth$Text &&
      other.base == base &&
      other.most == most &&
      other.marks == marks;

  @override
  int get hashCode => Object.hash(MediaVoiceRowWidth$Text, base, most, marks);
}

/// [MediaVoiceRowWidth.length].
final class MediaVoiceRowWidth$Length extends MediaVoiceRowWidth {
  /// See [MediaVoiceRowWidth.length].
  const MediaVoiceRowWidth$Length({
    this.least = 120,
    this.free = 36,
    this.inset = 17,
    this.shortest = const Duration(seconds: 2),
    this.longest = const Duration(seconds: 30),
  }) : super._();

  /// The width of the shortest item.
  final double least;

  /// What the longest one leaves.
  final double free;

  /// The row's inset on both sides together.
  final double inset;

  /// The length up to which the width is [least].
  final Duration shortest;

  /// The length from which it is the most.
  final Duration longest;

  @override
  double widthOf(MediaVoiceRowNeeds needs) {
    final room = needs.available - inset;
    final most = math.max(least, room - free);
    // Whole seconds, as the time line tells them.
    final length = needs.length.inSeconds.clamp(
      shortest.inSeconds,
      longest.inSeconds,
    );
    final share =
        (length - shortest.inSeconds) /
        (longest.inSeconds - shortest.inSeconds);
    final width = math.max(
      least + (most - least) * share + needs.buttons,
      math.max(needs.clock + 56, needs.status),
    );
    return math.min(width + inset, needs.available);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowWidth$Length &&
      other.least == least &&
      other.free == free &&
      other.inset == inset &&
      other.shortest == shortest &&
      other.longest == longest;

  @override
  int get hashCode => Object.hash(
    MediaVoiceRowWidth$Length,
    least,
    free,
    inset,
    shortest,
    longest,
  );
}

/// [MediaVoiceRowWidth.bars].
final class MediaVoiceRowWidth$Bars extends MediaVoiceRowWidth {
  /// See [MediaVoiceRowWidth.bars].
  const MediaVoiceRowWidth$Bars({this.least = 0, this.most = double.infinity})
    : super._();

  /// The least it takes.
  final double least;

  /// The most it takes.
  final double most;

  @override
  double widthOf(MediaVoiceRowNeeds needs) => math.min(
    math.min(most, needs.available),
    math.max(least, needs.full ?? needs.available),
  );

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowWidth$Bars &&
      other.least == least &&
      other.most == most;

  @override
  int get hashCode => Object.hash(MediaVoiceRowWidth$Bars, least, most);
}

/// The mark after the time of an item nobody heard yet.
@immutable
final class MediaUnlistenedDot {
  /// A dot [diameter] wide, [gap] after the time.
  const MediaUnlistenedDot({
    required this.diameter,
    required this.gap,
    this.drop = 0,
  });

  /// Its width.
  final double diameter;

  /// The room between the time and it.
  final double gap;

  /// How far under the time line's middle its centre is.
  final double drop;

  @override
  bool operator ==(Object other) =>
      other is MediaUnlistenedDot &&
      other.diameter == diameter &&
      other.gap == gap &&
      other.drop == drop;

  @override
  int get hashCode => Object.hash(diameter, gap, drop);
}

/// The mark on the control of an item heard once: a "1" in a ring that is
/// whole on one side and dashed on the other, on a small disc.
@immutable
final class MediaOnceMark {
  /// A mark of the given sizes.
  const MediaOnceMark({
    this.shift = const Offset(16, 16),
    this.radius = 10,
    this.clear = 1.5,
    this.ring = 7,
    this.stroke = 1.5,
    this.textSize = 10,
    this.dashes = 3,
  });

  /// Its centre from the control's.
  final Offset shift;

  /// The disc's radius.
  final double radius;

  /// The ring cut out of the control around the disc.
  final double clear;

  /// The ring's radius.
  final double ring;

  /// The ring's thickness.
  final double stroke;

  /// The digit's font size.
  final double textSize;

  /// How many dashes the dashed side has.
  final int dashes;

  /// [control], a path around [centre], without the room around the mark.
  Path cutFrom(Path control, {required Offset centre}) => Path.combine(
    PathOperation.difference,
    control,
    Path()..addOval(
      Rect.fromCircle(center: centre + shift, radius: radius + clear),
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is MediaOnceMark &&
      other.shift == shift &&
      other.radius == radius &&
      other.clear == clear &&
      other.ring == ring &&
      other.stroke == stroke &&
      other.textSize == textSize &&
      other.dashes == dashes;

  @override
  int get hashCode =>
      Object.hash(shift, radius, clear, ring, stroke, textSize, dashes);
}

/// The box of the speed button where the policy puts one on the row; its
/// corners and colours are the transcribe button's.
@immutable
final class MediaSpeedButtonLook {
  /// A button [size] large that takes [room] from the waveform.
  const MediaSpeedButtonLook({
    this.size = const Size(34, 24),
    this.room = 38,
    this.textSize = 12,
  });

  /// Its box.
  final Size size;

  /// What it takes from the waveform's width.
  final double room;

  /// The speed's font size.
  final double textSize;

  @override
  bool operator ==(Object other) =>
      other is MediaSpeedButtonLook &&
      other.size == size &&
      other.room == room &&
      other.textSize == textSize;

  @override
  int get hashCode => Object.hash(size, room, textSize);
}

/// How strong the parts of a voice row are drawn, as shares of their colour.
@immutable
final class MediaVoiceRowTints {
  /// The given shares.
  const MediaVoiceRowTints({
    this.rest = 0.3,
    this.clock = 0.6,
    this.button = 0.156,
    this.press = 0.2,
  });

  /// The bars not played yet, of the played ones' colour.
  final double rest;

  /// The time, of the text's colour.
  final double clock;

  /// The box of a button, of its icon's colour.
  final double button;

  /// The feedback of a press, of the pressed part's own colour.
  final double press;

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowTints &&
      other.rest == rest &&
      other.clock == clock &&
      other.button == button &&
      other.press == press;

  @override
  int get hashCode => Object.hash(rest, clock, button, press);
}

/// Where a voice row's parts are, their type and their motion, per platform.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Height | 68 | 64, and 4 with the time | 60 | 64 |
/// | Control | 44 | 44 | 44 | 48 |
/// | Width, alone | 156, the clock and the time; 252 at most | by the length, 2 s to 30 s | all 100 bars | the waveform's own |
/// | Time under the waveform | 12 | 13 | 12 | 14 |
/// | Unlistened dot | 6, 3 after the time | 4, 5 after | 7, 5 after | 8, 6 after |
/// | Level | [MediaLevelLook.spectrum] | [MediaLevelLook.swelling] | [MediaLevelLook.wandering] | none |
/// | Play to pause | [MediaPlayMorph] | the status control's own | the same | the same |
/// | Bars of a sent item | come in from the start: 600 ms, 125 ms later | there at once | the same | the same |
///
/// Horizontal values count from the media block, which the bubble insets.
@immutable
final class MediaVoiceRowLook {
  /// A look of the given parts.
  const MediaVoiceRowLook({
    required this.metrics,
    required this.width,
    required this.dot,
    this.clockSize = 12,
    this.timeGrowth,
    this.once = const MediaOnceMark(),
    this.speed = const MediaSpeedButtonLook(),
    this.tints = const MediaVoiceRowTints(),
    this.level,
    this.morph,
    this.motion = const MediaWaveformMotion(),
  });

  /// See the table.
  static const MediaVoiceRowLook android = MediaVoiceRowLook(
    metrics: MediaVoiceRowMetrics(
      height: 68,
      control: Rect.fromLTWH(10, 8, 44, 44),
      waveformLeft: 66,
      waveformTop: 15,
      waveformTrailing: 9,
      seekOutset: 7,
      clock: Offset(63, 39.5),
      buttonTop: 11,
      buttonTrailing: 9,
    ),
    width: MediaVoiceRowWidth.text(),
    dot: MediaUnlistenedDot(diameter: 6, gap: 3),
    level: MediaLevelLook.spectrum(),
    morph: MediaPlayMorph(),
    motion: MediaWaveformMotion(
      appearDelay: Duration(milliseconds: 125),
      appear: Duration(milliseconds: 600),
      appearCurve: Cubic(0.23, 1, 0.32, 1),
    ),
  );

  /// See the table.
  static const MediaVoiceRowLook ios = MediaVoiceRowLook(
    metrics: MediaVoiceRowMetrics(
      height: 64,
      control: Rect.fromLTWH(10, 10, 44, 44),
      waveformLeft: 64,
      waveformTop: 14,
      waveformTrailing: 13,
      clock: Offset(63, 35),
      buttonTop: 7,
      buttonTrailing: 7,
    ),
    width: MediaVoiceRowWidth.length(),
    clockSize: 13,
    timeGrowth: MediaFileTimeGrowth(reserve: 0, wrapGrowth: 4, inlineGrowth: 4),
    dot: MediaUnlistenedDot(diameter: 4, gap: 5),
    level: MediaLevelLook.swelling(),
  );

  /// See the table.
  static const MediaVoiceRowLook desktop = MediaVoiceRowLook(
    metrics: MediaVoiceRowMetrics(
      height: 60,
      control: Rect.fromLTWH(12, 8, 44, 44),
      waveformLeft: 67,
      waveformTop: 10.5,
      waveformTrailing: 9,
      clock: Offset(67, 34),
      buttonTop: 8,
      buttonTrailing: 10,
    ),
    width: MediaVoiceRowWidth.bars(least: 268, most: 430),
    dot: MediaUnlistenedDot(diameter: 7, gap: 5),
    level: MediaLevelLook.wandering(),
  );

  /// See the table.
  static const MediaVoiceRowLook web = MediaVoiceRowLook(
    metrics: MediaVoiceRowMetrics(
      height: 64,
      control: Rect.fromLTWH(12, 8, 48, 48),
      waveformLeft: 73,
      waveformTop: 9.5,
      waveformTrailing: 8,
      clock: Offset(72, 35.5),
      buttonTop: 9.5,
      buttonTrailing: 8,
    ),
    width: MediaVoiceRowWidth.bars(),
    clockSize: 14,
    dot: MediaUnlistenedDot(diameter: 8, gap: 6),
  );

  /// Where the parts are.
  final MediaVoiceRowMetrics metrics;

  /// How wide a row alone in its message is.
  final MediaVoiceRowWidth width;

  /// The time line's font size.
  final double clockSize;

  /// How the last row grows for the message's time; null keeps its height.
  final MediaFileTimeGrowth? timeGrowth;

  /// The mark of an item nobody heard yet.
  final MediaUnlistenedDot dot;

  /// The mark of an item heard once.
  final MediaOnceMark once;

  /// The speed button.
  final MediaSpeedButtonLook speed;

  /// How strong each part is drawn.
  final MediaVoiceRowTints tints;

  /// What moves behind the control, or null for nothing.
  final MediaLevelLook? level;

  /// How the play glyph turns into the pause glyph, or null for the status
  /// control's own change of icons.
  final MediaPlayMorph? morph;

  /// How the waveform moves.
  final MediaWaveformMotion motion;

  /// This look with some parts replaced; [timeGrowth], [level] and [morph]
  /// are cleared with [replaceTimeGrowth], [replaceLevel] and
  /// [replaceMorph].
  MediaVoiceRowLook copyWith({
    MediaVoiceRowMetrics? metrics,
    MediaVoiceRowWidth? width,
    double? clockSize,
    MediaFileTimeGrowth? timeGrowth,
    bool replaceTimeGrowth = false,
    MediaUnlistenedDot? dot,
    MediaOnceMark? once,
    MediaSpeedButtonLook? speed,
    MediaVoiceRowTints? tints,
    MediaLevelLook? level,
    bool replaceLevel = false,
    MediaPlayMorph? morph,
    bool replaceMorph = false,
    MediaWaveformMotion? motion,
  }) => MediaVoiceRowLook(
    metrics: metrics ?? this.metrics,
    width: width ?? this.width,
    clockSize: clockSize ?? this.clockSize,
    timeGrowth: replaceTimeGrowth ? timeGrowth : timeGrowth ?? this.timeGrowth,
    dot: dot ?? this.dot,
    once: once ?? this.once,
    speed: speed ?? this.speed,
    tints: tints ?? this.tints,
    level: replaceLevel ? level : level ?? this.level,
    morph: replaceMorph ? morph : morph ?? this.morph,
    motion: motion ?? this.motion,
  );

  List<Object?> get _values => [
    metrics,
    width,
    clockSize,
    timeGrowth,
    dot,
    once,
    speed,
    tints,
    level,
    morph,
    motion,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowLook && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}
