import 'package:meta/meta.dart';

/// How long a media item can be seen or heard after it is opened: for good,
/// once, or for a number of seconds.
///
/// Set by the sender and carried with the item. Whether it was opened is the
/// message's (its content opened flag), not the item's: once consumed, the
/// host maps the message to an item without its content, and the row stays.
@immutable
sealed class MediaLifetime {
  /// Gone [seconds] after it is opened; above zero.
  const factory MediaLifetime.seconds(int seconds) = MediaLifetime$Seconds;

  const MediaLifetime._();

  /// Stays: an ordinary item.
  static const MediaLifetime none = MediaLifetime$None();

  /// Opened once, then gone when closed or played to its end.
  static const MediaLifetime once = MediaLifetime$Once();

  /// Whether the item goes after it is opened.
  bool get isLimited;
}

/// [MediaLifetime.none].
final class MediaLifetime$None extends MediaLifetime {
  /// See [MediaLifetime.none].
  const MediaLifetime$None() : super._();

  @override
  bool get isLimited => false;

  @override
  bool operator ==(Object other) => other is MediaLifetime$None;

  @override
  int get hashCode => (MediaLifetime$None).hashCode;

  @override
  String toString() => 'MediaLifetime.none';
}

/// [MediaLifetime.once].
final class MediaLifetime$Once extends MediaLifetime {
  /// See [MediaLifetime.once].
  const MediaLifetime$Once() : super._();

  @override
  bool get isLimited => true;

  @override
  bool operator ==(Object other) => other is MediaLifetime$Once;

  @override
  int get hashCode => (MediaLifetime$Once).hashCode;

  @override
  String toString() => 'MediaLifetime.once';
}

/// [MediaLifetime.seconds].
final class MediaLifetime$Seconds extends MediaLifetime {
  /// See [MediaLifetime.seconds].
  const MediaLifetime$Seconds(this.seconds)
    : assert(seconds > 0, 'An item is seen for at least a second.'),
      super._();

  /// How many seconds after it is opened the item goes.
  final int seconds;

  @override
  bool get isLimited => true;

  @override
  bool operator ==(Object other) =>
      other is MediaLifetime$Seconds && other.seconds == seconds;

  @override
  int get hashCode => Object.hash(MediaLifetime$Seconds, seconds);

  @override
  String toString() => 'MediaLifetime.seconds($seconds)';
}
