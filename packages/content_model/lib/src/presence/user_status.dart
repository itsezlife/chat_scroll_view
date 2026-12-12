import 'package:meta/meta.dart';

/// A user of the backend, by its id: the key a user's status is kept by,
/// so one user online lights every row and header that shows them.
extension type const UserId(int value) implements int {}

/// Whether a user is online, when they were last, or only roughly when
/// (a user who hides their last seen time).
///
/// | Variant | Meaning |
/// | --- | --- |
/// | [UserStatus.online] | online until a server time |
/// | [UserStatus.offline] | last seen at a server time |
/// | [UserStatus.recently] | hidden; seen within a few days |
/// | [UserStatus.withinWeek] | hidden; seen within a week |
/// | [UserStatus.withinMonth] | hidden; seen within a month |
/// | [UserStatus.longAgo] | hidden or never seen; longer ago |
///
/// The last four are buckets: the server hands them for a user whose
/// privacy setting hides the exact time from the viewer.
@immutable
sealed class UserStatus {
  const UserStatus();

  /// Online until [until], the server's time; past it, last seen at it.
  const factory UserStatus.online(DateTime until) = UserStatus$Online;

  /// Last seen at [lastSeen], the server's time.
  const factory UserStatus.offline(DateTime lastSeen) = UserStatus$Offline;

  /// Hidden; seen within a few days.
  const factory UserStatus.recently() = UserStatus$Recently;

  /// Hidden; seen within a week.
  const factory UserStatus.withinWeek() = UserStatus$WithinWeek;

  /// Hidden; seen within a month.
  const factory UserStatus.withinMonth() = UserStatus$WithinMonth;

  /// Hidden, or not seen for longer than a month.
  const factory UserStatus.longAgo() = UserStatus$LongAgo;

  /// Whether the user is online at the server time [now].
  bool isOnlineAt(DateTime now) => switch (this) {
    UserStatus$Online(:final until) => until.isAfter(now),
    _ => false,
  };

  /// Whether the server hid the exact time: one of the buckets.
  bool get isHidden => switch (this) {
    UserStatus$Online() || UserStatus$Offline() => false,
    _ => true,
  };
}

/// Online until a time.
final class UserStatus$Online extends UserStatus {
  /// Online until [until].
  const UserStatus$Online(this.until);

  /// When the server's grant of online ends, in the server's time.
  final DateTime until;

  @override
  bool operator ==(Object other) =>
      other is UserStatus$Online &&
      other.until.microsecondsSinceEpoch == until.microsecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(1, until.microsecondsSinceEpoch);

  @override
  String toString() => 'UserStatus.online($until)';
}

/// Last seen at a time.
final class UserStatus$Offline extends UserStatus {
  /// Last seen at [lastSeen].
  const UserStatus$Offline(this.lastSeen);

  /// When the user was last online, in the server's time.
  final DateTime lastSeen;

  @override
  bool operator ==(Object other) =>
      other is UserStatus$Offline &&
      other.lastSeen.microsecondsSinceEpoch == lastSeen.microsecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(2, lastSeen.microsecondsSinceEpoch);

  @override
  String toString() => 'UserStatus.offline($lastSeen)';
}

/// Hidden; seen within a few days.
final class UserStatus$Recently extends UserStatus {
  /// Seen within a few days.
  const UserStatus$Recently();

  @override
  bool operator ==(Object other) => other is UserStatus$Recently;

  @override
  int get hashCode => 3;

  @override
  String toString() => 'UserStatus.recently()';
}

/// Hidden; seen within a week.
final class UserStatus$WithinWeek extends UserStatus {
  /// Seen within a week.
  const UserStatus$WithinWeek();

  @override
  bool operator ==(Object other) => other is UserStatus$WithinWeek;

  @override
  int get hashCode => 4;

  @override
  String toString() => 'UserStatus.withinWeek()';
}

/// Hidden; seen within a month.
final class UserStatus$WithinMonth extends UserStatus {
  /// Seen within a month.
  const UserStatus$WithinMonth();

  @override
  bool operator ==(Object other) => other is UserStatus$WithinMonth;

  @override
  int get hashCode => 5;

  @override
  String toString() => 'UserStatus.withinMonth()';
}

/// Hidden, or not seen for longer than a month.
final class UserStatus$LongAgo extends UserStatus {
  /// Seen long ago.
  const UserStatus$LongAgo();

  @override
  bool operator ==(Object other) => other is UserStatus$LongAgo;

  @override
  int get hashCode => 6;

  @override
  String toString() => 'UserStatus.longAgo()';
}
