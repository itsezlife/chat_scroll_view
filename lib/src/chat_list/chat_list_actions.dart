import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;
import 'package:meta/meta.dart';

/// The account's rules the chat list's actions follow: which chat is the
/// user's own saved chat, how many chats a folder pins, how many chat
/// filters an account has and how many chats one names.
@immutable
final class ChatListActionPolicy {
  /// A policy; [isSaved] names the user's own saved chat (none by default),
  /// [pinLimit] the most pinned chats of the main list and
  /// [archivePinLimit] of the archive.
  const ChatListActionPolicy({
    this.isSaved = _none,
    this.pinLimit = defaultPinLimit,
    this.archivePinLimit = defaultArchivePinLimit,
    this.filterLimit = defaultFilterLimit,
    this.filterChatLimit = defaultFilterChatLimit,
  });

  /// The most chats the main list pins by default.
  static const int defaultPinLimit = 5;

  /// The most chats the archive pins by default.
  static const int defaultArchivePinLimit = 100;

  /// The most chat filters an account has by default.
  static const int defaultFilterLimit = 10;

  /// The most chats one filter names by default, always shown and pinned
  /// together (so its pins are this less its always shown chats).
  static const int defaultFilterChatLimit = 100;

  static bool _none(ChatSummary chat) => false;

  /// Whether [ChatSummary] is the user's own saved chat: it is never
  /// archived, and its delete takes its history.
  final bool Function(ChatSummary chat) isSaved;

  /// The most pinned chats of the main list.
  final int pinLimit;

  /// The most pinned chats of the archive.
  final int archivePinLimit;

  /// The most chat filters.
  final int filterLimit;

  /// The most chats one filter names (always shown and pinned).
  final int filterChatLimit;

  /// The most pinned chats of [folder].
  int pinLimitOf(ChatFolder folder) =>
      folder == ChatFolder.archive ? archivePinLimit : pinLimit;

  /// Whether pinning [adding] more chats of [folder] stays within its
  /// limit, with [pinned] pinned there now.
  bool canPin(ChatFolder folder, {required int pinned, required int adding}) =>
      pinned + adding <= pinLimitOf(folder);
}

/// What the chat list offers for some chats (the selected ones, or one in
/// a preview's menu), each action in the form that applies to all of them.
///
/// | Action | Offered as | When |
/// | --- | --- | --- |
/// | read | mark as read ([markRead] true) | any chat has unread messages or is marked unread |
/// | read | mark as unread ([markRead] false) | otherwise |
/// | pin | pin ([pin] true) | any chat is not pinned |
/// | pin | unpin ([pin] false) | every chat is pinned |
/// | mute | unmute ([mute] false) | any chat is muted |
/// | mute | mute ([mute] true) | otherwise |
/// | archive | unarchive ([archive] false) | any chat is in the archive |
/// | archive | archive ([archive] true) | otherwise, when any chat is not the user's saved chat |
/// | archive | none ([archive] null) | only the saved chat |
/// | delete | always | — |
///
/// Pure: the selection's header and a preview's menu read the same rules.
@immutable
final class ChatListActions {
  const ChatListActions._({
    required this.chats,
    required this.markRead,
    required this.pin,
    required this.mute,
    required this.archive,
  });

  /// The actions on [chats] under [policy]; none for no chats.
  factory ChatListActions.of(
    Iterable<ChatSummary> chats, {
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) {
    final all = [...chats];
    final inArchive = all.any((chat) => chat.folder == ChatFolder.archive);
    return ChatListActions._(
      chats: {for (final chat in all) chat.chat},
      markRead: all.any((chat) => chat.unreadCount > 0 || chat.markedUnread),
      pin: all.any((chat) => chat.pinnedRank == null) || all.isEmpty,
      mute: !all.any((chat) => chat.muted),
      archive: switch ((inArchive, all.any((chat) => !policy.isSaved(chat)))) {
        (true, _) => false,
        (false, true) => true,
        (false, false) => null,
      },
    );
  }

  /// The chats the actions are on.
  final Set<CachedChatId> chats;

  /// Mark as read when true, as unread when false.
  final bool markRead;

  /// Pin when true, unpin when false.
  final bool pin;

  /// Mute when true, unmute when false.
  final bool mute;

  /// Archive when true, unarchive when false; null when not offered.
  final bool? archive;

  @override
  bool operator ==(Object other) =>
      other is ChatListActions &&
      other.chats.length == chats.length &&
      other.chats.containsAll(chats) &&
      other.markRead == markRead &&
      other.pin == pin &&
      other.mute == mute &&
      other.archive == archive;

  @override
  int get hashCode =>
      Object.hash(Object.hashAllUnordered(chats), markRead, pin, mute, archive);

  @override
  String toString() =>
      'ChatListActions(${chats.length} chats, read: $markRead, pin: $pin, '
      'mute: $mute, archive: $archive)';
}
