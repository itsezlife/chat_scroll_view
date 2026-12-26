/// The way every request to the in-process server's handlers goes, in and
/// out: one place, so what cuts the server off or slows it down reaches each
/// of them alike.
final class ChatServerRequests {
  /// Whether the server cannot be reached now; it can, until a backend links
  /// it to the app's connection.
  bool Function() cut = _reached;

  /// How long each request takes there and back.
  Duration latency = Duration.zero;

  /// Awaited by each request on its way: late, the answer is late; failed,
  /// the server refused. Null answers at once.
  Future<void> Function()? hold;

  static bool _reached() => false;

  /// What [handler] answers. Throws [ChatServerUnreachable] when the server is
  /// [cut] off as it is asked, or before the answer is back.
  Future<T> answer<T>(T Function() handler) async {
    if (cut()) throw const ChatServerUnreachable();
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (hold case final hold?) await hold();
    if (cut()) throw const ChatServerUnreachable();
    return handler();
  }
}

/// A request did not reach the in-process server, or its answer did not come
/// back.
final class ChatServerUnreachable implements Exception {
  /// The failure.
  const ChatServerUnreachable();

  @override
  String toString() => 'The demo server was not reached';
}
