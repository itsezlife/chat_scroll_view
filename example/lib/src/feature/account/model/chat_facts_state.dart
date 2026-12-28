import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:flutter/foundation.dart';

/// How far the app is with asking the server for a chat's facts.
///
/// Every state has the [facts] to show now, so a chat opens with what the
/// device kept and never waits for the server.
@immutable
sealed class ChatFactsState {
  /// The server is asked; until it answers, [facts] are what the device had.
  const factory ChatFactsState.loading(ChatFacts facts) =
      ChatFactsState$Loading;

  /// The server answered [facts].
  const factory ChatFactsState.loaded(ChatFacts facts) = ChatFactsState$Loaded;

  /// The server was not reached, or refused: [facts] are what the app had.
  const factory ChatFactsState.failed(ChatFacts facts) = ChatFactsState$Failed;

  const ChatFactsState._(this.facts);

  /// What is known of the chat: empty ([ChatFacts.new]) where neither the
  /// server nor the device said anything yet.
  final ChatFacts facts;

  @override
  bool operator ==(Object other) =>
      other is ChatFactsState &&
      other.runtimeType == runtimeType &&
      other.facts == facts;

  @override
  int get hashCode => Object.hash(runtimeType, facts);
}

/// [ChatFactsState.loading].
final class ChatFactsState$Loading extends ChatFactsState {
  /// See [ChatFactsState.loading].
  const ChatFactsState$Loading(super.facts) : super._();

  @override
  String toString() => 'ChatFactsState.loading($facts)';
}

/// [ChatFactsState.loaded].
final class ChatFactsState$Loaded extends ChatFactsState {
  /// See [ChatFactsState.loaded].
  const ChatFactsState$Loaded(super.facts) : super._();

  @override
  String toString() => 'ChatFactsState.loaded($facts)';
}

/// [ChatFactsState.failed].
final class ChatFactsState$Failed extends ChatFactsState {
  /// See [ChatFactsState.failed].
  const ChatFactsState$Failed(super.facts) : super._();

  @override
  String toString() => 'ChatFactsState.failed($facts)';
}
