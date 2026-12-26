import 'package:content_model/src/notifications/message_notice.dart';
import 'package:content_model/src/notifications/notice_sound.dart';
import 'package:meta/meta.dart';

/// What a notice does when it first appears, besides being shown.
///
/// | Alert | When | The sink |
/// | --- | --- | --- |
/// | [NoticeAlert.none] | an update of a notification for another chat's message, a catch-up, a silent message, a sound throttled | draws without sound, vibration or heads-up |
/// | [NoticeAlert.system] | the app is hidden | the platform's alert for the chat's kind |
/// | [NoticeAlert.inApp] | the app is in front, the platform posts its notification anyway | the alert the in-app settings allow (on Android the in-app channel) |
/// | [NoticeAlert.banner] | the app is in front, the platform shows the in-app banner instead | no system notification: the host's banner, plus the sound and vibration allowed |
/// | [NoticeAlert.inChat] | the message arrived in the open, visible chat | the in-chat sound only |
///
/// The sound an alert carries is what the user chose for the chat, resolved;
/// [NoticeSound.none] when it is to be shown without one. Nothing past the
/// alert asks the settings again.
@immutable
sealed class NoticeAlert {
  /// Shown quietly.
  const factory NoticeAlert.none() = NoticeAlert$None;

  /// The platform's own alert for the chat's kind, with [sound].
  const factory NoticeAlert.system({NoticeSound sound}) = NoticeAlert$System;

  /// In front, posted with the in-app [sound] and [vibrate]; [preview] is
  /// whether a heads-up may show the message over the app.
  const factory NoticeAlert.inApp({
    required NoticeSound sound,
    required bool vibrate,
    required bool preview,
  }) = NoticeAlert$InApp;

  /// In front, the in-app banner of [notice] instead of a system
  /// notification, with the in-app [sound] and [vibrate].
  const factory NoticeAlert.banner(
    MessageNotice notice, {
    required NoticeSound sound,
    required bool vibrate,
  }) = NoticeAlert$Banner;

  /// The open chat's in-chat sound.
  const factory NoticeAlert.inChat() = NoticeAlert$InChat;

  const NoticeAlert._();

  /// Whether something is heard of it.
  bool get isAudible => switch (this) {
    NoticeAlert$System(:final sound) ||
    NoticeAlert$InApp(:final sound) ||
    NoticeAlert$Banner(:final sound) => !sound.isSilent,
    NoticeAlert$InChat() => true,
    NoticeAlert$None() => false,
  };

  /// This alert without its sound: the rest of it stays.
  NoticeAlert withoutSound() {
    const none = NoticeSound.none();
    return switch (this) {
      NoticeAlert$System() => const NoticeAlert.system(sound: none),
      NoticeAlert$InApp(:final vibrate, :final preview) => NoticeAlert.inApp(
        sound: none,
        vibrate: vibrate,
        preview: preview,
      ),
      NoticeAlert$Banner(:final notice, :final vibrate) => NoticeAlert.banner(
        notice,
        sound: none,
        vibrate: vibrate,
      ),
      NoticeAlert$InChat() || NoticeAlert$None() => const NoticeAlert.none(),
    };
  }

  /// Whether the alert makes no sound, vibration or banner.
  bool get isQuiet => switch (this) {
    NoticeAlert$None() => true,
    NoticeAlert$InApp(:final sound, :final vibrate, :final preview) =>
      sound.isSilent && !vibrate && !preview,
    NoticeAlert$System() ||
    NoticeAlert$Banner() ||
    NoticeAlert$InChat() => false,
  };
}

/// [NoticeAlert.none].
final class NoticeAlert$None extends NoticeAlert {
  /// See [NoticeAlert.none].
  const NoticeAlert$None() : super._();

  @override
  bool operator ==(Object other) => other is NoticeAlert$None;

  @override
  int get hashCode => (NoticeAlert$None).hashCode;

  @override
  String toString() => 'NoticeAlert.none';
}

/// [NoticeAlert.system].
final class NoticeAlert$System extends NoticeAlert {
  /// See [NoticeAlert.system].
  const NoticeAlert$System({this.sound = const NoticeSound.standard()})
    : super._();

  /// How it sounds.
  final NoticeSound sound;

  @override
  bool operator ==(Object other) =>
      other is NoticeAlert$System && other.sound == sound;

  @override
  int get hashCode => Object.hash(NoticeAlert$System, sound);

  @override
  String toString() => 'NoticeAlert.system(sound: $sound)';
}

/// [NoticeAlert.inApp].
final class NoticeAlert$InApp extends NoticeAlert {
  /// See [NoticeAlert.inApp].
  const NoticeAlert$InApp({
    required this.sound,
    required this.vibrate,
    required this.preview,
  }) : super._();

  /// How it sounds.
  final NoticeSound sound;

  /// Whether it vibrates.
  final bool vibrate;

  /// Whether a heads-up may show the message over the app.
  final bool preview;

  @override
  bool operator ==(Object other) =>
      other is NoticeAlert$InApp &&
      other.sound == sound &&
      other.vibrate == vibrate &&
      other.preview == preview;

  @override
  int get hashCode => Object.hash(sound, vibrate, preview);

  @override
  String toString() =>
      'NoticeAlert.inApp(sound: $sound, vibrate: $vibrate, '
      'preview: $preview)';
}

/// [NoticeAlert.banner].
final class NoticeAlert$Banner extends NoticeAlert {
  /// See [NoticeAlert.banner].
  const NoticeAlert$Banner(
    this.notice, {
    required this.sound,
    required this.vibrate,
  }) : super._();

  /// The notice the banner shows.
  final MessageNotice notice;

  /// How it sounds.
  final NoticeSound sound;

  /// Whether it vibrates.
  final bool vibrate;

  @override
  bool operator ==(Object other) =>
      other is NoticeAlert$Banner &&
      other.notice == notice &&
      other.sound == sound &&
      other.vibrate == vibrate;

  @override
  int get hashCode => Object.hash(notice, sound, vibrate);

  @override
  String toString() =>
      'NoticeAlert.banner($notice, sound: $sound, vibrate: $vibrate)';
}

/// [NoticeAlert.inChat].
final class NoticeAlert$InChat extends NoticeAlert {
  /// See [NoticeAlert.inChat].
  const NoticeAlert$InChat() : super._();

  @override
  bool operator ==(Object other) => other is NoticeAlert$InChat;

  @override
  int get hashCode => (NoticeAlert$InChat).hashCode;

  @override
  String toString() => 'NoticeAlert.inChat';
}
