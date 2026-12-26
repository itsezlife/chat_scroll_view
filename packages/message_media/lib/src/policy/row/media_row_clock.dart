import 'package:flutter/foundation.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// Which time a row's clock tells.
enum MediaClockForm {
  /// How long the item is.
  total,

  /// How much was played, counting up.
  elapsed,

  /// How much is left, counting down.
  remaining,

  /// Both: what was played, then how long the item is.
  elapsedOfTotal,
}

/// How a row's clock reads: `m:ss`, and `h:mm:ss` from an hour on.
@immutable
final class MediaRowClock {
  /// A clock telling [idle] at rest and [active] while its item is a slot's.
  const MediaRowClock({
    this.idle = MediaClockForm.total,
    this.active = MediaClockForm.elapsed,
    this.padsMinutes = false,
    this.countsStartedSecond = false,
    this.dropsStartedSecond = false,
    this.separator = ' / ',
    this.showsTransfer = false,
    this.refresh = Duration.zero,
  });

  /// What it tells while nothing plays the item.
  final MediaClockForm idle;

  /// What it tells while the item loads, plays or is paused.
  final MediaClockForm active;

  /// Whether minutes have two digits under an hour too (`03:07`).
  final bool padsMinutes;

  /// Whether the second that runs counts as left, so a countdown starts one
  /// second above its last whole one.
  final bool countsStartedSecond;

  /// Whether what is left is told down to its last whole second, so the second
  /// before the end reads zero. Otherwise it is the length's whole seconds less
  /// those that were played.
  final bool dropsStartedSecond;

  /// What stands between the two times of [MediaClockForm.elapsedOfTotal].
  final String separator;

  /// Whether the bytes that came take the clock's place while the item
  /// downloads.
  final bool showsTransfer;

  /// How often it is told anew while playing; zero for each position the
  /// player gives.
  final Duration refresh;

  /// What stands for a length nobody knows.
  static const String unknown = '-:--';

  /// The clock of an item in [state], [total] long by its descriptor.
  String textOf(MediaPlaybackState state, {Duration? total}) => switch (state) {
    MediaPlaybackState$Active(:final position, :final duration) => _tell(
      active,
      position,
      duration ?? total,
    ),
    MediaPlaybackState$Idle() ||
    MediaPlaybackState$Queued() => _tell(idle, Duration.zero, total),
  };

  String _tell(MediaClockForm form, Duration position, Duration? total) =>
      switch (form) {
        MediaClockForm.total => _length(total),
        MediaClockForm.elapsed => _time(position),
        MediaClockForm.remaining =>
          total == null ? _time(position) : _time(_left(position, total)),
        MediaClockForm.elapsedOfTotal =>
          '${_time(position)}$separator${_length(total)}',
      };

  Duration _left(Duration position, Duration total) {
    final left = dropsStartedSecond
        ? total - position
        : Duration(seconds: total.inSeconds - position.inSeconds);
    return countsStartedSecond ? left + const Duration(seconds: 1) : left;
  }

  String _length(Duration? total) => total == null ? unknown : _time(total);

  String _time(Duration time) {
    final all = time.isNegative ? 0 : time.inSeconds;
    final hours = all ~/ Duration.secondsPerHour;
    final minutes = all ~/ Duration.secondsPerMinute % Duration.minutesPerHour;
    final seconds = '${all % Duration.secondsPerMinute}'.padLeft(2, '0');
    final pads = padsMinutes || hours > 0;
    final minute = pads ? '$minutes'.padLeft(2, '0') : '$minutes';
    return hours > 0 ? '$hours:$minute:$seconds' : '$minute:$seconds';
  }

  /// This clock with some parts replaced.
  MediaRowClock copyWith({
    MediaClockForm? idle,
    MediaClockForm? active,
    bool? padsMinutes,
    bool? countsStartedSecond,
    bool? dropsStartedSecond,
    String? separator,
    bool? showsTransfer,
    Duration? refresh,
  }) => MediaRowClock(
    idle: idle ?? this.idle,
    active: active ?? this.active,
    padsMinutes: padsMinutes ?? this.padsMinutes,
    countsStartedSecond: countsStartedSecond ?? this.countsStartedSecond,
    dropsStartedSecond: dropsStartedSecond ?? this.dropsStartedSecond,
    separator: separator ?? this.separator,
    showsTransfer: showsTransfer ?? this.showsTransfer,
    refresh: refresh ?? this.refresh,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaRowClock &&
      other.idle == idle &&
      other.active == active &&
      other.padsMinutes == padsMinutes &&
      other.countsStartedSecond == countsStartedSecond &&
      other.dropsStartedSecond == dropsStartedSecond &&
      other.separator == separator &&
      other.showsTransfer == showsTransfer &&
      other.refresh == refresh;

  @override
  int get hashCode => Object.hash(
    MediaRowClock,
    idle,
    active,
    padsMinutes,
    countsStartedSecond,
    dropsStartedSecond,
    separator,
    showsTransfer,
    refresh,
  );
}
