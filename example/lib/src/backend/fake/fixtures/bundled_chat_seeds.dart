import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';

/// The bundled comments and what follows them: a round of bodies, the media
/// messages, then the bodies that close the chat, all dated the same.
final class ChatSeed$Comments implements ChatSeed {
  /// The comments of [_assets], then [bodies], [media] and [closing] (by
  /// [closingSender], a member by rotation when null) dated [at].
  factory ChatSeed$Comments(
    CommentsAssets assets, {
    required DateTime at,
    List<String> bodies = const [],
    List<SeedMediaMessage> media = const [],
    List<String> closing = const [],
    SeedPerson? closingSender,
  }) => ChatSeed$Comments._(
    assets,
    _tailOf(
      from: assets.manifest.totalMessages,
      senders: assets.senders,
      at: at,
      bodies: bodies,
      media: media,
      closing: closing,
      closingSender: closingSender,
    ),
  );

  /// The seed of a chat of the list: [history] over the comments of [assets]
  /// and [media] after them; a history of the user's own
  /// ([SeedChatHistory.ownBy]) has no comments, and every message is theirs.
  factory ChatSeed$Comments.of(
    CommentsAssets assets,
    SeedChatHistory history, {
    required DateTime at,
    List<SeedMediaMessage> media = const [],
  }) => switch (history.ownBy) {
    final user? => ChatSeed$Comments._(
      null,
      _tailOf(
        from: 0,
        senders: [SeedPerson.self(user)],
        at: at,
        media: history.ownMedia(media),
        closing: history.closing,
        closingSender: SeedPerson.self(user),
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

  /// Null too for a history that ends with the comments, which are read a file
  /// at a time.
  @override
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
    required List<SeedPerson> senders,
    required DateTime at,
    required List<SeedMediaMessage> media,
    required List<String> closing,
    required SeedPerson? closingSender,
    List<String> bodies = const [],
  }) {
    ChatMessage$User text(int id, SeedPerson sender, String body) =>
        ChatMessage$User(
          id: id,
          sender: sender.name,
          senderId: sender.id,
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
  IChatMessage? get newest => count == 0 ? null : _messages.message(count - 1);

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
