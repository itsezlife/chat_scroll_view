import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_library.dart';

/// What the app asks the in-process server, by the handler that answers it.
enum ChatServerRequest {
  /// [ChatServer$Fake.chatFacts].
  chatFacts,

  /// [ChatServer$Fake.availableReactions].
  availableReactions,

  /// [ChatServerLibrary.installed].
  installedPacks,

  /// [ChatServerLibrary.pack].
  pack,

  /// [ChatServerLibrary.contents].
  packContents,

  /// [ChatServerLibrary.search].
  searchContent,

  /// [ChatServerLibrary.describe].
  describeContent,

  /// [ChatServerLibrary.file].
  file,
}

/// The one way of the app's requests to the in-process server: every handler
/// of [ChatServer$Fake] answers through [answer], so each can be slow, cut off
/// or refused as a real server's.
///
/// | | Every request | One kind of request |
/// | --- | --- | --- |
/// | slow | [latency] | [latencies] |
/// | not reached | [isCut], the account's link | |
/// | refused | | [refusals], until taken out |
final class ChatServerRequests {
  /// Requests that take no time and are all answered, until told otherwise.
  ChatServerRequests();

  /// How long a request takes that [latencies] does not name.
  Duration latency = Duration.zero;

  /// How long the requests of a kind take, where not [latency].
  final Map<ChatServerRequest, Duration> latencies = {};

  /// Whether the server cannot be reached now; it always can until an
  /// account's link says otherwise.
  bool Function() isCut = _never;

  /// The kinds of request the server refuses, each with the code it says.
  final Map<ChatServerRequest, String> refusals = {};

  static bool _never() => false;

  /// The answer of [handler] to [request], run when it reaches the server.
  ///
  /// Throws [ChatServerUnreachable] when the server is not reached, as the
  /// request goes out or while it is under way, and [ChatServerRefused] for a
  /// refusal.
  Future<T> answer<T>(
    ChatServerRequest request,
    FutureOr<T> Function() handler,
  ) async {
    if (isCut()) throw const ChatServerUnreachable();
    final latency = latencies[request] ?? this.latency;
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
      if (isCut()) throw const ChatServerUnreachable();
    }
    if (refusals[request] case final code?) throw ChatServerRefused(code);
    return handler();
  }
}

/// The in-process server was not reached by a request.
final class ChatServerUnreachable implements Exception {
  /// The failure.
  const ChatServerUnreachable();

  @override
  String toString() => 'demo: the server is cut off';
}

/// The in-process server refused a request.
final class ChatServerRefused implements Exception {
  /// The refusal with [code].
  const ChatServerRefused(this.code);

  /// Why, as the server names it.
  final String code;

  @override
  String toString() => 'ChatServerRefused($code)';
}
