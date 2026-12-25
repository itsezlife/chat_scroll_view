import 'package:chat_scroll_view/chat_scroll_view.dart';

/// A message of a [TestChatSource]: only its id and whose it is matter.
final class TestMessage implements IChatMessage {
  TestMessage(this.id, {this.own = false});

  @override
  final int id;

  final bool own;

  @override
  String get sender => own ? 'me' : 'peer';

  @override
  DateTime get createdAt => DateTime(2026);

  @override
  DateTime get updatedAt => DateTime(2026);

  static bool isOwn(IChatMessage message) => (message as TestMessage).own;
}

/// A chat of messages 0 to [count] - 1, held in memory and never fetched.
final class TestChatSource extends ChatDataSource {
  TestChatSource(
    int count, {
    Set<int> omit = const {},
    Set<int> own = const {},
  }) {
    for (var id = 0; id < count; id++) {
      if (!omit.contains(id)) {
        upsertMessage(TestMessage(id, own: own.contains(id)));
      }
    }
    seedBoundaries(
      oldestKnownId: count == 0 ? null : 0,
      newestKnownId: count == 0 ? null : count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const [];
}
