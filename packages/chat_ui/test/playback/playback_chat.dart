import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';

import 'playback_entries.dart';

/// A message of the tests' chat and what of it plays.
final class SoundMessage implements IChatMessage {
  const SoundMessage(this.id, [this.entries = const [], this.clientId]);

  /// A message that is one voice.
  factory SoundMessage.voice(int id, {String? item, bool isOpened = false}) =>
      SoundMessage(id, [voiceEntry(id, id: item, isOpened: isOpened)]);

  @override
  final int id;
  final List<ChatPlaybackEntry> entries;
  final String? clientId;

  @override
  String get sender => 'sender';

  @override
  DateTime get createdAt => DateTime(2026, 1, 1).add(Duration(minutes: id));

  @override
  DateTime get updatedAt => createdAt;

  static List<ChatPlaybackEntry> entriesOf(IChatMessage message) => [
    for (final entry in (message as SoundMessage).entries)
      ChatPlaybackEntry(
        chat: entry.chat,
        messageId: message.id,
        item: entry.item,
        isIncoming: entry.isIncoming,
        isOpened: entry.isOpened,
      ),
  ];
}

/// What the server and the device's cache hold of the chat; every data source
/// opened on it reads this.
final class SoundServer {
  SoundServer(Iterable<SoundMessage> messages) {
    for (final message in messages) {
      this.messages[message.id] = message;
    }
  }

  final Map<int, SoundMessage> messages = {};

  /// Every read of a data source, `(from, to)`.
  final List<(int, int)> reads = [];

  /// What the next read fails with; used up by it.
  Exception? failNext;

  /// The histories opened for a player and not closed yet.
  int open = 0;

  /// Who hears the account's changes of the chat.
  final List<void Function(SyncChatChanges)> followers = [];

  /// A history for a player, closed with it.
  ChatPlaybackHistory history() {
    final source = SoundChat(this);
    open++;
    return ChatPlaybackHistory(
      source: source,
      follow: (listener) {
        followers.add(listener);
        return () => followers.remove(listener);
      },
      onClose: () {
        open--;
        source.dispose();
      },
    );
  }

  /// Tells everyone who follows the chat.
  void tell(SyncChatChanges changes) {
    for (final follower in [...followers]) {
      follower(changes);
    }
  }
}

/// A data source over the whole chat of a [SoundServer], as a screen has one.
final class SoundChat extends ChatDataSource {
  SoundChat(this.server) {
    identityOf = (message) => (message as SoundMessage).clientId;
    final ids = server.messages.keys.toList()..sort();
    if (ids.isEmpty) return;
    seedBoundaries(
      oldestKnownId: ids.first,
      newestKnownId: ids.last,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  final SoundServer server;

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    server.reads.add((fromId, toId));
    if (server.failNext case final error?) {
      server.failNext = null;
      throw error;
    }
    return [for (var id = fromId; id <= toId; id++) ?server.messages[id]];
  }
}
