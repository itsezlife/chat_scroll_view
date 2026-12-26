import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';

/// What the backend says of its chats.
final class AccountChats$Supabase implements AccountChats {
  /// The chats of a server that is asked nothing about them yet.
  const AccountChats$Supabase();

  /// The longest file the server takes: 2000 MB.
  static const int fileSizeLimit = 2000 * 1024 * 1024;

  // What the server says of every chat, so nothing is asked. It has no answer
  // yet for a member's rights: who writes is the chat's kind's, every edit may
  // be tried on whoever's message, and the server refuses what it does not
  // take, which the outbox tells as a denial. It counts no members, and its
  // messages carry their files as media, none by an id. That the user is in
  // the chat is not said here but by the account's list.
  @override
  Future<ChatFacts> facts(ChatId chat) async => const ChatFacts(
    rights: ChatRights(fileSize: fileSizeLimit, editsEveryMessage: true),
  );
}
