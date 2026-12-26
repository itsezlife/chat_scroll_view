import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;

/// The history one chat of the in-process server starts with: the messages
/// `0..count-1`, the same ones at every read. What the user deletes and edits
/// of them is the server's to keep, not the seed's.
abstract interface class ChatSeed {
  /// No messages.
  const factory ChatSeed.empty() = ChatSeed$Empty;

  /// How many messages it has.
  int get count;

  /// The newest message; null for an empty history, and for one whose end is
  /// known only once read.
  IChatMessage? get newest;

  /// The messages of `[fromId, toId]`, ascending. [inPlace] spawns nothing:
  /// for the rows a chat waits on as it opens.
  Future<List<IChatMessage>> read(int fromId, int toId, {bool inPlace});
}

/// See [ChatSeed.empty].
final class ChatSeed$Empty implements ChatSeed {
  /// See [ChatSeed.empty].
  const ChatSeed$Empty();

  @override
  int get count => 0;

  @override
  IChatMessage? get newest => null;

  @override
  Future<List<IChatMessage>> read(
    int fromId,
    int toId, {
    bool inPlace = false,
  }) async => const [];
}
