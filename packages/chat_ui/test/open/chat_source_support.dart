import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/open/unread_boundary_controller.dart';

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

/// Unread boundaries over a scroll controller with no viewport.
final class ChatScrollControllerRig {
  final ChatScrollController controller = ChatScrollController();
  final List<UnreadBoundaryController> _boundaries = [];

  /// A boundary of [source], none placed.
  UnreadBoundaryController boundaryOf(ChatDataSource source) {
    final boundary = UnreadBoundaryController(
      dataSource: source,
      controller: controller,
      isSelfMessage: TestMessage.isOwn,
    );
    _boundaries.add(boundary);
    return boundary;
  }

  void dispose() {
    for (final boundary in _boundaries) {
      boundary.dispose();
    }
    controller.dispose();
  }
}
