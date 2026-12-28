import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';

/// How a notice shown inside the app vibrates, for one that is to vibrate at
/// all. The modes a user may choose from are its constants; not to vibrate is
/// none of them.
@immutable
final class NoticeVibration {
  /// A vibration of [pattern].
  const NoticeVibration({this.pattern, this.onlyWhenRingerSilent = false});

  /// The device's own for a notification.
  static const NoticeVibration standard = NoticeVibration();

  /// Two short pulses.
  static const NoticeVibration short = NoticeVibration(
    pattern: ChromeHapticPattern([
      Duration.zero,
      Duration(milliseconds: 100),
      Duration.zero,
      Duration(milliseconds: 100),
    ]),
  );

  /// One long pulse.
  static const NoticeVibration long = NoticeVibration(
    pattern: ChromeHapticPattern([Duration.zero, Duration(seconds: 1)]),
  );

  /// The device's own, while its ringer makes no sound.
  static const NoticeVibration whenRingerSilent = NoticeVibration(
    onlyWhenRingerSilent: true,
  );

  /// Two pulses with a pause between them, a browser's.
  static const NoticeVibration browser = NoticeVibration(
    pattern: ChromeHapticPattern([
      Duration.zero,
      Duration(milliseconds: 200),
      Duration(milliseconds: 100),
      Duration(milliseconds: 200),
    ]),
  );

  /// Its waits and pulses, or null for the device's own.
  final ChromeHapticPattern? pattern;

  /// Whether it is felt only while the device's ringer makes no sound.
  final bool onlyWhenRingerSilent;

  @override
  bool operator ==(Object other) =>
      other is NoticeVibration &&
      other.pattern == pattern &&
      other.onlyWhenRingerSilent == onlyWhenRingerSilent;

  @override
  int get hashCode => Object.hash(pattern, onlyWhenRingerSilent);

  @override
  String toString() =>
      'NoticeVibration($pattern, onlyWhenRingerSilent: $onlyWhenRingerSilent)';
}
