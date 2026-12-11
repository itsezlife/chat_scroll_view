import 'package:content_model/src/notifications/notification_settings.dart';
import 'package:meta/meta.dart';

/// What a notice of another chat does while the app is in front.
enum NoticeInFront {
  /// The system notification is posted as when hidden, alerting by the
  /// in-app settings (Android's in-app channels, a browser tab's
  /// notification).
  inApp,

  /// No system notification: the in-app banner, with the in-app sound and
  /// vibration.
  banner,

  /// The system notification is posted and alerts as when hidden (a
  /// desktop's own).
  system,
}

/// How a notice's title and body are put together (see `NoticeText`).
enum NoticeTitleForm {
  /// Title: the chat for a group, the sender for a private chat; the body
  /// is the message alone (the platform names each message's sender).
  android,

  /// Title: the sender for a private chat, the chat for a group; a group's
  /// body starts with "Sender: ".
  apple,

  /// Title: the chat; a group's body starts with "Sender: ".
  desktop,

  /// Title: "Sender @ Chat" for a group, the sender for a private chat; the
  /// body is the message alone.
  web,
}

/// The message notifications' rules that differ per platform, one preset
/// per platform.
///
/// | | [android] ([standard]) | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | [maxChats] | 7 | the OS's | the OS's | the OS's |
/// | [perChat] | 10 | 1 | 1 | 1 |
/// | [summary] | from 2 chats | none | none | none |
/// | [inFront] | in-app channel | banner | system | in-app (tab) |
/// | [openChatSound] | yes | yes | no | no |
/// | [readDebounce] | none | 2 s | none | 0.1 s |
/// | [bannerDuration] | 5 s | 5 s | 5 s | 5 s |
/// | [soundThrottle] | none | none | 500 ms per chat | 1 s for all |
/// | [autoClose] | the OS's | the OS's | the OS's | 8 s |
/// | [titleForm] | android | apple | desktop | web |
/// | [defaults]: badge | messages, muted excluded | messages, muted excluded | messages, muted included | chats, muted excluded |
/// | [defaults]: in-app | sound, vibrate, preview | sound, preview (no vibrate) | sound, preview | preview (no sound) |
///
/// A browser takes [web] at every width and with every input. The host
/// picks the preset of the platform it runs on, or builds its own.
@immutable
final class NotificationPolicy {
  /// A policy with these values; see the class table for the presets'.
  const NotificationPolicy({
    this.maxChats = 7,
    this.perChat = 10,
    this.summary = true,
    this.inFront = NoticeInFront.inApp,
    this.openChatSound = true,
    this.readDebounce = Duration.zero,
    this.bannerDuration = const Duration(seconds: 5),
    this.soundThrottle,
    this.soundThrottlePerChat = false,
    this.autoClose,
    this.titleForm = NoticeTitleForm.android,
    this.responseGuard = const Duration(seconds: 1),
    this.defaults = const NotificationSettings(),
  }) : assert(perChat > 0, 'A chat shows at least one notice.');

  /// Android: one notification per chat with its last messages, at most
  /// seven chats under a summary.
  static const NotificationPolicy android = NotificationPolicy();

  /// The values the app uses unless the platform has its own: [android].
  static const NotificationPolicy standard = android;

  /// iOS: one notification per message grouped by chat, the in-app banner
  /// in front, reads cleared in batches.
  static const NotificationPolicy ios = NotificationPolicy(
    maxChats: null,
    perChat: 1,
    summary: false,
    inFront: NoticeInFront.banner,
    readDebounce: Duration(seconds: 2),
    titleForm: NoticeTitleForm.apple,
    defaults: NotificationSettings(inApp: InAppNotifySettings(vibrate: false)),
  );

  /// A desktop window: one native notification per message, one sound per
  /// chat in half a second, the badge counting muted chats too.
  static const NotificationPolicy desktop = NotificationPolicy(
    maxChats: null,
    perChat: 1,
    summary: false,
    inFront: NoticeInFront.system,
    openChatSound: false,
    soundThrottle: Duration(milliseconds: 500),
    soundThrottlePerChat: true,
    titleForm: NoticeTitleForm.desktop,
    defaults: NotificationSettings(
      inApp: InAppNotifySettings(vibrate: false),
      badge: BadgeSettings(includeMuted: true),
    ),
  );

  /// A browser tab, at any width: one notification per chat replaced by
  /// the newest, one sound a second, closed after eight seconds.
  static const NotificationPolicy web = NotificationPolicy(
    maxChats: null,
    perChat: 1,
    summary: false,
    openChatSound: false,
    readDebounce: Duration(milliseconds: 100),
    soundThrottle: Duration(seconds: 1),
    autoClose: Duration(seconds: 8),
    titleForm: NoticeTitleForm.web,
    defaults: NotificationSettings(
      inApp: InAppNotifySettings(sound: false, vibrate: false),
      badge: BadgeSettings(countMessages: false),
    ),
  );

  /// The most chats drawn at once (the newest); null when the OS decides.
  /// A chat past it stays on the board, undrawn.
  final int? maxChats;

  /// The most notices one chat keeps (the newest).
  final int perChat;

  /// Whether a summary is drawn over two or more chats.
  final bool summary;

  /// What another chat's notice does while the app is in front.
  final NoticeInFront inFront;

  /// Whether a message in the open, visible chat plays the in-chat sound.
  final bool openChatSound;

  /// How long a read waits before it clears notices, so reads that follow
  /// one another clear once.
  final Duration readDebounce;

  /// How long the in-app banner shows.
  final Duration bannerDuration;

  /// The shortest time between two sounding alerts, or null for none.
  final Duration? soundThrottle;

  /// Whether [soundThrottle] counts per chat (else for every chat).
  final bool soundThrottlePerChat;

  /// How long a notification shows before the app closes it, or null when
  /// the OS decides.
  final Duration? autoClose;

  /// How a notice's title and body are put together.
  final NoticeTitleForm titleForm;

  /// The window in which a second reply or mark-read for the same chat and
  /// message acts as none: the OS may deliver an action twice.
  final Duration responseGuard;

  /// The settings a device starts with.
  final NotificationSettings defaults;

  @override
  bool operator ==(Object other) =>
      other is NotificationPolicy &&
      other.maxChats == maxChats &&
      other.perChat == perChat &&
      other.summary == summary &&
      other.inFront == inFront &&
      other.openChatSound == openChatSound &&
      other.readDebounce == readDebounce &&
      other.bannerDuration == bannerDuration &&
      other.soundThrottle == soundThrottle &&
      other.soundThrottlePerChat == soundThrottlePerChat &&
      other.autoClose == autoClose &&
      other.titleForm == titleForm &&
      other.responseGuard == responseGuard &&
      other.defaults == defaults;

  @override
  int get hashCode => Object.hash(
    maxChats,
    perChat,
    summary,
    inFront,
    openChatSound,
    readDebounce,
    bannerDuration,
    soundThrottle,
    soundThrottlePerChat,
    autoClose,
    titleForm,
    responseGuard,
    defaults,
  );
}
