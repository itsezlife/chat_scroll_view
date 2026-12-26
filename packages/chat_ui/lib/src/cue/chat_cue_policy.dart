import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';

/// Which moments of the cue door a chat's messages are, and when. What each
/// moment plays is the door's table; this says only whether it is one.
///
/// | | [android] | [iOS] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | [ticksOutsideChat] | no | no | no | yes |
/// | [ticksSilentSends] | no | no | no | yes |
/// | [playsPostedNotices] | no | no | no | yes |
///
/// The desktop's rows of the door's table have no ticks, so its first two
/// answers are heard only with a table of the host's.
///
/// A plain value to start from: replace a part with [copyWith], or write
/// another. A null moment is never raised.
@immutable
final class ChatCuePolicy {
  /// Creates a policy.
  const ChatCuePolicy({
    this.sent = ChromeMoment.messageSent,
    this.received = ChromeMoment.messageReceived,
    this.notice = ChromeMoment.noticeArrived,
    this.ticksOutsideChat = false,
    this.ticksSilentSends = false,
    this.playsPostedNotices = false,
  });

  /// The preset of [platform]; a browser ([web]) has its own on every system.
  factory ChatCuePolicy.forPlatform(
    TargetPlatform platform, {
    bool web = kIsWeb,
  }) => web
      ? ChatCuePolicy.web
      : switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => android,
          TargetPlatform.iOS => iOS,
          TargetPlatform.linux ||
          TargetPlatform.macOS ||
          TargetPlatform.windows => desktop,
        };

  /// Android's.
  static const ChatCuePolicy android = ChatCuePolicy();

  /// iOS's.
  static const ChatCuePolicy iOS = ChatCuePolicy();

  /// The desktop's.
  static const ChatCuePolicy desktop = ChatCuePolicy();

  /// The browser's, on any device.
  static const ChatCuePolicy web = ChatCuePolicy(
    ticksOutsideChat: true,
    ticksSilentSends: true,
    playsPostedNotices: true,
  );

  /// The server confirmed a message the user sent.
  final ChromeMoment? sent;

  /// A message arrived in the open chat.
  final ChromeMoment? received;

  /// A notice is shown inside the app.
  final ChromeMoment? notice;

  /// Whether a sent message is [sent] in a chat that is not on screen too.
  final bool ticksOutsideChat;

  /// Whether a message sent without a sound for the others is [sent] too.
  final bool ticksSilentSends;

  /// Whether the app plays the sound of a notification that the system posts
  /// while the app is in front. Otherwise the system plays it, by the
  /// notification's own channel.
  final bool playsPostedNotices;

  /// A copy with the given values replaced. The moments are given as
  /// functions so that a null can be told from one left alone.
  ChatCuePolicy copyWith({
    ValueGetter<ChromeMoment?>? sent,
    ValueGetter<ChromeMoment?>? received,
    ValueGetter<ChromeMoment?>? notice,
    bool? ticksOutsideChat,
    bool? ticksSilentSends,
    bool? playsPostedNotices,
  }) => ChatCuePolicy(
    sent: sent == null ? this.sent : sent(),
    received: received == null ? this.received : received(),
    notice: notice == null ? this.notice : notice(),
    ticksOutsideChat: ticksOutsideChat ?? this.ticksOutsideChat,
    ticksSilentSends: ticksSilentSends ?? this.ticksSilentSends,
    playsPostedNotices: playsPostedNotices ?? this.playsPostedNotices,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatCuePolicy &&
          other.sent == sent &&
          other.received == received &&
          other.notice == notice &&
          other.ticksOutsideChat == ticksOutsideChat &&
          other.ticksSilentSends == ticksSilentSends &&
          other.playsPostedNotices == playsPostedNotices;

  @override
  int get hashCode => Object.hash(
    sent,
    received,
    notice,
    ticksOutsideChat,
    ticksSilentSends,
    playsPostedNotices,
  );
}
