import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/presence_signal.dart';
import 'package:content_model/src/presence/send_action.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:meta/meta.dart';

/// Thrown by a [PresenceSource] that could not reach the server: presence
/// keeps what it has and asks again on the next trigger.
final class PresenceUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const PresenceUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => 'PresenceUnreachable($cause)';
}

/// How many [members] a group has and how many of them are [online] now.
@immutable
final class ChatOnline {
  /// [online] of [members].
  const ChatOnline({required this.members, required this.online})
    : assert(members >= 0 && online >= 0, 'Counts are never below zero');

  /// Everyone in the chat.
  final int members;

  /// Those online now, the user among them when online.
  final int online;

  @override
  bool operator ==(Object other) =>
      other is ChatOnline && other.members == members && other.online == online;

  @override
  int get hashCode => Object.hash(members, online);

  @override
  String toString() => 'ChatOnline($online of $members)';
}

/// The server side of presence: the live feed of send actions and statuses,
/// the statuses on request, and the device's own status and send actions.
///
/// Nothing of it is stored on either side: a send action lives a few
/// seconds, and a status a device may have missed is asked again
/// ([statuses]) whenever the feed may have dropped one.
///
/// ## Failure
///
/// Every request throws [PresenceUnreachable] when the server cannot be
/// reached; any other throw is the server refusing. A send action is never
/// retried (the next one supersedes it); the own status is sent again on
/// the next heartbeat.
abstract interface class PresenceSource {
  /// Starts the live feed for the signed-in user: [onSignal] with each
  /// signal, [onLink] with each change of the feed's link (`up: true`
  /// after a drop is a resubscribe: anything in between is lost).
  ///
  /// The returned function stops the feed; calling it again does nothing,
  /// and no callback runs after it.
  void Function() listen({
    required void Function(PresenceSignal signal) onSignal,
    required void Function({required bool up}) onLink,
  });

  /// The statuses of [users] the signed-in user may see; a user they may
  /// not see (shares no chat with them) is left out.
  Future<Map<UserId, UserStatus>> statuses(Iterable<UserId> users);

  /// The member and online counts of the group [chat].
  Future<ChatOnline> chatOnline(CachedChatId chat);

  /// Tells the server the user is online (the server grants it for a while)
  /// or went offline; answers the server's time at the answer, which sets
  /// the device's clock offset for the `until` of statuses.
  Future<DateTime> setOnline({required bool online});

  /// Tells the members of [chat] the user does [kind] now; null cancels the
  /// user's action there.
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind);
}
