import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:meta/meta.dart';

/// The terms an in-process server gives its rights on, the same in every
/// chat.
@immutable
final class ChatServerTerms {
  /// The demo's terms unless given.
  const ChatServerTerms({
    this.slowModeInterval = const Duration(seconds: 30),
    this.fileSizeLimit = 2000 * 1024 * 1024,
    this.unlock = 'boost',
  });

  /// How long a member waits between two sends in a chat in slow mode.
  final Duration slowModeInterval;

  /// The longest file the server takes, in bytes: 2000 MB unless given.
  final int fileSizeLimit;

  /// The opaque kind of what lifts a sticker ban: the chat's boosts.
  final String unlock;
}

/// What the user may do in a chat of the in-process server; what the server
/// answers for it is [rights].
///
/// A real host resolves its rights (creator, admin, a personal ban with its
/// date, the default ban, a boost) into outcomes; the demo names four
/// chats' worth of outcomes instead, so each denied form has a chat that
/// shows it. Which chat has which is the seed's (its chat's to say).
enum ChatServerRights {
  /// A member who may do everything, within the demo backend's limits.
  member,

  /// A channel the user reads but does not post in: the input row is the
  /// read-only bar.
  readOnly,

  /// A group whose admins banned some of what the user sends: photos and
  /// videos until a date, files and GIFs for everyone, voice for good, and
  /// stickers until the chat is boosted.
  banned,

  /// A group in slow mode: one send every 30 seconds.
  slowMode;

  /// What the server says of a chat with [rights] on its [terms], a dated ban
  /// ending at [bannedUntil]. A chat that names no rights leaves who writes in
  /// it to its kind.
  ///
  /// These chats let every message be edited, whoever sent it and however
  /// old, so that every edit can be tried on the messages they start with. A
  /// chat's default is the user's own messages, for a time.
  static ChatRights of(
    ChatServerRights? rights, {
    required DateTime bannedUntil,
    ChatServerTerms terms = const ChatServerTerms(),
  }) => ChatRights(
    writes: switch (rights) {
      null => null,
      readOnly => false,
      member || banned || slowMode => true,
    },
    media: switch (rights) {
      banned => {
        MediaKind.photo: DenialReason.restricted(until: bannedUntil),
        MediaKind.video: DenialReason.restricted(until: bannedUntil),
        MediaKind.file: const DenialReason.everyone(),
        MediaKind.animation: const DenialReason.everyone(),
        MediaKind.voice: const DenialReason.restricted(),
      },
      _ => const {},
    },
    stickers: rights == banned ? DenialReason.unlockable(terms.unlock) : null,
    fileSize: terms.fileSizeLimit,
    editsEveryMessage: true,
  );

  /// How long a member of a chat with these rights waits between two sends on
  /// [terms]; null outside slow mode.
  Duration? waitOn(ChatServerTerms terms) =>
      this == slowMode ? terms.slowModeInterval : null;
}
