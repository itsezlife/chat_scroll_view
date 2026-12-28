import 'package:content_model/src/media/media_lifetime.dart';
import 'package:meta/meta.dart';

/// The time an opened item still has: it goes at [endsAt], [total] after it
/// was opened.
///
/// A plain value with no clock in it. Whoever reads it passes the time, the
/// server's as the device knows it, since the opening is dated by the server
/// for everyone but the one who opened it.
@immutable
final class MediaCountdown {
  /// A countdown of [total], above zero, that ends at [endsAt].
  const MediaCountdown({required this.endsAt, required this.total});

  /// The countdown of an item that stays for [lifetime] and was opened at
  /// [openedAt]; null for one that counts nothing.
  ///
  /// | [lifetime] | Opened at a known time | Not opened, or nobody knows when |
  /// | --- | --- | --- |
  /// | none, once | null | null |
  /// | seconds | a countdown | null |
  static MediaCountdown? of(MediaLifetime lifetime, {DateTime? openedAt}) =>
      switch (lifetime) {
        MediaLifetime$Seconds(:final seconds) when openedAt != null =>
          MediaCountdown(
            endsAt: openedAt.add(Duration(seconds: seconds)),
            total: Duration(seconds: seconds),
          ),
        _ => null,
      };

  /// When the item goes.
  final DateTime endsAt;

  /// How long it had when it was opened.
  final Duration total;

  /// How long it still has at [now], never below zero or above [total].
  Duration leftAt(DateTime now) {
    final left = endsAt.difference(now);
    if (left <= Duration.zero) return Duration.zero;
    return left > total ? total : left;
  }

  /// The share of [total] left at [now], 1 to 0.
  double shareAt(DateTime now) =>
      leftAt(now).inMicroseconds / total.inMicroseconds;

  /// The seconds left at [now] as they are told: a part of one counts whole,
  /// so 0 is only told when it is over.
  int secondsAt(DateTime now) =>
      (leftAt(now).inMicroseconds / Duration.microsecondsPerSecond).ceil();

  /// Whether it is over at [now].
  bool isOverAt(DateTime now) => !now.isBefore(endsAt);

  @override
  bool operator ==(Object other) =>
      other is MediaCountdown &&
      other.endsAt.microsecondsSinceEpoch == endsAt.microsecondsSinceEpoch &&
      other.total == total;

  @override
  int get hashCode => Object.hash(endsAt.microsecondsSinceEpoch, total);

  @override
  String toString() => 'MediaCountdown(${total.inSeconds} s, to $endsAt)';
}
