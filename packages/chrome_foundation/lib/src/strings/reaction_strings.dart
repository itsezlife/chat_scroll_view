/// Strings of a message's reactions: the full picker, who reacted (the
/// message menu's row, its page and the popup from a reaction chip) and a
/// chat's unread reactions.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. A date is made of the chat list's times and dates
/// (`ChatListStrings.time`, `dayMonth`, `fullDate`).
final class ReactionStrings {
  /// Reaction strings with every member given.
  const ReactionStrings({
    required this.reactions,
    required this.picker,
    required this.expand,
    required this.recentlyUsed,
    required this.popular,
    required this.nothingFound,
    required this.everyone,
    required this.back,
    required this.loadFailed,
    required this.todayAt,
    required this.yesterdayAt,
    required this.dateAt,
    required this.unread,
    required this.readAll,
  });

  /// The menu's row over a message with [count] reactions, at least 1.
  /// Plural rules are the host language's.
  final String Function(int count) reactions;

  /// The spoken name of the full picker.
  final String picker;

  /// The spoken name of the control that opens the full picker.
  final String expand;

  /// The title of the picker's reactions past its first rows, when the user's
  /// own lately are among them.
  final String recentlyUsed;

  /// Their title when they are only the usual ones.
  final String popular;

  /// In place of the reactions when a search found none.
  final String nothingFound;

  /// The spoken name of the tab that shows everyone who reacted.
  final String everyone;

  /// The row that returns from the page to the menu.
  final String back;

  /// In place of the list, or at its end, when a page did not load; the
  /// line itself is the retry.
  final String loadFailed;

  /// Reacted today at [time].
  final String Function(String time) todayAt;

  /// Reacted yesterday at [time].
  final String Function(String time) yesterdayAt;

  /// Reacted on [date] at [time].
  final String Function(String date, String time) dateAt;

  /// The spoken name of the control that goes to the next unread reaction,
  /// [count] messages with one left, at least 1. Plural rules are the host
  /// language's.
  final String Function(int count) unread;

  /// The entry of that control's menu that reads every reaction of the chat.
  final String readAll;
}
