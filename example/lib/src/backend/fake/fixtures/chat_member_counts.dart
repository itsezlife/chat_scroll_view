import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';

/// Made-up sizes of the demo's groups and channels, which no server counts:
/// the header says one, always the same for a chat.
abstract final class ChatMemberCounts {
  /// How many members the group [chatId] has.
  static int membersOf(ChatId chatId) => chatId.length * 7 + 3;

  /// How many subscribers the channel [chatId] has.
  static int subscribersOf(ChatId chatId) => chatId.length * 113 + 9;
}
