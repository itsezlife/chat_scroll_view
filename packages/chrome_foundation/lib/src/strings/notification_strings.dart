/// Strings of message notifications: the system notifications' words,
/// actions and channels, and the in-app banner's.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. The words of what a message is (a photo, a voice message)
/// are the chat list's (`ChatListStrings`), not repeated here.
final class NotificationStrings {
  /// Notification strings with every member given.
  const NotificationStrings({
    required this.newMessage,
    required this.reply,
    required this.summary,
    required this.senderInChat,
    required this.senderLine,
    required this.privateChats,
    required this.groups,
    required this.channels,
    required this.inApp,
    required this.other,
    required this.bannerHint,
  });

  /// The words of a notice whose preview is hidden: "New message".
  final String newMessage;

  /// The reply action: "Reply".
  final String reply;

  /// The summary over several chats: "5 new messages from 2 chats".
  final String Function(int messages, int chats) summary;

  /// A group's sender before the chat: "Anna @ Team".
  final String Function(String sender, String chat) senderInChat;

  /// A group's sender before the words: "Anna: hello".
  final String Function(String sender, String text) senderLine;

  /// The notification channel or category of private chats.
  final String privateChats;

  /// The notification channel or category of groups.
  final String groups;

  /// The notification channel or category of channels.
  final String channels;

  /// The notification channel of notices posted while the app is in front.
  final String inApp;

  /// The notification channel of everything else (the summary).
  final String other;

  /// The in-app banner's spoken hint: "Double tap to open the chat".
  final String bannerHint;
}
