import 'package:chat_ui/chat_ui.dart' show NoticeVibration;

/// How the user wants a notice inside the app to vibrate.
enum NoticeVibrationChoice {
  /// As the device does.
  standard,

  /// Two short pulses.
  short,

  /// One long pulse.
  long,

  /// As the device does, while its ringer makes no sound.
  whenRingerSilent;

  /// What is felt, [own] being the platform's; null for nothing.
  NoticeVibration? vibrationOver(NoticeVibration? own) => switch (this) {
    standard => own,
    short => NoticeVibration.short,
    long => NoticeVibration.long,
    whenRingerSilent => NoticeVibration.whenRingerSilent,
  };
}
