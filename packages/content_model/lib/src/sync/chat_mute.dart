import 'package:meta/meta.dart';

/// Whether a chat's notifications are off, and until when.
///
/// [until] is null for notifications on; [forever] mutes until the date a
/// server stores for "for good" (the largest 32-bit Unix second), so a
/// server that keeps a date keeps that one.
@immutable
final class ChatMute {
  /// Muted until [until]; a date in the past reads as unmuted.
  const ChatMute.until(DateTime this.until);

  /// Notifications on.
  const ChatMute.off() : until = null;

  /// Muted for [duration] from [now].
  factory ChatMute.forDuration(Duration duration, {required DateTime now}) =>
      ChatMute.until(now.toUtc().add(duration));

  /// Muted for good.
  static final ChatMute forever = ChatMute.until(foreverDate);

  /// The date that stands for "for good": 2^31 − 1 Unix seconds.
  static final DateTime foreverDate = DateTime.fromMillisecondsSinceEpoch(
    0x7fffffff * 1000,
    isUtc: true,
  );

  /// When notifications come back on; null when they are on.
  final DateTime? until;

  /// Whether notifications are off at [now].
  bool mutedAt(DateTime now) => switch (until) {
    final until? => until.isAfter(now),
    null => false,
  };

  /// Whether this mutes for good.
  bool get isForever =>
      until?.millisecondsSinceEpoch == foreverDate.millisecondsSinceEpoch;

  @override
  bool operator ==(Object other) =>
      other is ChatMute &&
      other.until?.microsecondsSinceEpoch == until?.microsecondsSinceEpoch;

  @override
  int get hashCode => until?.microsecondsSinceEpoch.hashCode ?? 0;

  @override
  String toString() => switch (until) {
    null => 'ChatMute.off',
    _ when isForever => 'ChatMute.forever',
    final until => 'ChatMute.until($until)',
  };
}
