import 'package:chat_scroll_view/src/presence/chat_activity_line.dart';
import 'package:chat_scroll_view/src/presence/group_status_line.dart';
import 'package:chat_scroll_view/src/presence/status_line.dart';
import 'package:content_model/content_model.dart';

/// The words presence lines read in, supplied by the host (its strings in
/// the user's language): [ChatActivityLine.words], [StatusLine.words] and
/// [GroupStatusLine.words] put a line together from these.
///
/// Each member is a whole line or a whole date form, without a trailing
/// ellipsis: the animated indicator before an action's words stands for it.
/// The rules decide which form a line takes (one member, two, many; today,
/// yesterday, a date); the words decide how each form reads.
abstract interface class PresenceWording {
  /// What a direct chat's peer does, the kind alone ("typing", "sending a
  /// photo", "choosing a sticker").
  String kind(SendActionKind kind);

  /// What one member of a group does, by [name] ("Anna is typing", "Anna
  /// is sending a photo").
  String someone(String name, SendActionKind kind);

  /// Two members act, of any kinds ("Anna, Boris are typing").
  String two(String first, String second);

  /// Three or more act: the first two and [more] others ("Anna, Boris and
  /// 2 more are typing").
  String many(String first, String second, int more);

  /// The user is online ("online").
  String get online;

  /// Last seen today at [time] ("last seen at 14:05").
  String lastSeenAt(String time);

  /// Last seen yesterday at [time] ("last seen yesterday at 14:05").
  String lastSeenYesterdayAt(String time);

  /// Last seen on [date] at [time] ("last seen Mar 05 at 14:05").
  String lastSeenDateAt(String date, String time);

  /// Hidden; seen within a few days ("last seen recently").
  String get lastSeenRecently;

  /// Hidden; seen within a week ("last seen within a week").
  String get lastSeenWithinWeek;

  /// Hidden; seen within a month ("last seen within a month").
  String get lastSeenWithinMonth;

  /// Hidden or never seen ("last seen a long time ago").
  String get lastSeenLongAgo;

  /// A group of [count] members ("12 members").
  String members(int count);

  /// A group of [members], [online] of them online ("12 members, 3
  /// online").
  String membersOnline(int members, int online);

  /// A local time of day ("14:05", "2:05 PM").
  String time(DateTime local, {required bool use24h});

  /// A local date's day and month, short ("Mar 05").
  String dayMonth(DateTime local);

  /// A local date with its year ("05.03.25").
  String fullDate(DateTime local);
}
