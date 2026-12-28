/// The discriminators of the ARB's month and weekday texts (`monthName`,
/// `monthShort`, `monthOfDay`, `weekdayShort`).
abstract final class L10nDates {
  static const List<String> _months = [
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  ];

  static const List<String> _weekdays = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  /// The month of [date].
  static String monthOf(DateTime date) => _months[date.month - 1];

  /// The weekday of [date].
  static String weekdayOf(DateTime date) => _weekdays[date.weekday - 1];
}
