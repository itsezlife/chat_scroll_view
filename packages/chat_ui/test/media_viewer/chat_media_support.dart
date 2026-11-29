import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';

MediaItem _item(String id, MediaItemKind kind) => MediaItem(
  id: MediaItemId(id),
  kind: kind,
  descriptor: ContentDescriptor(
    key: ContentKey.document('doc-$id'),
    size: const ContentSize(1200, 900),
  ),
);

/// A photo item [id].
MediaItem photo(String id) => _item(id, MediaItemKind.photo);

/// A video item [id].
MediaItem video(String id) => _item(id, MediaItemKind.video);

/// A GIF item [id].
MediaItem gif(String id) => _item(id, MediaItemKind.animation);

/// A file item [id].
MediaItem file(String id) => _item(id, MediaItemKind.file);

/// A message of the tests' chat: its media, whether it is protected, and
/// the client id that makes it a provisional row.
final class TestMessage implements IChatMessage {
  TestMessage(
    this.id, {
    this.media = const [],
    this.protected = false,
    this.clientId,
    this.text,
  }) : createdAt = DateTime(2026, 1, 1).add(Duration(minutes: id)),
       updatedAt = DateTime(2026, 1, 1).add(Duration(minutes: id));

  @override
  final int id;

  @override
  String get sender => 'sender $id';

  @override
  final DateTime createdAt;

  @override
  final DateTime updatedAt;

  final List<MediaItem> media;
  final bool protected;
  final String? clientId;
  final String? text;

  /// The tests' entries mapping.
  static List<ChatMediaEntry> entriesOf(IChatMessage message) => [
    if (message case final TestMessage message)
      for (final item in message.media)
        ChatMediaEntry(
          messageId: message.id,
          item: item,
          sender: message.sender,
          date: message.createdAt,
          caption: message.text,
          messageProtected: message.protected,
        ),
  ];
}

/// A chat held in memory, read as an archive.
final class TestChatSource extends ChatDataSource
    implements ChatMessageArchive {
  TestChatSource(List<TestMessage> messages) {
    for (final message in messages) {
      _messages[message.id] = message;
    }
    if (messages.isNotEmpty) {
      seedBoundaries(
        oldestKnownId: messages.first.id,
        newestKnownId: messages.last.id,
        reachedOldest: true,
        reachedNewest: true,
      );
    }
  }

  final Map<int, IChatMessage> _messages = {};

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => messagesBetween(fromId, toId);

  /// Every range the archive was read for: `(fromId, toId)`.
  final List<(int, int)> read = [];

  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async {
    read.add((fromId, toId));
    return [
      for (var id = fromId; id <= toId; id++)
        if (getMessage(id) ?? _messages[id] case final message?)
          if (!pendingRemovalIds.contains(id)) message,
    ];
  }
}

/// A chat that only answers range fetches, recording each.
final class FetchingChatSource extends ChatDataSource {
  FetchingChatSource(List<TestMessage> messages) {
    for (final message in messages) {
      _messages[message.id] = message;
    }
    seedBoundaries(
      oldestKnownId: messages.first.id,
      newestKnownId: messages.last.id,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  final Map<int, IChatMessage> _messages = {};

  /// Every range fetched: `(fromId, toId)`.
  final List<(int, int)> fetched = [];

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    fetched.add((fromId, toId));
    return [for (var id = fromId; id <= toId; id++) ?_messages[id]];
  }
}
