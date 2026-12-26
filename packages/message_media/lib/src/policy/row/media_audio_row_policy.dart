import 'package:content_model/content_model.dart' show MusicPolicy;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_row_clock.dart';
import 'package:message_media/src/policy/row/media_row_seek.dart';

/// What the line under an audio row's name says.
enum MediaAudioInfo {
  /// The performer, or what stands for a missing one.
  performer,

  /// How long the track is and how many bytes; while the item is a slot's,
  /// the clock.
  lengthAndSize,
}

/// While what a seek line shows.
enum MediaSeekLineShown {
  /// While its item is a slot's: loading, playing or paused.
  active,

  /// The same, but a paused one only when it is past its start.
  started,
}

/// The seek line of an audio row: a thin bar with the played and the
/// buffered share, in the place of the info line.
@immutable
final class MediaSeekLine {
  /// A seek line moved by [seek].
  const MediaSeekLine({
    required this.seek,
    this.shown = MediaSeekLineShown.active,
    this.besideClock = false,
    this.buffered = true,
    this.thickness = 2,
    this.thumbRadius = 6,
    this.heldThumbRadius = 8,
    this.touchHeight = 30,
    this.swap = Duration.zero,
    this.swapScale = 1,
  });

  /// How the user moves the position on it.
  final MediaRowSeek seek;

  /// While what it shows.
  final MediaSeekLineShown shown;

  /// Whether the clock keeps the start of the info line and the bar the rest
  /// of it, rather than the bar all of it.
  final bool besideClock;

  /// Whether the buffered share shows.
  final bool buffered;

  /// The bar's thickness.
  final double thickness;

  /// The radius of the thumb; zero for none.
  final double thumbRadius;

  /// The radius of the thumb while it is held.
  final double heldThumbRadius;

  /// The height that answers the pointer, around the bar's middle.
  final double touchHeight;

  /// How long the info line and the bar take to change places.
  final Duration swap;

  /// The scale the info line leaves to and comes from as they change.
  final double swapScale;

  /// Whether the bar shows for an item in [state].
  bool shows(MediaPlaybackState state) => switch (state) {
    MediaPlaybackState$Active(:final phase, :final position) =>
      shown == MediaSeekLineShown.active ||
          phase != MediaPlaybackPhase.paused ||
          position > Duration.zero,
    MediaPlaybackState$Idle() || MediaPlaybackState$Queued() => false,
  };

  /// This line with some parts replaced.
  MediaSeekLine copyWith({
    MediaRowSeek? seek,
    MediaSeekLineShown? shown,
    bool? besideClock,
    bool? buffered,
    double? thickness,
    double? thumbRadius,
    double? heldThumbRadius,
    double? touchHeight,
    Duration? swap,
    double? swapScale,
  }) => MediaSeekLine(
    seek: seek ?? this.seek,
    shown: shown ?? this.shown,
    besideClock: besideClock ?? this.besideClock,
    buffered: buffered ?? this.buffered,
    thickness: thickness ?? this.thickness,
    thumbRadius: thumbRadius ?? this.thumbRadius,
    heldThumbRadius: heldThumbRadius ?? this.heldThumbRadius,
    touchHeight: touchHeight ?? this.touchHeight,
    swap: swap ?? this.swap,
    swapScale: swapScale ?? this.swapScale,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaSeekLine &&
      other.seek == seek &&
      other.shown == shown &&
      other.besideClock == besideClock &&
      other.buffered == buffered &&
      other.thickness == thickness &&
      other.thumbRadius == thumbRadius &&
      other.heldThumbRadius == heldThumbRadius &&
      other.touchHeight == touchHeight &&
      other.swap == swap &&
      other.swapScale == swapScale;

  @override
  int get hashCode => Object.hash(
    MediaSeekLine,
    seek,
    shown,
    besideClock,
    buffered,
    thickness,
    thumbRadius,
    heldThumbRadius,
    touchHeight,
    swap,
    swapScale,
  );
}

/// The values of the audio form of the file row, per platform;
/// `MediaRowPolicy` has the table.
@immutable
final class MediaAudioRowPolicy {
  /// An audio row of the given parts.
  const MediaAudioRowPolicy({
    required this.music,
    required this.info,
    this.needsWholeFile = false,
    this.clock,
    this.timeLine = false,
    this.lengthAndSizeSeparator = ', ',
    this.seekLine,
    this.cover = true,
  });

  /// Android's; see `MediaRowPolicy`.
  static const MediaAudioRowPolicy android = MediaAudioRowPolicy(
    music: MusicPolicy.android,
    info: MediaAudioInfo.performer,
    clock: MediaRowClock(
      idle: MediaClockForm.elapsedOfTotal,
      active: MediaClockForm.elapsedOfTotal,
    ),
    timeLine: true,
    seekLine: MediaSeekLine(
      seek: MediaRowSeek(reach: MediaSeekReach.active, taps: true),
      swap: Duration(milliseconds: 100),
      swapScale: 0.7,
    ),
  );

  /// iOS's; see `MediaRowPolicy`.
  static const MediaAudioRowPolicy ios = MediaAudioRowPolicy(
    music: MusicPolicy.ios,
    info: MediaAudioInfo.performer,
  );

  /// The desktop's; see `MediaRowPolicy`.
  static const MediaAudioRowPolicy desktop = MediaAudioRowPolicy(
    music: MusicPolicy.desktop,
    info: MediaAudioInfo.lengthAndSize,
    clock: MediaRowClock(active: MediaClockForm.elapsedOfTotal),
  );

  /// The web's; see `MediaRowPolicy`.
  static const MediaAudioRowPolicy web = MediaAudioRowPolicy(
    music: MusicPolicy.web,
    info: MediaAudioInfo.lengthAndSize,
    clock: MediaRowClock(),
    lengthAndSizeSeparator: ' • ',
    seekLine: MediaSeekLine(
      seek: MediaRowSeek(
        reach: MediaSeekReach.active,
        taps: true,
        live: true,
        pauses: true,
      ),
      shown: MediaSeekLineShown.started,
      besideClock: true,
    ),
  );

  /// What the track is called and where its cover comes from.
  final MusicPolicy music;

  /// What the line under the name says.
  final MediaAudioInfo info;

  /// Whether a track plays only when all of it is here: until then its
  /// control offers the download. No preset does; a host that does not
  /// stream (a setting, an encrypted chat) sets it.
  final bool needsWholeFile;

  /// The row's time, or null when it shows none.
  final MediaRowClock? clock;

  /// Whether [clock] has a third line of its own under the info line, rather
  /// than the info line's place while the item is a slot's.
  final bool timeLine;

  /// What stands between the length and the size of
  /// [MediaAudioInfo.lengthAndSize].
  final String lengthAndSizeSeparator;

  /// The seek line, or null when the row has none.
  final MediaSeekLine? seekLine;

  /// Whether a track's cover fills the control, under the row's scrim.
  final bool cover;

  /// This policy with some parts replaced; [clock] and [seekLine] are
  /// cleared with [replaceClock] and [replaceSeekLine].
  MediaAudioRowPolicy copyWith({
    MusicPolicy? music,
    MediaAudioInfo? info,
    bool? needsWholeFile,
    MediaRowClock? clock,
    bool replaceClock = false,
    bool? timeLine,
    String? lengthAndSizeSeparator,
    MediaSeekLine? seekLine,
    bool replaceSeekLine = false,
    bool? cover,
  }) => MediaAudioRowPolicy(
    music: music ?? this.music,
    info: info ?? this.info,
    needsWholeFile: needsWholeFile ?? this.needsWholeFile,
    clock: replaceClock ? clock : clock ?? this.clock,
    timeLine: timeLine ?? this.timeLine,
    lengthAndSizeSeparator:
        lengthAndSizeSeparator ?? this.lengthAndSizeSeparator,
    seekLine: replaceSeekLine ? seekLine : seekLine ?? this.seekLine,
    cover: cover ?? this.cover,
  );
}
