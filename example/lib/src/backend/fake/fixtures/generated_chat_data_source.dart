import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/placed_rows.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;

/// In-memory [ChatDataSource] that synthesizes messages on demand.
///
/// Pass [messageCount] to define ids `0..messageCount-1`. Content is
/// deterministic ([GeneratedMessages]): the same id always yields the same
/// text until [updateMessage] / [editMessage] replaces it.
///
/// [sendMessage] and [editMessage] store the body the composer sent, already
/// detected and encoded, as given.
///
/// ```dart
/// final ds = GeneratedChatDataSource(messageCount: 10_000);
/// ```
///
/// Every message is made on demand, so it is its own [ChatMessageArchive]:
/// a scan of the chat reads it without [fetchDelay].
///
/// The generated rows are its shipped history: the deletes and edits the
/// chat's server keeps of them ([followHistoryChanges]) apply to each one
/// it makes, so they outlive a restart.
class GeneratedChatDataSource extends ChatDataSource
    with PlacedRows
    implements ChatMessageArchive, HistoryChangesSource {
  /// Creates a data source with [messageCount] synthetic messages.
  GeneratedChatDataSource({
    required int messageCount,
    GeneratedMessageStyle style = GeneratedMessageStyle.varied,
    int seed = 42,
    List<String> senders = GeneratedMessages.defaultSenders,
    this.fetchDelay = Duration.zero,
    List<String>? showcase,
    DateTime? baseTime,
  }) : _messages = GeneratedMessages(
         count: messageCount,
         style: style,
         seed: seed,
         senders: senders,
         showcase: showcase,
         baseTime: baseTime,
       ) {
    if (messageCount > 0) {
      seedBoundaries(
        oldestKnownId: 0,
        newestKnownId: messageCount - 1,
        reachedOldest: true,
        reachedNewest: true,
      );
    } else {
      seedBoundaries(reachedOldest: true, reachedNewest: true);
    }
  }

  final GeneratedMessages _messages;

  /// Number of messages available at construction (`0..messageCount-1`).
  int get messageCount => _messages.count;

  /// Artificial latency applied to every [fetchRange] (demo / stress tests).
  final Duration fetchDelay;

  HistoryChanges _$history = HistoryChanges();

  @override
  void followHistoryChanges(HistoryChanges changes) {
    _$history = changes;
    if (messageCount <= 0) return;
    switch (changes.keptSpan(0, messageCount - 1)) {
      case (:final oldest, :final newest):
        seedBoundaries(oldestKnownId: oldest, newestKnownId: newest);
      case null:
        seedBoundaries(oldestKnownId: null, newestKnownId: null);
    }
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    if (fetchDelay > Duration.zero) {
      await Future<void>.delayed(fetchDelay);
    }
    return messagesBetween(fromId, toId);
  }

  /// The messages of `[fromId, toId]` as the chat holds them now, without
  /// [fetchDelay]: a row the engine holds, else one the host placed
  /// ([PlacedRows]), else the generated one.
  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async {
    if (messageCount <= 0 && newestKnownId == null) return const [];

    final upper = newestKnownId ?? messageCount - 1;
    if (upper < 0) return const [];

    final lo = fromId.clamp(0, upper);
    final hi = toId.clamp(0, upper);

    final result = <IChatMessage>[];
    for (var id = lo; id <= hi; id++) {
      if (_isLocallyRemoved(id)) continue;
      final cached = getMessage(id);
      if (cached != null) {
        result.add(cached);
        continue;
      }
      // A row the host placed (a send, an edit) outlives the chunk's
      // eviction.
      if (placedRow(id) case final placed?) {
        result.add(placed);
        continue;
      }
      if (id < messageCount) {
        if (_$history.apply(_messages.message(id)) case final message?) {
          result.add(message);
        }
      }
    }
    return result;
  }

  /// Demo integrator: append a new message at the tail via [insertMessage].
  ///
  /// Stores [content] as given: it is the body the composer sent.
  /// [payload] is the rest of what it sent (its link preview and
  /// `invertMedia`), kept as a received message carries it.
  UserChatMessage sendMessage({
    required String sender,
    required String content,
    Map<String, Object?> payload = const {},
  }) {
    final id = nextInsertId;
    final now = DateTime.now();
    final message = UserChatMessage(
      id: id,
      sender: sender,
      senderId: AccountSession$Fake.idOf(sender),
      createdAt: now,
      updatedAt: now,
      content: content,
      payload: payload,
    );
    insertMessage(message, reason: 'demo-send');
    return message;
  }

  /// Demo integrator: edit an existing message via [updateMessage].
  ///
  /// Stores [newContent] as given, like [sendMessage]; the message keeps its
  /// media and payload.
  void editMessage(UserChatMessage message, String newContent) {
    updateMessage(
      UserChatMessage(
        id: message.id,
        sender: message.sender,
        senderId: message.senderId,
        createdAt: message.createdAt,
        updatedAt: DateTime.now(),
        content: newContent,
        media: message.media,
        payload: message.payload,
      ),
      reason: 'demo-edit',
    );
  }

  /// Demo integrator: delete one or more messages via [removeMessages].
  @override
  void removeMessages(Iterable<int> ids, {Object? reason}) =>
      super.removeMessages(ids, reason: reason ?? 'demo-delete');

  bool _isLocallyRemoved(int id) => pendingRemovalIds.contains(id);
}
