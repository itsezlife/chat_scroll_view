import 'package:chat_scroll_view/src/presence/presence_wording.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// A group header's line from its [ChatOnline] counts, decided without a
/// widget.
///
/// | Counts | Line |
/// | --- | --- |
/// | not known yet | [GroupStatusLine.unknown]: the line shows nothing |
/// | online 0 or 1 (the user alone, or one other) | [GroupStatusLine.members] ("12 members") |
/// | online 2 or more | [GroupStatusLine.membersOnline] ("12 members, 3 online"), online at most members |
///
/// One online is not news: the count includes the user while they look at
/// the header.
@immutable
sealed class GroupStatusLine {
  const GroupStatusLine();

  /// Not known yet.
  const factory GroupStatusLine.unknown() = GroupStatusLine$Unknown;

  /// [count] members.
  const factory GroupStatusLine.members(int count) = GroupStatusLine$Members;

  /// [members] members, [online] of them online.
  const factory GroupStatusLine.membersOnline(int members, int online) =
      GroupStatusLine$MembersOnline;

  /// The line of [counts].
  factory GroupStatusLine.of(ChatOnline? counts) => switch (counts) {
    null => const GroupStatusLine.unknown(),
    ChatOnline(:final members, :final online) when online > 1 =>
      GroupStatusLine.membersOnline(
        members,
        online > members ? members : online,
      ),
    ChatOnline(:final members) => GroupStatusLine.members(members),
  };

  /// The line in [wording]'s words, or null for unknown.
  String? words(PresenceWording wording) => switch (this) {
    GroupStatusLine$Unknown() => null,
    GroupStatusLine$Members(:final count) => wording.members(count),
    GroupStatusLine$MembersOnline(:final members, :final online) =>
      wording.membersOnline(members, online),
  };
}

/// Not known yet.
final class GroupStatusLine$Unknown extends GroupStatusLine {
  /// Not known yet.
  const GroupStatusLine$Unknown();

  @override
  bool operator ==(Object other) => other is GroupStatusLine$Unknown;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'GroupStatusLine.unknown()';
}

/// The member count alone.
final class GroupStatusLine$Members extends GroupStatusLine {
  /// [count] members.
  const GroupStatusLine$Members(this.count);

  /// How many members.
  final int count;

  @override
  bool operator ==(Object other) =>
      other is GroupStatusLine$Members && other.count == count;

  @override
  int get hashCode => Object.hash(1, count);

  @override
  String toString() => 'GroupStatusLine.members($count)';
}

/// The member count and the online count.
final class GroupStatusLine$MembersOnline extends GroupStatusLine {
  /// [members] members, [online] online.
  const GroupStatusLine$MembersOnline(this.members, this.online);

  /// How many members.
  final int members;

  /// How many of them are online.
  final int online;

  @override
  bool operator ==(Object other) =>
      other is GroupStatusLine$MembersOnline &&
      other.members == members &&
      other.online == online;

  @override
  int get hashCode => Object.hash(2, members, online);

  @override
  String toString() => 'GroupStatusLine.membersOnline($members, $online)';
}
