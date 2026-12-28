import 'package:chrome_foundation/chrome_foundation.dart' show MediaStrings;
import 'package:content_model/content_model.dart'
    show MediaItem, MusicNameSource, MusicPolicy;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart';
import 'package:message_media/src/policy/media_file_text.dart';
import 'package:message_media/src/policy/row/media_audio_row_look.dart';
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
    this.clockGap = 8,
    this.buffered = true,
    this.thickness = 2,
    this.thumbRadius = 6,
    this.heldThumbRadius = 8,
    this.thumbGrows = const Duration(milliseconds: 120),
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

  /// The gap between the clock and the bar, [besideClock].
  final double clockGap;

  /// Whether the buffered share shows.
  final bool buffered;

  /// The bar's thickness.
  final double thickness;

  /// The radius of the thumb; zero for none.
  final double thumbRadius;

  /// The radius of the thumb while it is held.
  final double heldThumbRadius;

  /// How long the thumb takes from the one radius to the other.
  final Duration thumbGrows;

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
    double? clockGap,
    bool? buffered,
    double? thickness,
    double? thumbRadius,
    double? heldThumbRadius,
    Duration? thumbGrows,
    double? touchHeight,
    Duration? swap,
    double? swapScale,
  }) => MediaSeekLine(
    seek: seek ?? this.seek,
    shown: shown ?? this.shown,
    besideClock: besideClock ?? this.besideClock,
    clockGap: clockGap ?? this.clockGap,
    buffered: buffered ?? this.buffered,
    thickness: thickness ?? this.thickness,
    thumbRadius: thumbRadius ?? this.thumbRadius,
    heldThumbRadius: heldThumbRadius ?? this.heldThumbRadius,
    thumbGrows: thumbGrows ?? this.thumbGrows,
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
      other.clockGap == clockGap &&
      other.buffered == buffered &&
      other.thickness == thickness &&
      other.thumbRadius == thumbRadius &&
      other.heldThumbRadius == heldThumbRadius &&
      other.thumbGrows == thumbGrows &&
      other.touchHeight == touchHeight &&
      other.swap == swap &&
      other.swapScale == swapScale;

  @override
  int get hashCode => Object.hash(
    MediaSeekLine,
    seek,
    shown,
    besideClock,
    clockGap,
    buffered,
    thickness,
    thumbRadius,
    heldThumbRadius,
    thumbGrows,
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
    this.look = const MediaAudioRowLook(),
    this.words = const MediaAudioWords(),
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
    look: MediaAudioRowLook(
      // A control 12 from the bubble's edge as a file's, three lines beside
      // it, and 6 less at each side shared with another row.
      metrics: MediaFileRowMetrics(
        height: 78,
        leading: Rect.fromLTWH(10, 11, 44, 44),
        textLeft: 63,
        trailingPadding: 41,
        nameTop: 11,
        infoTop: 33,
        linkTop: 55,
      ),
      groupedMetrics: MediaFileRowMetrics(
        height: 66,
        leading: Rect.fromLTWH(10, 5, 44, 44),
        textLeft: 63,
        trailingPadding: 41,
        nameTop: 5,
        infoTop: 27,
        linkTop: 49,
      ),
      text: MediaFileText(
        nameSize: 16,
        nameWeight: FontWeight.w500,
        infoSize: 15,
      ),
      timeSize: 12,
      minWidth: 270,
      timeGrowth: MediaFileTimeGrowth(
        reserve: 86,
        wrapGrowth: 14,
        inlineGrowth: 0,
      ),
      elidesMiddle: false,
      coverScrim: Color(0x64000000),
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
    look: MediaAudioRowLook(coverScrim: Color(0x54000000)),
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
        holdsAtPress: true,
        live: true,
        pauses: true,
      ),
      shown: MediaSeekLineShown.started,
      besideClock: true,
    ),
    look: MediaAudioRowLook(
      metrics: MediaFileRowMetrics(
        height: 64,
        leading: Rect.fromLTWH(12, 8, 48, 48),
        textLeft: 72,
        trailingPadding: 10,
        placement: MediaFileTextPlacement.centredOnLeading,
      ),
      groupedMetrics: MediaFileRowMetrics(
        height: 56,
        leading: Rect.fromLTWH(12, 4, 48, 48),
        textLeft: 72,
        trailingPadding: 10,
        placement: MediaFileTextPlacement.centredOnLeading,
      ),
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

  /// The row's geometry and type, where they are not the file row's.
  final MediaAudioRowLook look;

  /// What the row calls a track that does not say what it is.
  final MediaAudioWords words;

  /// The name line of [item]: its title, or performer and title on one line
  /// where [music] joins them; the file's name, the host's word or the
  /// file's kind for a track without one.
  String nameOf(MediaItem item, MediaStrings strings) {
    final title = music.titleOf(item)?.text ?? words.unknownTitle;
    final performer = switch (music.performerOf(item)) {
      (source: MusicNameSource.performer, :final text) => text,
      _ => null,
    };
    final parts = switch (music.nameSeparator) {
      null => [?title],
      _ => [?performer, ?title],
    };
    return parts.isEmpty
        ? strings.fileKind
        : parts.join(music.nameSeparator ?? '');
  }

  /// The line under the name of [item] at rest.
  String infoOf(MediaItem item, MediaStrings strings) {
    final size = switch (item.descriptor.byteSize) {
      final bytes? => strings.size(bytes),
      null => null,
    };
    return switch (info) {
      MediaAudioInfo.performer => _performerOf(item) ?? size ?? '',
      MediaAudioInfo.lengthAndSize => [
        if (item.descriptor.duration case final total?)
          MediaRowClock(
            padsMinutes: clock?.padsMinutes ?? false,
          ).textOf(const MediaPlaybackState.idle(), total: total),
        ?size,
      ].join(lengthAndSizeSeparator),
    };
  }

  /// Whether [infoOf] tells [item]'s size, so the bytes that came take its
  /// place while the item downloads.
  bool infoTellsSize(MediaItem item) => switch (info) {
    MediaAudioInfo.performer => _performerOf(item) == null,
    MediaAudioInfo.lengthAndSize => true,
  };

  /// Whether the clock has the info line's place for an item in [state].
  bool clockReplacesInfo(MediaPlaybackState state) =>
      clock != null &&
      !timeLine &&
      switch (seekLine) {
        final line? => line.shows(state),
        null => state is MediaPlaybackState$Active,
      };

  String? _performerOf(MediaItem item) => switch (music.performerOf(item)) {
    (source: MusicNameSource.performer, :final text) => text,
    (source: MusicNameSource.unknown, text: _) => words.unknownPerformer,
    _ => null,
  };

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
    MediaAudioRowLook? look,
    MediaAudioWords? words,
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
    look: look ?? this.look,
    words: words ?? this.words,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaAudioRowPolicy &&
      identical(other.music, music) &&
      other.info == info &&
      other.needsWholeFile == needsWholeFile &&
      other.clock == clock &&
      other.timeLine == timeLine &&
      other.lengthAndSizeSeparator == lengthAndSizeSeparator &&
      other.seekLine == seekLine &&
      other.cover == cover &&
      other.look == look &&
      other.words == words;

  @override
  int get hashCode => Object.hash(
    MediaAudioRowPolicy,
    music,
    info,
    needsWholeFile,
    clock,
    timeLine,
    lengthAndSizeSeparator,
    seekLine,
    cover,
    look,
    words,
  );
}
