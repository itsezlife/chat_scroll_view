import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';

/// The way of the app's requests to the in-process server: each takes
/// [latency], and none is answered while the server [isCut] off or while it
/// refuses them ([refusal]).
///
/// The server's handlers ([ChatServer$Fake.chatFacts]) answer through
/// [answer], so what is asked of it can be slow or fail as a real server's.
final class ChatServerRequests {
  /// Requests that take [latency].
  ChatServerRequests({this.latency = Duration.zero});

  /// How long a request takes to be answered.
  Duration latency;

  /// Whether the server cannot be reached now; it always can until an
  /// account's link says otherwise.
  bool Function() isCut = _never;

  /// What every request fails with in place of its answer; null while the
  /// server refuses nothing.
  Exception? refusal;

  static bool _never() => false;

  /// The answer of [handler], run when the request reaches the server.
  ///
  /// Fails with a [ChatServerUnreachable] where it does not, and with the
  /// [refusal] where the server refuses it.
  Future<T> answer<T>(T Function() handler) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (isCut()) throw const ChatServerUnreachable();
    if (refusal case final refusal?) throw refusal;
    return handler();
  }
}

/// The in-process server was cut off when a request came to it.
final class ChatServerUnreachable implements Exception {
  /// The failure.
  const ChatServerUnreachable();

  @override
  String toString() => 'demo: the server is cut off';
}
