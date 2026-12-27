import 'dart:math' as math;
import 'dart:ui' show Color, Size;

import 'package:content_model/content_model.dart'
    show MediaItemKind, MediaLifetime;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:message_media/src/policy/row/media_round_row_look.dart';
import 'package:message_media/src/policy/row/media_round_row_slots.dart';
import 'package:message_media/src/policy/row/media_round_scan.dart';
import 'package:message_media/src/policy/row/media_row_clock.dart';
import 'package:message_media/src/policy/row/media_row_seek.dart';
import 'package:message_media/src/policy/row/media_volume_start.dart';

/// How a round video grows while it plays with sound.
///
/// Its size is the smallest of the limits given.
@immutable
final class MediaRoundGrowth {
  /// A growth to at most [maxSize], [windowMargin] less than the window's
  /// shorter side, and [widthMargin] less than the row's width.
  const MediaRoundGrowth({
    this.maxSize,
    this.windowMargin,
    this.widthMargin,
    this.underKeyboard = true,
    this.inLandscape = true,
    this.takesGutter = true,
    this.timeShift = 0,
  });

  /// The largest it gets, or null without a limit of its own.
  final double? maxSize;

  /// What the window's shorter side keeps free, or null when it is not a
  /// limit.
  final double? windowMargin;

  /// What the row's width keeps free, or null when it is not a limit.
  final double? widthMargin;

  /// Whether it grows while the keyboard is up.
  final bool underKeyboard;

  /// Whether it grows in a window wider than it is high.
  final bool inLandscape;

  /// Whether it grows over the gutter beside the row, the avatar's, instead
  /// of from the row's side.
  final bool takesGutter;

  /// How much of the growth the message's time stays behind the circle's
  /// side, where the circle took the gutter.
  final double timeShift;

  /// The size of a playing round that is [idle] at rest; never smaller.
  double sizeOf(
    double idle, {
    required Size window,
    required double rowWidth,
    bool keyboardUp = false,
  }) {
    if (keyboardUp && !underKeyboard) return idle;
    if (window.width > window.height && !inLandscape) return idle;
    final limits = [
      ?maxSize,
      if (windowMargin case final margin?) window.shortestSide - margin,
      if (widthMargin case final margin?) rowWidth - margin,
    ];
    return limits.isEmpty ? idle : math.max(idle, limits.reduce(math.min));
  }

  @override
  bool operator ==(Object other) =>
      other is MediaRoundGrowth &&
      other.maxSize == maxSize &&
      other.windowMargin == windowMargin &&
      other.widthMargin == widthMargin &&
      other.underKeyboard == underKeyboard &&
      other.inLandscape == inLandscape &&
      other.takesGutter == takesGutter &&
      other.timeShift == timeShift;

  @override
  int get hashCode => Object.hash(
    maxSize,
    windowMargin,
    widthMargin,
    underKeyboard,
    inLandscape,
    takesGutter,
    timeShift,
  );
}

/// Where a round video that has no bubble shows the message's header, such as
/// the sender's name in a group.
@immutable
final class MediaRoundHeader {
  /// On a plate of its own beside the circle, level with its top.
  const MediaRoundHeader.beside({
    this.gap = 10,
    this.maxWidth = 240,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    this.radius = 4,
    this.background = const Color(0x59000000),
  }) : isShown = true;

  const MediaRoundHeader._hidden()
    : isShown = false,
      gap = 0,
      maxWidth = 0,
      padding = EdgeInsets.zero,
      radius = 0,
      background = const Color(0x00000000);

  /// Nowhere: the avatar says whose it is.
  static const MediaRoundHeader hidden = MediaRoundHeader._hidden();

  /// Whether it shows.
  final bool isShown;

  /// Between the circle and the plate.
  final double gap;

  /// The widest the plate gets.
  final double maxWidth;

  /// Around the header on the plate.
  final EdgeInsets padding;

  /// The plate's corners.
  final double radius;

  /// The plate's colour.
  final Color background;

  @override
  bool operator ==(Object other) =>
      other is MediaRoundHeader &&
      other.isShown == isShown &&
      other.gap == gap &&
      other.maxWidth == maxWidth &&
      other.padding == padding &&
      other.radius == radius &&
      other.background == background;

  @override
  int get hashCode =>
      Object.hash(isShown, gap, maxWidth, padding, radius, background);
}

/// When the chat scrolls to the round video that plays next.
@immutable
final class MediaQueueFollow {
  /// Scrolls when the next is fewer than [withinRows] rows away and, with
  /// [bothVisible], when both show.
  const MediaQueueFollow({this.withinRows, this.bothVisible = false});

  /// Never scrolls.
  static const MediaQueueFollow never = MediaQueueFollow(withinRows: 0);

  /// Always scrolls.
  static const MediaQueueFollow always = MediaQueueFollow();

  /// How near the next must be, or null for any distance.
  final int? withinRows;

  /// Whether both rows must show.
  final bool bothVisible;

  /// Whether the chat scrolls to a next [rows] rows away.
  bool follows({
    required int rows,
    required bool fromVisible,
    required bool toVisible,
  }) {
    final near = withinRows;
    if (near != null && rows.abs() >= near) return false;
    return !bothVisible || (fromVisible && toVisible);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaQueueFollow &&
      other.withinRows == withinRows &&
      other.bothVisible == bothVisible;

  @override
  int get hashCode => Object.hash(withinRows, bothVisible);
}

/// Which silent pictures of the chat stand still while a round plays with
/// sound.
enum MediaStillness {
  /// None.
  none,

  /// The loops of the other rounds.
  rounds,

  /// Every video that plays by itself, rounds with them.
  videos,

  /// Everything that moves, animated stickers and emoji with it: those are
  /// the host's to hold.
  everything;

  /// Whether a picture of [kind] that plays by itself stands still.
  bool holds(MediaItemKind kind) => switch (this) {
    none => false,
    rounds => kind == MediaItemKind.round,
    videos || everything =>
      kind == MediaItemKind.round ||
          kind == MediaItemKind.video ||
          kind == MediaItemKind.animation,
  };
}

/// When a wait for bytes shows on a playing round.
@immutable
final class MediaRowBuffering {
  /// A wait shown after [first], and after [later] once one was shown.
  const MediaRowBuffering({
    required this.first,
    Duration? later,
    this.fadeIn = Duration.zero,
    this.fadeOut = Duration.zero,
  }) : later = later ?? first;

  /// How long the first wait of a play goes unshown.
  final Duration first;

  /// How long a later one does.
  final Duration later;

  /// How long the mark takes to come.
  final Duration fadeIn;

  /// How long it takes to go.
  final Duration fadeOut;

  @override
  bool operator ==(Object other) =>
      other is MediaRowBuffering &&
      other.first == first &&
      other.later == later &&
      other.fadeIn == fadeIn &&
      other.fadeOut == fadeOut;

  @override
  int get hashCode => Object.hash(first, later, fadeIn, fadeOut);
}

/// The values of a round video's row, per platform; `MediaRowPolicy` has the
/// table.
@immutable
final class MediaRoundRowPolicy {
  /// A round row of the given parts.
  const MediaRoundRowPolicy({
    required this.clock,
    required this.ring,
    required this.buffering,
    this.look = MediaRoundRowLook.android,
    this.scan = const MediaRoundScan(),
    this.slots = const MediaRoundRowSlots(),
    this.veilsViewOnce = true,
    this.veilFlame = true,
    this.timesViewOnce = true,
    this.growth,
    this.mutedMark = false,
    this.follow = MediaQueueFollow.never,
    this.stills = MediaStillness.none,
    this.keepsScreenOn = false,
    this.volumeStart,
    this.header = MediaRoundHeader.hidden,
  });

  /// Android's; see `MediaRowPolicy`.
  static const MediaRoundRowPolicy android = MediaRoundRowPolicy(
    clock: MediaRowClock(active: MediaClockForm.remaining, padsMinutes: true),
    ring: MediaRowSeek(
      reach: MediaSeekReach.paused,
      live: true,
      interval: Duration(milliseconds: 100),
      playsAfter: true,
      movesClock: true,
      holdsAtPress: true,
      holdsAtTouch: true,
      holdScans: true,
    ),
    buffering: MediaRowBuffering(
      first: Duration(seconds: 1),
      later: Duration.zero,
    ),
    growth: MediaRoundGrowth(
      windowMargin: 28,
      underKeyboard: false,
      inLandscape: false,
      timeShift: 0.7,
    ),
    follow: MediaQueueFollow(withinRows: 5),
    stills: MediaStillness.rounds,
    keepsScreenOn: true,
    volumeStart: MediaVolumeStart.android,
  );

  /// iOS's; see `MediaRowPolicy`.
  static const MediaRoundRowPolicy ios = MediaRoundRowPolicy(
    clock: MediaRowClock(),
    ring: MediaRowSeek(
      reach: MediaSeekReach.active,
      taps: true,
      live: true,
      playsAfter: true,
      movesClock: true,
      limit: 0.99,
    ),
    look: MediaRoundRowLook.ios,
    buffering: MediaRowBuffering(first: Duration(milliseconds: 750)),
    veilFlame: false,
    timesViewOnce: false,
    growth: MediaRoundGrowth(maxSize: 404, widthMargin: 20),
    follow: MediaQueueFollow(bothVisible: true),
    volumeStart: MediaVolumeStart.ios,
  );

  /// The desktop's; see `MediaRowPolicy`.
  static const MediaRoundRowPolicy desktop = MediaRoundRowPolicy(
    clock: MediaRowClock(
      active: MediaClockForm.remaining,
      countsStartedSecond: true,
    ),
    ring: MediaRowSeek(
      reach: MediaSeekReach.paused,
      taps: true,
      holdsAtPress: true,
    ),
    look: MediaRoundRowLook.desktop,
    buffering: MediaRowBuffering(
      first: Duration(milliseconds: 500),
      fadeIn: Duration(milliseconds: 500),
      fadeOut: Duration(milliseconds: 200),
    ),
    follow: MediaQueueFollow.always,
    stills: MediaStillness.everything,
    keepsScreenOn: true,
  );

  /// The web's; see `MediaRowPolicy`.
  static const MediaRoundRowPolicy web = MediaRoundRowPolicy(
    clock: MediaRowClock(active: MediaClockForm.remaining),
    ring: MediaRowSeek.none,
    look: MediaRoundRowLook.web,
    buffering: MediaRowBuffering(first: Duration.zero),
    mutedMark: true,
    stills: MediaStillness.videos,
    header: MediaRoundHeader.beside(),
  );

  /// The time on the picture.
  final MediaRowClock clock;

  /// A seek on the progress ring.
  final MediaRowSeek ring;

  /// When a wait for bytes shows.
  final MediaRowBuffering buffering;

  /// Its sizes, colours and times.
  final MediaRoundRowLook look;

  /// How a held side runs it, where `MediaRowSeek.holdScans` of [ring] says
  /// one does.
  final MediaRoundScan scan;

  /// The host's builders of its parts.
  final MediaRoundRowSlots slots;

  /// Whether one that goes once it is opened is covered until then, whoever
  /// sent it: a spoiler's cover that no tap takes off, over a picture that
  /// stands still.
  final bool veilsViewOnce;

  /// Whether a flame stands in the middle of a covered one that is here, as on
  /// a photo; else it is the play glyph.
  final bool veilFlame;

  /// Whether a covered one tells its length.
  final bool timesViewOnce;

  /// How it grows while it plays, or null when it keeps its size.
  final MediaRoundGrowth? growth;

  /// Whether a crossed speaker stands beside the time while it is silent.
  final bool mutedMark;

  /// When the chat scrolls to the next one.
  final MediaQueueFollow follow;

  /// What stands still in the chat while it plays.
  final MediaStillness stills;

  /// Whether the screen stays on while it plays.
  final bool keepsScreenOn;

  /// Which one a volume key starts, or null where a key does not.
  final MediaVolumeStart? volumeStart;

  /// Where the message's header goes while the round has no bubble.
  final MediaRoundHeader header;

  /// Whether an idle round of [lifetime] loops silently, where the chat
  /// lets media [autoplay].
  bool loops({required bool autoplay, required MediaLifetime lifetime}) =>
      autoplay && !veils(lifetime);

  /// Whether a round of [lifetime] is covered.
  bool veils(MediaLifetime lifetime) => veilsViewOnce && lifetime.isLimited;

  /// Whether a flame stands in the middle of a round of [lifetime] once it is
  /// here.
  bool flames(MediaLifetime lifetime) => veilFlame && veils(lifetime);

  /// This policy with some parts replaced; [growth] is cleared with
  /// [replaceGrowth], [volumeStart] with [replaceVolumeStart].
  MediaRoundRowPolicy copyWith({
    MediaRowClock? clock,
    MediaRowSeek? ring,
    MediaRowBuffering? buffering,
    MediaRoundRowLook? look,
    MediaRoundScan? scan,
    MediaRoundRowSlots? slots,
    bool? veilsViewOnce,
    bool? veilFlame,
    bool? timesViewOnce,
    MediaRoundGrowth? growth,
    bool replaceGrowth = false,
    bool? mutedMark,
    MediaQueueFollow? follow,
    MediaStillness? stills,
    bool? keepsScreenOn,
    MediaVolumeStart? volumeStart,
    bool replaceVolumeStart = false,
    MediaRoundHeader? header,
  }) => MediaRoundRowPolicy(
    clock: clock ?? this.clock,
    ring: ring ?? this.ring,
    buffering: buffering ?? this.buffering,
    look: look ?? this.look,
    scan: scan ?? this.scan,
    slots: slots ?? this.slots,
    veilsViewOnce: veilsViewOnce ?? this.veilsViewOnce,
    veilFlame: veilFlame ?? this.veilFlame,
    timesViewOnce: timesViewOnce ?? this.timesViewOnce,
    growth: replaceGrowth ? growth : growth ?? this.growth,
    mutedMark: mutedMark ?? this.mutedMark,
    follow: follow ?? this.follow,
    stills: stills ?? this.stills,
    keepsScreenOn: keepsScreenOn ?? this.keepsScreenOn,
    volumeStart: replaceVolumeStart
        ? volumeStart
        : volumeStart ?? this.volumeStart,
    header: header ?? this.header,
  );
}
