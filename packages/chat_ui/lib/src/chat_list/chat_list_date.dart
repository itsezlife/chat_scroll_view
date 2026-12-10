import 'package:chrome_foundation/chrome_foundation.dart' show ChatListStrings;

/// Which form a chat list row's date takes, by how long ago it was.
///
/// | Form | When (local calendar days before today) |
/// | --- | --- |
/// | [time] | today, or yesterday less than 8 hours ago |
/// | [weekday] | 1 to 6 days ago |
/// | [dayMonth] | earlier, or later than now, within 365 days |
/// | [fullDate] | 365 days or more away, either way |
enum ChatListDateForm {
  /// The time of day ("14:05").
  time,

  /// The day of the week ("Mon").
  weekday,

  /// The day and month ("Jan 05").
  dayMonth,

  /// The date with its year ("05.01.25").
  fullDate;

  /// The form of [date] seen at [now]; both are made local first.
  static ChatListDateForm of(DateTime date, DateTime now) {
    final local = date.toLocal();
    final today = now.toLocal();
    final away = today.difference(local).abs();
    if (away >= const Duration(days: 365)) return fullDate;
    // Calendar days, counted on dates at noon so a daylight saving shift
    // never moves a day across midnight.
    final days =
        DateTime(today.year, today.month, today.day, 12)
            .difference(DateTime(local.year, local.month, local.day, 12))
            .inHours ~/
        24;
    final ago = today.difference(local);
    return switch (days) {
      0 => time,
      1 when ago < const Duration(hours: 8) => time,
      >= 1 && < 7 => weekday,
      _ => dayMonth,
    };
  }

  /// [date] seen at [now], in the form [of] picks, in [strings]' words;
  /// [use24h] is the device's clock setting.
  static String text(
    ChatListStrings strings,
    DateTime date,
    DateTime now, {
    required bool use24h,
  }) => of(date, now).format(strings, date, use24h: use24h);

  /// [date] in this form, in [strings]' words; [use24h] is the device's
  /// clock setting.
  String format(
    ChatListStrings strings,
    DateTime date, {
    required bool use24h,
  }) {
    final local = date.toLocal();
    return switch (this) {
      time => strings.time(local, use24h: use24h),
      weekday => strings.weekday(local),
      dayMonth => strings.dayMonth(local),
      fullDate => strings.fullDate(local),
    };
  }
}
