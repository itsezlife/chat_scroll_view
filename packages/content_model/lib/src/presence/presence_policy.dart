import 'package:content_model/src/presence/send_action.dart';
import 'package:meta/meta.dart';

/// Presence's timings, one preset per platform.
///
/// | | [android] ([standard]) | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | [typingInterval] | 5 s | 1 s | 5 s | 6 s |
/// | [uploadInterval] | 4 s | 5 s | 5 s | 5 s |
/// | [stickerInterval] | 2 s | 1 s | 5 s | 6 s |
/// | [actionLife] | 5.9 s | 8 s | 6 s | 6 s |
/// | [gameLife] | 30 s | 8 s | 10 s | 6 s |
/// | [heartbeat] | 55 s | 30 s | 120 s | 50 s |
/// | [onlineAfterShown] | 1 s | at once | 1 s | at once |
/// | [offlineDelay] | 2 s | at once | 5 s | at once |
/// | [idleOffline] | never | never | 30 s | never |
/// | [heartbeatRetry] | 5 s | 5 s | 5 s | 5 s |
/// | [inferredOnline] | 30 s | 30 s | 30 s | 60 s |
/// | [quietPeerAfter] | 30 s | 30 s | 30 s | 30 s |
/// | [groupOnlinePoll] | 300 s | 30 s | 60 s | 60 s |
///
/// A browser takes [web] at every width and with every input: a narrow tab
/// is not a phone and a wide one is not a desktop window. The host picks the
/// preset of the platform it runs on, or builds its own.
@immutable
final class PresencePolicy {
  /// A policy with these values; see the class table for the presets'.
  const PresencePolicy({
    this.typingInterval = const Duration(seconds: 5),
    this.uploadInterval = const Duration(seconds: 4),
    this.stickerInterval = const Duration(seconds: 2),
    this.actionLife = const Duration(milliseconds: 5900),
    this.gameLife = const Duration(seconds: 30),
    this.heartbeat = const Duration(seconds: 55),
    this.onlineAfterShown = const Duration(seconds: 1),
    this.offlineDelay = const Duration(seconds: 2),
    this.idleOffline,
    this.heartbeatRetry = const Duration(seconds: 5),
    this.inferredOnline = const Duration(seconds: 30),
    this.quietPeerAfter = const Duration(seconds: 30),
    this.groupOnlinePoll = const Duration(seconds: 300),
  });

  /// Android: the reference the others are measured against.
  static const PresencePolicy android = PresencePolicy();

  /// The values the app uses unless the platform has its own: [android].
  static const PresencePolicy standard = android;

  /// iOS: a faster heartbeat and send, a longer life, offline at once.
  static const PresencePolicy ios = PresencePolicy(
    typingInterval: Duration(seconds: 1),
    uploadInterval: Duration(seconds: 5),
    stickerInterval: Duration(seconds: 1),
    actionLife: Duration(seconds: 8),
    gameLife: Duration(seconds: 8),
    heartbeat: Duration(seconds: 30),
    onlineAfterShown: Duration.zero,
    offlineDelay: Duration.zero,
    groupOnlinePoll: Duration(seconds: 30),
  );

  /// A desktop window: a slow heartbeat, offline a while after the window
  /// loses focus or the user leaves it idle.
  static const PresencePolicy desktop = PresencePolicy(
    uploadInterval: Duration(seconds: 5),
    stickerInterval: Duration(seconds: 5),
    actionLife: Duration(seconds: 6),
    gameLife: Duration(seconds: 10),
    heartbeat: Duration(seconds: 120),
    offlineDelay: Duration(seconds: 5),
    idleOffline: Duration(seconds: 30),
    groupOnlinePoll: Duration(seconds: 60),
  );

  /// A browser tab, at any width: offline on blur.
  static const PresencePolicy web = PresencePolicy(
    typingInterval: Duration(seconds: 6),
    uploadInterval: Duration(seconds: 5),
    stickerInterval: Duration(seconds: 6),
    actionLife: Duration(seconds: 6),
    gameLife: Duration(seconds: 6),
    heartbeat: Duration(seconds: 50),
    onlineAfterShown: Duration.zero,
    offlineDelay: Duration.zero,
    inferredOnline: Duration(seconds: 60),
    groupOnlinePoll: Duration(seconds: 60),
  );

  /// The shortest time between two typing actions the device sends to one
  /// chat (also recording, location, contact and game).
  final Duration typingInterval;

  /// The shortest time between two uploads of one kind sent to one chat.
  final Duration uploadInterval;

  /// The shortest time between two sticker choices sent to one chat.
  final Duration stickerInterval;

  /// How long a received action lives after it was last heard.
  final Duration actionLife;

  /// How long a received game action lives.
  final Duration gameLife;

  /// How often the device tells the server it is online while shown.
  final Duration heartbeat;

  /// How long the app is shown before it tells the server it is online.
  final Duration onlineAfterShown;

  /// How long the app is hidden before it tells the server it is offline;
  /// a show within it cancels the offline.
  final Duration offlineDelay;

  /// How long without the user's input the device goes offline while
  /// shown, or null when input does not matter.
  final Duration? idleOffline;

  /// The wait before the online is sent again after it failed.
  final Duration heartbeatRetry;

  /// How long a user whose status is hidden reads online after their
  /// message or send action.
  final Duration inferredOnline;

  /// How long the peer of a direct chat can have been offline before the
  /// device stops telling them what it does: they are not looking.
  final Duration quietPeerAfter;

  /// How often a watched group's online count is asked again.
  final Duration groupOnlinePoll;

  /// The shortest time between two sends of [kind] to one chat.
  Duration intervalOf(SendActionKind kind) => switch (kind) {
    SendActionKind.choosingSticker => stickerInterval,
    _ when kind.isUpload => uploadInterval,
    _ => typingInterval,
  };

  /// How long a received [kind] lives after it was last heard.
  Duration lifeOf(SendActionKind kind) => switch (kind) {
    SendActionKind.playingGame => gameLife,
    _ => actionLife,
  };

  @override
  bool operator ==(Object other) =>
      other is PresencePolicy &&
      other.typingInterval == typingInterval &&
      other.uploadInterval == uploadInterval &&
      other.stickerInterval == stickerInterval &&
      other.actionLife == actionLife &&
      other.gameLife == gameLife &&
      other.heartbeat == heartbeat &&
      other.onlineAfterShown == onlineAfterShown &&
      other.offlineDelay == offlineDelay &&
      other.idleOffline == idleOffline &&
      other.heartbeatRetry == heartbeatRetry &&
      other.inferredOnline == inferredOnline &&
      other.quietPeerAfter == quietPeerAfter &&
      other.groupOnlinePoll == groupOnlinePoll;

  @override
  int get hashCode => Object.hash(
    typingInterval,
    uploadInterval,
    stickerInterval,
    actionLife,
    gameLife,
    heartbeat,
    onlineAfterShown,
    offlineDelay,
    idleOffline,
    heartbeatRetry,
    inferredOnline,
    quietPeerAfter,
    groupOnlinePoll,
  );
}
