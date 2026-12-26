/// Says when a message was sent, after a name: "at 13:32" for one of today.
/// [now] is the local time, [use24h] the device's setting.
typedef PlayerSentAt =
    String Function(
      DateTime sentAt, {
      required DateTime now,
      required bool use24h,
    });

/// Strings of the player bar: what it calls an item whose names are not known,
/// and what it tells as the speed changes.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class PlayerStrings {
  /// Player strings with every member given.
  const PlayerStrings({
    required this.you,
    required this.voiceKind,
    required this.roundKind,
    required this.unknownTitle,
    required this.unknownPerformer,
    required this.sentAt,
    required this.normalSpeed,
    required this.doubleSpeed,
    required this.speed,
    required this.holdForSpeeds,
  });

  /// The user, as the sender of what plays.
  final String you;

  /// What a voice message is called.
  final String voiceKind;

  /// What a round video is called.
  final String roundKind;

  /// A track without a name.
  final String unknownTitle;

  /// A track whose performer is not known.
  final String unknownPerformer;

  /// When a message was sent, after its sender's name.
  final PlayerSentAt sentAt;

  /// Tells that sound plays at its own speed again.
  final String normalSpeed;

  /// Tells that sound plays twice as fast.
  final String doubleSpeed;

  /// Tells that sound plays at a speed, given in digits ("1.5").
  final String Function(String speed) speed;

  /// The hint beside the speed button: holding it offers more speeds.
  final String holdForSpeeds;
}
