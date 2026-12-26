import 'package:content_model/src/notifications/notice_sound.dart';
import 'package:content_model/src/sync/chat_mute.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:meta/meta.dart';

/// The notification settings of one kind of chat (private chats, groups,
/// channels): account-wide, kept on the server so the push sender obeys
/// them, and followed by every device through the update log.
@immutable
final class KindNotifySettings {
  /// Notifications off per [mute], message words shown when [preview].
  const KindNotifySettings({
    this.mute = const ChatMute.off(),
    this.preview = true,
  });

  /// The default: on, with preview.
  static const KindNotifySettings standard = KindNotifySettings();

  /// Whether, and until when, the kind's notifications are off.
  final ChatMute mute;

  /// Whether a notice shows the message's words.
  final bool preview;

  /// Whether the kind notifies at [now].
  bool enabledAt(DateTime now) => !mute.mutedAt(now);

  @override
  bool operator ==(Object other) =>
      other is KindNotifySettings &&
      other.mute == mute &&
      other.preview == preview;

  @override
  int get hashCode => Object.hash(mute, preview);

  @override
  String toString() => 'KindNotifySettings($mute, preview: $preview)';
}

/// What a notice does while the app is in front: the device's own choice.
@immutable
final class InAppNotifySettings {
  /// In-app [sound], [vibrate] and [preview] (the banner or heads-up).
  const InAppNotifySettings({
    this.sound = true,
    this.vibrate = true,
    this.preview = true,
  });

  /// Whether a notice sounds while the app is in front.
  final bool sound;

  /// Whether it vibrates while the app is in front.
  final bool vibrate;

  /// Whether it shows its message over the app (banner, heads-up).
  final bool preview;

  @override
  bool operator ==(Object other) =>
      other is InAppNotifySettings &&
      other.sound == sound &&
      other.vibrate == vibrate &&
      other.preview == preview;

  @override
  int get hashCode => Object.hash(sound, vibrate, preview);

  @override
  String toString() =>
      'InAppNotifySettings(sound: $sound, vibrate: $vibrate, '
      'preview: $preview)';
}

/// What the app's badge counts: the device's own choice.
@immutable
final class BadgeSettings {
  /// Counts muted chats too when [includeMuted]; unread messages when
  /// [countMessages], else chats with unread messages.
  const BadgeSettings({this.includeMuted = false, this.countMessages = true});

  /// Whether muted chats count.
  final bool includeMuted;

  /// Whether it counts messages (else chats).
  final bool countMessages;

  @override
  bool operator ==(Object other) =>
      other is BadgeSettings &&
      other.includeMuted == includeMuted &&
      other.countMessages == countMessages;

  @override
  int get hashCode => Object.hash(includeMuted, countMessages);

  @override
  String toString() =>
      'BadgeSettings(includeMuted: $includeMuted, '
      'countMessages: $countMessages)';
}

/// The account's notification settings per kind of chat: on the server
/// (the push sender obeys them), followed by every device through the
/// update log (the `notify_settings` update).
@immutable
final class AccountNotifySettings {
  /// [direct], [group] and [channel]; each on with preview by default.
  const AccountNotifySettings({
    this.direct = KindNotifySettings.standard,
    this.group = KindNotifySettings.standard,
    this.channel = KindNotifySettings.standard,
  });

  /// Every kind on, with preview.
  static const AccountNotifySettings standard = AccountNotifySettings();

  /// Private chats.
  final KindNotifySettings direct;

  /// Groups.
  final KindNotifySettings group;

  /// Channels.
  final KindNotifySettings channel;

  /// The settings of [kind].
  KindNotifySettings forKind(ChatKind kind) => switch (kind) {
    ChatKind.direct => direct,
    ChatKind.group => group,
    ChatKind.channel => channel,
  };

  /// These settings with [kind]'s replaced by [settings].
  AccountNotifySettings withKind(ChatKind kind, KindNotifySettings settings) =>
      AccountNotifySettings(
        direct: kind == ChatKind.direct ? settings : direct,
        group: kind == ChatKind.group ? settings : group,
        channel: kind == ChatKind.channel ? settings : channel,
      );

  @override
  bool operator ==(Object other) =>
      other is AccountNotifySettings &&
      other.direct == direct &&
      other.group == group &&
      other.channel == channel;

  @override
  int get hashCode => Object.hash(direct, group, channel);

  @override
  String toString() => 'AccountNotifySettings($direct, $group, $channel)';
}

/// Every notification setting the model reads.
///
/// Split by where it lives: [account] is the account's (on the server,
/// followed through the update log); [inApp], [inChatSound] and [badge]
/// are the device's. The [sounds] are the device's too unless the host keeps
/// them elsewhere: the account's update does not carry them. A per-chat mute
/// is the chat's own ([ChatSummary.muted]), not here.
@immutable
final class NotificationSettings {
  /// Settings with these values; each defaults to the reference's.
  const NotificationSettings({
    this.account = AccountNotifySettings.standard,
    this.inApp = const InAppNotifySettings(),
    this.inChatSound = true,
    this.badge = const BadgeSettings(),
    this.sounds = const NoticeSounds(),
  });

  /// The account's, per kind of chat.
  final AccountNotifySettings account;

  /// While the app is in front.
  final InAppNotifySettings inApp;

  /// Whether a message arriving in the open chat plays the in-chat sound.
  final bool inChatSound;

  /// What the badge counts.
  final BadgeSettings badge;

  /// How notices sound, per kind of chat and per chat. Whether they sound at
  /// all is [inApp]'s and the policy's.
  final NoticeSounds sounds;

  /// The account's settings of [kind].
  KindNotifySettings forKind(ChatKind kind) => account.forKind(kind);

  /// These settings with the account's part replaced by [account].
  NotificationSettings withAccount(AccountNotifySettings account) =>
      NotificationSettings(
        account: account,
        inApp: inApp,
        inChatSound: inChatSound,
        badge: badge,
        sounds: sounds,
      );

  /// These settings with the device's part replaced where given.
  NotificationSettings withDevice({
    InAppNotifySettings? inApp,
    bool? inChatSound,
    BadgeSettings? badge,
    NoticeSounds? sounds,
  }) => NotificationSettings(
    account: account,
    inApp: inApp ?? this.inApp,
    inChatSound: inChatSound ?? this.inChatSound,
    badge: badge ?? this.badge,
    sounds: sounds ?? this.sounds,
  );

  @override
  bool operator ==(Object other) =>
      other is NotificationSettings &&
      other.account == account &&
      other.inApp == inApp &&
      other.inChatSound == inChatSound &&
      other.badge == badge &&
      other.sounds == sounds;

  @override
  int get hashCode => Object.hash(account, inApp, inChatSound, badge, sounds);

  @override
  String toString() =>
      'NotificationSettings($account, $inApp, '
      'inChatSound: $inChatSound, $badge, $sounds)';
}
