import 'dart:math' as math;

import 'package:content_model/content_model.dart';

/// An in-memory [UnreadReactionsSource] for tests.
///
/// Every request is recorded in [requests] before it answers, and fails
/// with [ReactionsUnreachable] while [unreachable], or with [failure] when
/// set.
final class FakeUnreadReactionsSource implements UnreadReactionsSource {
  /// A server where [unread] holds each chat's messages with an unread
  /// reaction. The map is the caller's to change.
  FakeUnreadReactionsSource(this.unread);

  /// The messages with an unread reaction, by chat.
  final Map<CachedChatId, Set<int>> unread;

  /// The chat of every request, in order.
  final List<CachedChatId> requests = [];

  /// Whether every request fails with [ReactionsUnreachable].
  bool unreachable = false;

  /// When non-null, every request fails with it (the server refusing).
  Exception? failure;

  @override
  Future<int?> oldest(CachedChatId chat) async {
    requests.add(chat);
    if (unreachable) throw const ReactionsUnreachable('fake: unreachable');
    if (failure case final failure?) throw failure;
    return switch (unread[chat]) {
      final messages? when messages.isNotEmpty => messages.reduce(math.min),
      _ => null,
    };
  }
}
