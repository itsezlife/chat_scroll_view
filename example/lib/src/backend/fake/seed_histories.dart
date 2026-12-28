import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';

/// The messages an account's chats start with, made when asked: they are read
/// from the app bundle or generated.
abstract interface class SeedHistories {
  /// No messages in any chat.
  const factory SeedHistories.none() = SeedHistories$None;

  /// What [chatId] starts with; the messages with no time of their own are
  /// dated [at]. The chat opens with it and the chat list counts from it, so
  /// what comes later is unread in both.
  Future<ChatSeed> of(ChatId chatId, {required DateTime at});
}

/// See [SeedHistories.none].
final class SeedHistories$None implements SeedHistories {
  /// See [SeedHistories.none].
  const SeedHistories$None();

  @override
  Future<ChatSeed> of(ChatId chatId, {required DateTime at}) async =>
      const ChatSeed.empty();
}
