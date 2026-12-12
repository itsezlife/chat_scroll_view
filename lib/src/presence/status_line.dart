import 'package:chat_scroll_view/src/presence/presence_wording.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// A [UserStatus] as one line at a moment, decided without a widget, and
/// when it next reads otherwise ([nextChange]).
///
/// | Status | Line |
/// | --- | --- |
/// | not known yet | [StatusLine.unknown]: the line shows nothing |
/// | online, its until ahead on the server's clock | [StatusLine.online] |
/// | offline (or an online whose until passed), the device's today | [StatusLine.todayAt] ("last seen at 14:05") |
/// | the device's yesterday | [StatusLine.yesterdayAt] |
/// | within 365 days | [StatusLine.dateAt] ("last seen Mar 05 at 14:05") |
/// | longer ago | [StatusLine.yearDateAt] ("last seen 05.03.24 at 14:05") |
/// | a bucket | [StatusLine.recently], [StatusLine.withinWeek], [StatusLine.withinMonth], [StatusLine.longAgo] |
///
/// No phrase counts minutes or hours ("just now", "5 minutes ago"): the line
/// changes only when an online ends and at midnight, so a header re-arms one
/// timer at [nextChange], not one a minute. Days are the device's calendar
/// days, read in its zone.
@immutable
sealed class StatusLine {
  const StatusLine();

  /// Not known yet.
  const factory StatusLine.unknown() = StatusLine$Unknown;

  /// Online until [until] (device time).
  const factory StatusLine.online(DateTime until) = StatusLine$Online;

  /// Last seen today at [at] (device local time).
  const factory StatusLine.todayAt(DateTime at) = StatusLine$TodayAt;

  /// Last seen yesterday at [at].
  const factory StatusLine.yesterdayAt(DateTime at) = StatusLine$YesterdayAt;

  /// Last seen at [at], within the last 365 days.
  const factory StatusLine.dateAt(DateTime at) = StatusLine$DateAt;

  /// Last seen at [at], longer ago.
  const factory StatusLine.yearDateAt(DateTime at) = StatusLine$YearDateAt;

  /// Hidden; seen within a few days.
  const factory StatusLine.recently() = StatusLine$Recently;

  /// Hidden; seen within a week.
  const factory StatusLine.withinWeek() = StatusLine$WithinWeek;

  /// Hidden; seen within a month.
  const factory StatusLine.withinMonth() = StatusLine$WithinMonth;

  /// Hidden, or seen longer ago.
  const factory StatusLine.longAgo() = StatusLine$LongAgo;

  /// The line of [status] at [now] (device time); [serverOffset] is the
  /// server's clock minus the device's, which the status's times are on.
  factory StatusLine.of(
    UserStatus? status, {
    required DateTime now,
    Duration serverOffset = Duration.zero,
  }) {
    DateTime local(DateTime server) => server.subtract(serverOffset).toLocal();
    return switch (status) {
      null => const StatusLine.unknown(),
      UserStatus$Online(:final until)
          when until.isAfter(now.add(serverOffset)) =>
        StatusLine.online(local(until)),
      UserStatus$Online(until: final seen) ||
      UserStatus$Offline(
        lastSeen: final seen,
      ) => StatusLine._lastSeen(local(seen), now.toLocal()),
      UserStatus$Recently() => const StatusLine.recently(),
      UserStatus$WithinWeek() => const StatusLine.withinWeek(),
      UserStatus$WithinMonth() => const StatusLine.withinMonth(),
      UserStatus$LongAgo() => const StatusLine.longAgo(),
    };
  }

  // The ladder of a last seen time [at], both local.
  factory StatusLine._lastSeen(DateTime at, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    if (day == today) return StatusLine.todayAt(at);
    if (day == DateTime(now.year, now.month, now.day - 1)) {
      return StatusLine.yesterdayAt(at);
    }
    if (now.difference(at).abs() < dayMonthSpan) return StatusLine.dateAt(at);
    return StatusLine.yearDateAt(at);
  }

  /// How far back a last seen names its day and month without the year.
  static const Duration dayMonthSpan = Duration(days: 365);

  /// Whether it reads online (the header colours it as an action).
  bool get isOnline => switch (this) {
    StatusLine$Online() => true,
    _ => false,
  };

  /// The device time this line next reads otherwise, or null when it does
  /// not by time alone: an online's end, the midnight after today or
  /// yesterday, a date's first day past [dayMonthSpan].
  DateTime? get nextChange => switch (this) {
    StatusLine$Online(:final until) => until,
    StatusLine$TodayAt(:final at) => DateTime(at.year, at.month, at.day + 1),
    StatusLine$YesterdayAt(:final at) => DateTime(
      at.year,
      at.month,
      at.day + 2,
    ),
    StatusLine$DateAt(:final at) => at.add(dayMonthSpan),
    _ => null,
  };

  /// The line in [wording]'s words, or null for unknown; [use24h] is the
  /// device's clock setting.
  String? words(PresenceWording wording, {required bool use24h}) {
    String time(DateTime at) => wording.time(at, use24h: use24h);
    return switch (this) {
      StatusLine$Unknown() => null,
      StatusLine$Online() => wording.online,
      StatusLine$TodayAt(:final at) => wording.lastSeenAt(time(at)),
      StatusLine$YesterdayAt(:final at) => wording.lastSeenYesterdayAt(
        time(at),
      ),
      StatusLine$DateAt(:final at) => wording.lastSeenDateAt(
        wording.dayMonth(at),
        time(at),
      ),
      StatusLine$YearDateAt(:final at) => wording.lastSeenDateAt(
        wording.fullDate(at),
        time(at),
      ),
      StatusLine$Recently() => wording.lastSeenRecently,
      StatusLine$WithinWeek() => wording.lastSeenWithinWeek,
      StatusLine$WithinMonth() => wording.lastSeenWithinMonth,
      StatusLine$LongAgo() => wording.lastSeenLongAgo,
    };
  }
}

/// Not known yet.
final class StatusLine$Unknown extends StatusLine {
  /// Not known yet.
  const StatusLine$Unknown();

  @override
  bool operator ==(Object other) => other is StatusLine$Unknown;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'StatusLine.unknown()';
}

/// Online.
final class StatusLine$Online extends StatusLine {
  /// Online until [until].
  const StatusLine$Online(this.until);

  /// When the online ends, device time.
  final DateTime until;

  @override
  bool operator ==(Object other) =>
      other is StatusLine$Online && other.until == until;

  @override
  int get hashCode => Object.hash(1, until);

  @override
  String toString() => 'StatusLine.online($until)';
}

/// Last seen today.
final class StatusLine$TodayAt extends StatusLine {
  /// Last seen at [at].
  const StatusLine$TodayAt(this.at);

  /// When, device local time.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is StatusLine$TodayAt && other.at == at;

  @override
  int get hashCode => Object.hash(2, at);

  @override
  String toString() => 'StatusLine.todayAt($at)';
}

/// Last seen yesterday.
final class StatusLine$YesterdayAt extends StatusLine {
  /// Last seen at [at].
  const StatusLine$YesterdayAt(this.at);

  /// When, device local time.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is StatusLine$YesterdayAt && other.at == at;

  @override
  int get hashCode => Object.hash(3, at);

  @override
  String toString() => 'StatusLine.yesterdayAt($at)';
}

/// Last seen within the last 365 days.
final class StatusLine$DateAt extends StatusLine {
  /// Last seen at [at].
  const StatusLine$DateAt(this.at);

  /// When, device local time.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is StatusLine$DateAt && other.at == at;

  @override
  int get hashCode => Object.hash(4, at);

  @override
  String toString() => 'StatusLine.dateAt($at)';
}

/// Last seen longer ago.
final class StatusLine$YearDateAt extends StatusLine {
  /// Last seen at [at].
  const StatusLine$YearDateAt(this.at);

  /// When, device local time.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is StatusLine$YearDateAt && other.at == at;

  @override
  int get hashCode => Object.hash(5, at);

  @override
  String toString() => 'StatusLine.yearDateAt($at)';
}

/// Hidden; seen within a few days.
final class StatusLine$Recently extends StatusLine {
  /// Seen within a few days.
  const StatusLine$Recently();

  @override
  bool operator ==(Object other) => other is StatusLine$Recently;

  @override
  int get hashCode => 6;

  @override
  String toString() => 'StatusLine.recently()';
}

/// Hidden; seen within a week.
final class StatusLine$WithinWeek extends StatusLine {
  /// Seen within a week.
  const StatusLine$WithinWeek();

  @override
  bool operator ==(Object other) => other is StatusLine$WithinWeek;

  @override
  int get hashCode => 7;

  @override
  String toString() => 'StatusLine.withinWeek()';
}

/// Hidden; seen within a month.
final class StatusLine$WithinMonth extends StatusLine {
  /// Seen within a month.
  const StatusLine$WithinMonth();

  @override
  bool operator ==(Object other) => other is StatusLine$WithinMonth;

  @override
  int get hashCode => 8;

  @override
  String toString() => 'StatusLine.withinMonth()';
}

/// Hidden, or seen longer ago.
final class StatusLine$LongAgo extends StatusLine {
  /// Seen long ago.
  const StatusLine$LongAgo();

  @override
  bool operator ==(Object other) => other is StatusLine$LongAgo;

  @override
  int get hashCode => 9;

  @override
  String toString() => 'StatusLine.longAgo()';
}
