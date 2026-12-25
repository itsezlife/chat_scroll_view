import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';

/// The history one chat of the in-process server starts with: the messages
/// `0..count-1`, the same ones at every read. What the user deletes and edits
/// of them is the server's to keep, not the seed's.
abstract interface class ChatSeed {
  /// How many messages it has.
  int get count;

  /// The messages of `[fromId, toId]`, ascending. [inPlace] spawns nothing:
  /// for the rows a chat waits on as it opens.
  Future<List<IChatMessage>> read(int fromId, int toId, {bool inPlace});
}

/// The bundled comments and what follows them: a round of bodies, the media
/// messages, then the bodies that close the chat, all dated the same.
final class ChatSeed$Comments implements ChatSeed {
  /// The comments of [_assets], then [bodies], [media] and [closing] (by
  /// [closingSender], a member by rotation when null) dated [at].
  factory ChatSeed$Comments(
    CommentsAssets assets, {
    required DateTime at,
    List<String> bodies = const [],
    List<DemoMediaMessage> media = const [],
    List<String> closing = const [],
    String? closingSender,
  }) => ChatSeed$Comments._(
    assets,
    _tailOf(
      from: assets.manifest.totalMessages,
      senders: assets.manifest.senders,
      at: at,
      bodies: bodies,
      media: media,
      closing: closing,
      closingSender: closingSender,
    ),
  );

  /// The seed of a chat of the list: [history] over the comments of [assets]
  /// and [media] after them; a history of the user's own
  /// ([DemoChatHistory.ownBy]) has no comments, and every message is theirs.
  factory ChatSeed$Comments.of(
    CommentsAssets assets,
    DemoChatHistory history, {
    required DateTime at,
    List<DemoMediaMessage> media = const [],
  }) => switch (history.ownBy) {
    final user? => ChatSeed$Comments._(
      null,
      _tailOf(
        from: 0,
        senders: [user],
        at: at,
        media: history.ownMedia(media),
        closing: history.closing,
        closingSender: user,
      ),
    ),
    null => ChatSeed$Comments(
      assets,
      at: at,
      media: media,
      closing: history.closing,
      closingSender: history.closingSender,
    ),
  };

  const ChatSeed$Comments._(this._assets, this._tail);

  // Null for a history of the user's own.
  final CommentsAssets? _assets;

  // The messages after the comments, from the first id after them on.
  final List<IChatMessage> _tail;

  int get _comments => _assets?.manifest.totalMessages ?? 0;

  @override
  int get count => _comments + _tail.length;

  /// The newest message; null for an empty history, and for one that ends
  /// with the comments, which are read a file at a time.
  IChatMessage? get newest => _tail.lastOrNull;

  @override
  Future<List<IChatMessage>> read(
    int fromId,
    int toId, {
    bool inPlace = false,
  }) async => [
    ...?await _assets?.read(fromId, toId, inPlace: inPlace),
    for (final message in _tail)
      if (message.id >= fromId && message.id <= toId) message,
  ];

  static List<IChatMessage> _tailOf({
    required int from,
    required List<String> senders,
    required DateTime at,
    required List<DemoMediaMessage> media,
    required List<String> closing,
    required String? closingSender,
    List<String> bodies = const [],
  }) {
    ChatMessage$User text(int id, String sender, String body) =>
        ChatMessage$User(
          id: id,
          sender: sender,
          senderId: AccountSession$Fake.idOf(sender),
          createdAt: at,
          updatedAt: at,
          content: ChatBodyMarkdown.received(body),
        );
    final mediaFrom = from + bodies.length;
    final closingFrom = mediaFrom + media.length;
    return [
      for (final (i, body) in bodies.indexed)
        text(from + i, senders[i % senders.length], body),
      for (final (i, message) in media.indexed)
        message.toMessage(
          id: mediaFrom + i,
          sender: senders[(bodies.length + i) % senders.length],
          time: at,
        ),
      for (final (i, body) in closing.indexed)
        text(
          closingFrom + i,
          closingSender ?? senders[(closingFrom + i) % senders.length],
          body,
        ),
    ];
  }
}

/// Synthetic messages.
final class ChatSeed$Generated implements ChatSeed {
  /// The messages of [_messages].
  const ChatSeed$Generated(this._messages);

  final GeneratedMessages _messages;

  @override
  int get count => _messages.count;

  @override
  Future<List<IChatMessage>> read(
    int fromId,
    int toId, {
    bool inPlace = false,
  }) async => [
    for (var id = fromId < 0 ? 0 : fromId; id <= toId && id < count; id++)
      _messages.message(id),
  ];
}
