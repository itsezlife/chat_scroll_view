import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/send_action.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:meta/meta.dart';

/// One event of a [PresenceSource]'s live feed.
///
/// | Variant | Meaning |
/// | --- | --- |
/// | [PresenceSignal.action] | a member does something in a chat (again) |
/// | [PresenceSignal.cancel] | a member stopped what they did in a chat |
/// | [PresenceSignal.status] | a user's status changed |
@immutable
sealed class PresenceSignal {
  const PresenceSignal();

  /// [action] happens (or still happens) now.
  const factory PresenceSignal.action(SendAction action) =
      PresenceSignal$Action;

  /// [user] stopped acting in [chat].
  const factory PresenceSignal.cancel(CachedChatId chat, UserId user) =
      PresenceSignal$Cancel;

  /// [user]'s status is [status] now.
  const factory PresenceSignal.status(UserId user, UserStatus status) =
      PresenceSignal$Status;
}

/// A member acts.
final class PresenceSignal$Action extends PresenceSignal {
  /// [action] happens now.
  const PresenceSignal$Action(this.action);

  /// What happens.
  final SendAction action;

  @override
  bool operator ==(Object other) =>
      other is PresenceSignal$Action && other.action == action;

  @override
  int get hashCode => Object.hash(1, action);

  @override
  String toString() => 'PresenceSignal.action($action)';
}

/// A member stopped.
final class PresenceSignal$Cancel extends PresenceSignal {
  /// [user] stopped in [chat].
  const PresenceSignal$Cancel(this.chat, this.user);

  /// The chat.
  final CachedChatId chat;

  /// Who stopped.
  final UserId user;

  @override
  bool operator ==(Object other) =>
      other is PresenceSignal$Cancel &&
      other.chat == chat &&
      other.user == user;

  @override
  int get hashCode => Object.hash(2, chat, user);

  @override
  String toString() => 'PresenceSignal.cancel($chat, $user)';
}

/// A user's status changed.
final class PresenceSignal$Status extends PresenceSignal {
  /// [user] is [status] now.
  const PresenceSignal$Status(this.user, this.status);

  /// The user.
  final UserId user;

  /// Their status.
  final UserStatus status;

  @override
  bool operator ==(Object other) =>
      other is PresenceSignal$Status &&
      other.user == user &&
      other.status == status;

  @override
  int get hashCode => Object.hash(3, user, status);

  @override
  String toString() => 'PresenceSignal.status($user, $status)';
}
