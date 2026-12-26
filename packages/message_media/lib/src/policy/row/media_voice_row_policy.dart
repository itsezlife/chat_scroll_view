import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeWidthClass;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_row_clock.dart';
import 'package:message_media/src/policy/row/media_row_seek.dart';
import 'package:message_media/src/policy/row/media_row_speed.dart';

/// Which of the peaks a bar stands for gives its height.
enum MediaWaveformPick {
  /// The first.
  first,

  /// The loudest.
  loudest,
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

  /// The height of the loudest bar.
  final double maxHeight;

  /// Which peak a bar shows.
  final MediaWaveformPick pick;

  /// What [maxHeight] stands for.
  final MediaWaveformScale scale;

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

  /// How many bars fit in [available].
  int countIn(double available) {
    final fits = available < width ? 0 : (available + gap) ~/ (width + gap);
    final most = maxCount;
    return most != null && fits > most ? most : fits;
  }

  /// These bars with some parts replaced.
  MediaWaveformBars copyWith({
    double? width,
    double? gap,
    double? minHeight,
    double? maxHeight,
    MediaWaveformPick? pick,
    MediaWaveformScale? scale,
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
    standsOnBase: standsOnBase ?? this.standsOnBase,
    maxCount: maxCount ?? this.maxCount,
    extent: extent ?? this.extent,
    compactExtent: compactExtent ?? this.compactExtent,
  );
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
  /// A level from [source], read every [interval] and shown [delay] later.
  const MediaRowLevel(
    this.source, {
    this.interval = Duration.zero,
    this.delay = Duration.zero,
  });

  /// What it follows.
  final MediaLevelSource source;

  /// The least time between two readings.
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
  });

  /// Android's; see `MediaRowPolicy`.
  static const MediaVoiceRowPolicy android = MediaVoiceRowPolicy(
    needsWholeFile: true,
    clock: MediaRowClock(padsMinutes: true),
    bars: MediaWaveformBars(
      width: 2,
      gap: 1,
      minHeight: 2,
      maxHeight: 14,
      pick: MediaWaveformPick.first,
    ),
    seek: MediaRowSeek(reach: MediaSeekReach.always),
    speed: MediaRowSpeed(
      tap: MediaSpeedTap.cycle,
      menu: MediaSpeedMenuTrigger.longPress,
      tells: true,
    ),
    level: MediaRowLevel(
      MediaLevelSource.spectrum,
      interval: Duration(milliseconds: 64),
      delay: Duration(milliseconds: 130),
    ),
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
      standsOnBase: true,
    ),
    seek: MediaRowSeek(reach: MediaSeekReach.active),
    speed: MediaRowSpeed(
      tap: MediaSpeedTap.cycle,
      menu: MediaSpeedMenuTrigger.longPress,
      tells: true,
    ),
    level: MediaRowLevel(MediaLevelSource.peak),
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
      maxCount: 100,
    ),
    seek: MediaRowSeek(
      reach: MediaSeekReach.active,
      taps: true,
      pauses: true,
      hoverTime: true,
    ),
    speed: MediaRowSpeed(
      tap: MediaSpeedTap.toggle,
      menu: MediaSpeedMenuTrigger.hover,
    ),
    level: MediaRowLevel(MediaLevelSource.waveform),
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
      extent: (min: 190, max: 256),
      compactExtent: (min: 152, max: 190),
    ),
    seek: MediaRowSeek(
      reach: MediaSeekReach.always,
      taps: true,
      live: true,
      pauses: true,
    ),
    touchSeek: MediaRowSeek(reach: MediaSeekReach.playing, taps: true),
    speed: MediaRowSpeed(tap: MediaSpeedTap.menu),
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
  }) => MediaVoiceRowPolicy(
    needsWholeFile: needsWholeFile ?? this.needsWholeFile,
    clock: clock ?? this.clock,
    bars: bars ?? this.bars,
    seek: seek ?? this.seek,
    touchSeek: replaceTouchSeek ? touchSeek : touchSeek ?? this.touchSeek,
    speed: speed ?? this.speed,
    level: level ?? this.level,
  );
}
