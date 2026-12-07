import 'package:meta/meta.dart';

/// The device's place in the account's update log: the cursor of the last
/// change it applied ([pts]) and the server's [date] then.
///
/// The cursor is gapless and in commit order on the server, so every change
/// after it is one the device has not applied. A store keeps it in the same
/// transaction as the changes it vouches for.
@immutable
final class SyncState {
  /// The place [pts] in the log, reached at the server's [date].
  SyncState({required this.pts, required this.date}) {
    if (pts < 0) throw ArgumentError.value(pts, 'pts', 'is below zero');
  }

  /// The cursor: how many changes of the log are behind this place.
  final int pts;

  /// The server's time at this place.
  final DateTime date;

  // Equal instants are equal whatever their time zone: a store gives back
  // the instant it kept, not the zone it was written in.
  @override
  bool operator ==(Object other) =>
      other is SyncState &&
      other.pts == pts &&
      other.date.microsecondsSinceEpoch == date.microsecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(pts, date.microsecondsSinceEpoch);

  @override
  String toString() => 'SyncState($pts at $date)';
}
