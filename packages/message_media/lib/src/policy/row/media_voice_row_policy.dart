import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeWidthClass;
import 'package:content_model/content_model.dart' show Waveform;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_row_clock.dart';
import 'package:message_media/src/policy/row/media_row_seek.dart';
import 'package:message_media/src/policy/row/media_row_speed.dart';
import 'package:message_media/src/policy/row/media_voice_row_look.dart';
import 'package:message_media/src/policy/row/media_voice_row_slots.dart';

/// Which of the peaks a bar stands for gives its height.
enum MediaWaveformPick {
  /// The first.
  first,

  /// The loudest.
  loudest,

  /// The loudest, a peak on the border of two bars counting for the one it
  /// is more in; a recording of fewer peaks than fit has a bar for each.
  loudestCarried,
}

/// How a bar's height follows its peak.
enum MediaWaveformRise {
  /// From the least height to the greatest, in even steps.
  even,

  /// The same, in whole units.
  whole,

  /// From nothing to the greatest, never under the least.
  floored,

  /// From nothing to the greatest, the round ends taken off; a bar that
  /// leaves no more than its own width is a dot of the least height.
  trimmed,
}

/// How the played colour moves over the bars.
enum MediaWaveformFill {
  /// A straight edge through them.
  cut,

  /// Bar by bar, each blending over.
  blend,
}

/// How the waveform of a voice message that is heard once stands in its row:
/// it is never played there, so nothing of it is told apart as played.
enum MediaOnceWaveform {
  /// As any other's: in the colour of what is left once it was heard.
  asOthers,

  /// All of it in the colour of what was played.
  filled,

  /// The same, the recording starting at the end: the bars that go first as
  /// it plays are the last.
  filledReversed;

  /// Whether all of it has the colour of what was played.
  bool get isFilled => this != asOthers;

  /// Whether the recording starts at the end.
  bool get isReversed => this == filledReversed;

  /// The peaks of [waveform] in the order they stand in.
  Waveform? orderOf(Waveform? waveform) => switch (waveform) {
    final waveform? when isReversed => Waveform.fromPeaks(
      waveform.peaks.reversed.toList(),
    ),
    _ => waveform,
  };
}

/// What a bar of full height stands for.
enum MediaWaveformScale {
  /// The loudest a recording can be.
  full,

  /// The loudest peak of this recording, so a quiet one fills its height.
  loudestOfItem,
}

/// How wide a waveform is, from its shortest item to its longest.
typedef MediaWaveformExtent = ({double min, double max});

/// The waveform's bars: their sizes, and how the peaks are gathered into
/// them.
@immutable
final class MediaWaveformBars {
  /// Bars [width] wide with [gap] between, [minHeight] to [maxHeight] high.
  const MediaWaveformBars({
    required this.width,
    required this.gap,
    required this.minHeight,
    required this.maxHeight,
    this.pick = MediaWaveformPick.loudest,
    this.scale = MediaWaveformScale.full,
    this.rise = MediaWaveformRise.even,
    this.fill = MediaWaveformFill.cut,
    this.cutOverrun = 0,
    this.radius = 1,
    this.standsOnBase = false,
    this.maxCount,
    this.extent,
    this.compactExtent,
  }) : assert(width > 0 && gap >= 0, 'A bar takes room.'),
       assert(maxHeight >= minHeight, 'A loud bar is not lower.');

  /// A bar's width.
  final double width;

  /// The room between two bars.
  final double gap;

  /// The height of a silent bar.
  final double minHeight;

  /// The height of the loudest bar, and of the waveform.
  final double maxHeight;

  /// Which peak a bar shows.
  final MediaWaveformPick pick;

  /// What [maxHeight] stands for.
  final MediaWaveformScale scale;

  /// How a bar's height follows its peak.
  final MediaWaveformRise rise;

  /// How the played colour moves over the bars.
  final MediaWaveformFill fill;

  /// How far past the waveform's end a [MediaWaveformFill.cut] runs.
  final double cutOverrun;

  /// The radius of a bar's corners.
  final double radius;

  /// Whether bars stand on one line rather than reach both ways from a
  /// middle one.
  final bool standsOnBase;

  /// The most bars drawn, or null for as many as fit.
  final int? maxCount;

  /// The waveform's own width by its item's length, or null when it takes
  /// the room its row leaves.
  final MediaWaveformExtent? extent;

  /// [extent] in a compact window, or null for the same.
  final MediaWaveformExtent? compactExtent;

  /// The waveform's own width in a window of [width], or null.
  MediaWaveformExtent? extentIn(ChromeWidthClass width) =>
      width == ChromeWidthClass.compact ? compactExtent ?? extent : extent;

  /// The width of an item [length] long where the waveform has its own, or
  /// null: a minute is the widest.
  double? widthOf(Duration length, ChromeWidthClass window) =>
      switch (extentIn(window)) {
        final own? =>
          (length.inMilliseconds / Duration.millisecondsPerMinute * own.max)
              .clamp(own.min, own.max),
        null => null,
      };

  /// From the start of one bar to the start of the next.
  double get step => width + gap;

  /// How many bars fit in [available], the room after each counted.
  int countIn(double available) {
    final fits = available <= 0 ? 0 : available ~/ step;
    final most = maxCount;
    return most != null && fits > most ? most : fits;
  }

  /// The height of a bar for [peak], where [loudest] is the loudest one.
  double heightOf(int peak, {required int loudest}) {
    final span = maxHeight - minHeight;
    switch (rise) {
      case MediaWaveformRise.even:
        return minHeight + (loudest == 0 ? 0 : span * peak / loudest);
      case MediaWaveformRise.whole:
        final norm = loudest + 1;
        return minHeight + (peak * span + norm ~/ 2) ~/ norm;
      case MediaWaveformRise.floored:
        final norm = loudest + 1;
        final height = (peak * span + norm / 2) / norm;
        return height < minHeight ? minHeight : height;
      case MediaWaveformRise.trimmed:
        final height = loudest == 0 ? 0.0 : maxHeight * peak / loudest;
        return height - 1.5 * width <= width ? minHeight : height - width;
    }
  }

  /// These bars with some parts replaced.
  MediaWaveformBars copyWith({
    double? width,
    double? gap,
    double? minHeight,
    double? maxHeight,
    MediaWaveformPick? pick,
    MediaWaveformScale? scale,
    MediaWaveformRise? rise,
    MediaWaveformFill? fill,
    double? cutOverrun,
    double? radius,
    bool? standsOnBase,
    int? maxCount,
    MediaWaveformExtent? extent,
    MediaWaveformExtent? compactExtent,
  }) => MediaWaveformBars(
    width: width ?? this.width,
    gap: gap ?? this.gap,
    minHeight: minHeight ?? this.minHeight,
    maxHeight: maxHeight ?? this.maxHeight,
    pick: pick ?? this.pick,
    scale: scale ?? this.scale,
    rise: rise ?? this.rise,
    fill: fill ?? this.fill,
    cutOverrun: cutOverrun ?? this.cutOverrun,
    radius: radius ?? this.radius,
    standsOnBase: standsOnBase ?? this.standsOnBase,
    maxCount: maxCount ?? this.maxCount,
    extent: extent ?? this.extent,
    compactExtent: compactExtent ?? this.compactExtent,
  );

  List<Object?> get _values => [
    width,
    gap,
    minHeight,
    maxHeight,
    pick,
    scale,
    rise,
    fill,
    cutOverrun,
    radius,
    standsOnBase,
    maxCount,
    extent,
    compactExtent,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaWaveformBars && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}

/// What the live level behind a playing control follows.
enum MediaLevelSource {
  /// Nothing: there is no level.
  none,

  /// The spectrum of the sound that plays.
  spectrum,

  /// The loudest sample of the sound that plays.
  peak,

  /// The recording's waveform at the position.
  waveform,
}

/// The live level behind the control while its item plays.
@immutable
final class MediaRowLevel {
  /// A level from [source], taken at most every [interval] and shown [delay]
  /// later.
  const MediaRowLevel(
    this.source, {
    this.interval = Duration.zero,
    this.delay = Duration.zero,
  });

  /// What it follows.
  final MediaLevelSource source;

  /// The least time between two levels; one that comes sooner is left out.
  /// Zero takes each: a player tells its own a set time apart already.
  final Duration interval;

  /// How long after a reading it shows, so it meets the sound as heard.
  final Duration delay;

  @override
  bool operator ==(Object other) =>
      other is MediaRowLevel &&
      other.source == source &&
      other.interval == interval &&
      other.delay == delay;

  @override
  int get hashCode => Object.hash(source, interval, delay);
}

/// The values of the voice row, per platform; `MediaRowPolicy` has the
/// table.
@immutable
final class MediaVoiceRowPolicy {
  /// A voice row of the given parts.
  const MediaVoiceRowPolicy({
    required this.needsWholeFile,
    required this.clock,
    required this.bars,
    required this.seek,
    required this.speed,
    this.touchSeek,
    this.level = const MediaRowLevel(MediaLevelSource.none),
    this.look = MediaVoiceRowLook.android,
    this.once = MediaOnceWaveform.asOthers,
    this.slots = const MediaVoiceRowSlots(),
  });

  /// Android's; see `MediaRowPolicy`.
  static const MediaVoiceRowPolicy android = MediaVoiceRowPolicy(
    needsWholeFile: true,
    clock: MediaRowClock(padsMinutes: true),
    bars: MediaWaveformBars(
      width: 2,
      gap: 1,
      minHeight: 2,
      maxHeight: 16,
      pick: MediaWaveformPick.first,
      cutOverrun: 2,
    ),
    seek: MediaRowSeek(
      reach: MediaSeekReach.always,
      grip: MediaSeekGrip.fromPress,
      // A fifth of a centimetre.
      slop: 12.6,
    ),
    speed: MediaRowSpeed(
      tap: MediaSpeedTap.cycle,
      menu: MediaSpeedMenuTrigger.longPress,
      tells: true,
    ),
    level: MediaRowLevel(
      MediaLevelSource.spectrum,
      delay: Duration(milliseconds: 130),
    ),
    look: MediaVoiceRowLook.android,
    once: MediaOnceWaveform.filledReversed,
  );

  /// iOS's; see `MediaRowPolicy`.
  static const MediaVoiceRowPolicy ios = MediaVoiceRowPolicy(
    needsWholeFile: true,
    clock: MediaRowClock(
      active: MediaClockForm.remaining,
      refresh: Duration(milliseconds: 500),
    ),
    bars: MediaWaveformBars(
      width: 2,
      gap: 2,
      minHeight: 2,
      maxHeight: 18,
      scale: MediaWaveformScale.loudestOfItem,
      rise: MediaWaveformRise.trimmed,
      fill: MediaWaveformFill.blend,
      standsOnBase: true,
    ),
    seek: MediaRowSeek(
      reach: MediaSeekReach.active,
      grip: MediaSeekGrip.fromTaken,
    ),
    speed: MediaRowSpeed(
      tap: MediaSpeedTap.cycle,
      menu: MediaSpeedMenuTrigger.longPress,
      tells: true,
    ),
    level: MediaRowLevel(MediaLevelSource.peak),
    look: MediaVoiceRowLook.ios,
    once: MediaOnceWaveform.filled,
  );

  /// The desktop's; see `MediaRowPolicy`.
  static const MediaVoiceRowPolicy desktop = MediaVoiceRowPolicy(
    needsWholeFile: false,
    clock: MediaRowClock(
      active: MediaClockForm.elapsedOfTotal,
      showsTransfer: true,
    ),
    bars: MediaWaveformBars(
      width: 2,
      gap: 1,
      minHeight: 3,
      maxHeight: 17,
      pick: MediaWaveformPick.loudestCarried,
      scale: MediaWaveformScale.loudestOfItem,
      rise: MediaWaveformRise.whole,
      radius: 0,
      maxCount: 100,
    ),
    seek: MediaRowSeek(
      reach: MediaSeekReach.active,
      taps: true,
      holdsAtPress: true,
      pauses: true,
      playsAfter: true,
      hoverTime: true,
      movesClock: true,
    ),
    speed: MediaRowSpeed(
      tap: MediaSpeedTap.toggle,
      menu: MediaSpeedMenuTrigger.hover,
    ),
    level: MediaRowLevel(MediaLevelSource.waveform),
    look: MediaVoiceRowLook.desktop,
  );

  /// The web's; see `MediaRowPolicy`.
  static const MediaVoiceRowPolicy web = MediaVoiceRowPolicy(
    needsWholeFile: true,
    clock: MediaRowClock(active: MediaClockForm.elapsedOfTotal),
    bars: MediaWaveformBars(
      width: 2,
      gap: 2,
      minHeight: 4,
      maxHeight: 23,
      pick: MediaWaveformPick.loudestCarried,
      scale: MediaWaveformScale.loudestOfItem,
      rise: MediaWaveformRise.floored,
      standsOnBase: true,
      extent: (min: 190, max: 256),
      compactExtent: (min: 152, max: 190),
    ),
    seek: MediaRowSeek(
      reach: MediaSeekReach.always,
      taps: true,
      holdsAtPress: true,
      live: true,
      pauses: true,
      playsAfter: true,
    ),
    touchSeek: MediaRowSeek(reach: MediaSeekReach.playing, taps: true),
    speed: MediaRowSpeed(tap: MediaSpeedTap.menu),
    look: MediaVoiceRowLook.web,
  );

  /// Whether a voice message plays only when all of it is here: until then
  /// its control offers the download.
  final bool needsWholeFile;

  /// The time under the waveform.
  final MediaRowClock clock;

  /// The waveform.
  final MediaWaveformBars bars;

  /// A seek on the waveform, by a mouse where [touchSeek] is set.
  final MediaRowSeek seek;

  /// The same by a finger or a pen, or null when every pointer is alike.
  final MediaRowSeek? touchSeek;

  /// The speed button.
  final MediaRowSpeed speed;

  /// What moves behind the control while it plays.
  final MediaRowLevel level;

  /// Where the row's parts are, their type and their motion.
  final MediaVoiceRowLook look;

  /// How the waveform of an item heard once stands in its row, and on the
  /// surface it is heard on.
  final MediaOnceWaveform once;

  /// The builders a host puts in place of single parts.
  final MediaVoiceRowSlots slots;

  /// The seek of a pointer of [input].
  MediaRowSeek seekBy(ChromeInputClass input) =>
      input == ChromeInputClass.touch ? touchSeek ?? seek : seek;

  /// This policy with some parts replaced; [touchSeek] is cleared with
  /// [replaceTouchSeek].
  MediaVoiceRowPolicy copyWith({
    bool? needsWholeFile,
    MediaRowClock? clock,
    MediaWaveformBars? bars,
    MediaRowSeek? seek,
    MediaRowSeek? touchSeek,
    bool replaceTouchSeek = false,
    MediaRowSpeed? speed,
    MediaRowLevel? level,
    MediaVoiceRowLook? look,
    MediaOnceWaveform? once,
    MediaVoiceRowSlots? slots,
  }) => MediaVoiceRowPolicy(
    needsWholeFile: needsWholeFile ?? this.needsWholeFile,
    clock: clock ?? this.clock,
    bars: bars ?? this.bars,
    seek: seek ?? this.seek,
    touchSeek: replaceTouchSeek ? touchSeek : touchSeek ?? this.touchSeek,
    speed: speed ?? this.speed,
    level: level ?? this.level,
    look: look ?? this.look,
    once: once ?? this.once,
    slots: slots ?? this.slots,
  );

  List<Object?> get _values => [
    needsWholeFile,
    clock,
    bars,
    seek,
    touchSeek,
    speed,
    level,
    look,
    once,
    slots,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowPolicy && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}
