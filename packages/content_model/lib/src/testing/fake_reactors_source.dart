import 'dart:math' as math;

import 'package:content_model/content_model.dart';
import 'package:content_model/src/testing/fake_gate.dart';

/// One [ReactorsSource.page] asked.
typedef ReactorsRequest = ({
  CachedChatId chat,
  int message,
  Reaction? only,
  String? cursor,
  int limit,
});

/// An in-memory [ReactorsSource] for tests.
///
/// Every request is recorded in [requests] before it answers, waits while
/// [pause]d, and fails with [ReactionsUnreachable] while [unreachable], or
/// with [failure] when set.
final class FakeReactorsSource implements ReactorsSource {
  /// A server where [reactors] holds each message's list, the newest first;
  /// a message missing from it has no readable reactors. The map is the
  /// caller's to change.
  FakeReactorsSource(this.reactors);

  /// Each message's reactors, the newest first.
  final Map<(CachedChatId, int), List<Reactor>> reactors;

  /// Every page asked, in order.
  final List<ReactorsRequest> requests = [];

  /// Whether every request fails with [ReactionsUnreachable].
  bool unreachable = false;

  /// When non-null, every request fails with it (the server refusing).
  Exception? failure;

  final FakeGate _gate = FakeGate();

  /// Holds every later answer until [resume].
  void pause() => _gate.pause();

  /// Releases the answers [pause] holds.
  void resume() => _gate.resume();

  @override
  Future<ReactorsPage> page(
    CachedChatId chat,
    int message, {
    required int limit,
    Reaction? only,
    String? cursor,
  }) async {
    requests.add((
      chat: chat,
      message: message,
      only: only,
      cursor: cursor,
      limit: limit,
    ));
    await _gate.turn();
    if (unreachable) throw const ReactionsUnreachable('fake: unreachable');
    if (failure case final failure?) throw failure;
    final all = [
      for (final reactor in reactors[(chat, message)] ?? const <Reactor>[])
        if (only == null || reactor.reaction == only) reactor,
    ];
    final start = switch (cursor) {
      final cursor? => math.min(int.parse(cursor), all.length),
      null => 0,
    };
    final end = math.min(start + limit, all.length);
    return ReactorsPage(
      all.sublist(start, end),
      total: all.length,
      nextCursor: end < all.length ? '$end' : null,
    );
  }
}
