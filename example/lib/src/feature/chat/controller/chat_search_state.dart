import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// Where the search in a chat stands.
sealed class ChatSearchState extends _$ChatSearchStateBase {
  const ChatSearchState({required super.message});

  /// The search is not shown.
  const factory ChatSearchState.closed({String message}) =
      ChatSearchState$Closed;

  /// The search is shown; nothing was looked for yet.
  const factory ChatSearchState.idle({String message}) = ChatSearchState$Idle;

  /// The chat's messages are being looked through for [query].
  const factory ChatSearchState.searching({
    required String query,
    String message,
  }) = ChatSearchState$Searching;

  /// Messages with [query] were found; the chat went to the one at [index].
  const factory ChatSearchState.populated({
    required String query,
    required List<int> hits,
    required int index,
    String message,
  }) = ChatSearchState$Populated;

  /// No message has [query].
  const factory ChatSearchState.empty({required String query, String message}) =
      ChatSearchState$Empty;

  /// The chat's messages could not be read; it may be tried again.
  const factory ChatSearchState.failed({
    required String query,
    required Object error,
    String message,
  }) = ChatSearchState$Failed;
}

/// See [ChatSearchState.closed].
final class ChatSearchState$Closed extends ChatSearchState {
  /// See [ChatSearchState.closed].
  const ChatSearchState$Closed({super.message = 'closed'});

  @override
  String get type => 'closed';
}

/// See [ChatSearchState.idle].
final class ChatSearchState$Idle extends ChatSearchState {
  /// See [ChatSearchState.idle].
  const ChatSearchState$Idle({super.message = 'idle'});

  @override
  String get type => 'idle';
}

/// See [ChatSearchState.searching].
final class ChatSearchState$Searching extends ChatSearchState {
  /// See [ChatSearchState.searching].
  const ChatSearchState$Searching({
    required this.query,
    super.message = 'searching',
  });

  /// What is looked for.
  final String query;

  @override
  String get type => 'searching';
}

/// See [ChatSearchState.populated].
final class ChatSearchState$Populated extends ChatSearchState {
  /// See [ChatSearchState.populated].
  const ChatSearchState$Populated({
    required this.query,
    required this.hits,
    required this.index,
    super.message = 'found',
  });

  /// What was looked for.
  final String query;

  /// The messages found, oldest first; never empty.
  final List<int> hits;

  /// Which of [hits] the chat went to last.
  final int index;

  @override
  String get type => 'populated';

  /// The same hits with the one at [index] gone to.
  ChatSearchState$Populated at(int index) =>
      ChatSearchState$Populated(query: query, hits: hits, index: index);
}

/// See [ChatSearchState.empty].
final class ChatSearchState$Empty extends ChatSearchState {
  /// See [ChatSearchState.empty].
  const ChatSearchState$Empty({required this.query, super.message = 'empty'});

  /// What was looked for.
  final String query;

  @override
  String get type => 'empty';
}

/// See [ChatSearchState.failed].
final class ChatSearchState$Failed extends ChatSearchState {
  /// See [ChatSearchState.failed].
  const ChatSearchState$Failed({
    required this.query,
    required this.error,
    super.message = 'failed',
  });

  /// What was looked for.
  final String query;

  /// What kept the messages from being read.
  final Object error;

  @override
  String get type => 'failed';
}

/// Pattern matching for [ChatSearchState].
typedef ChatSearchStateMatch<R, S extends ChatSearchState> =
    R Function(S element);

@immutable
abstract base class _$ChatSearchStateBase {
  const _$ChatSearchStateBase({required this.message});

  /// The variant's name.
  abstract final String type;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Whether this is [ChatSearchState.closed].
  bool get isClosed => this is ChatSearchState$Closed;

  /// Whether this is [ChatSearchState.idle].
  bool get isIdle => this is ChatSearchState$Idle;

  /// Whether this is [ChatSearchState.searching].
  bool get isSearching => this is ChatSearchState$Searching;

  /// Whether this is [ChatSearchState.populated].
  bool get isPopulated => this is ChatSearchState$Populated;

  /// Whether this is [ChatSearchState.empty].
  bool get isEmpty => this is ChatSearchState$Empty;

  /// Whether this is [ChatSearchState.failed].
  bool get isFailed => this is ChatSearchState$Failed;

  /// Answers by variant.
  R map<R>({
    required ChatSearchStateMatch<R, ChatSearchState$Closed> closed,
    required ChatSearchStateMatch<R, ChatSearchState$Idle> idle,
    required ChatSearchStateMatch<R, ChatSearchState$Searching> searching,
    required ChatSearchStateMatch<R, ChatSearchState$Populated> populated,
    required ChatSearchStateMatch<R, ChatSearchState$Empty> empty,
    required ChatSearchStateMatch<R, ChatSearchState$Failed> failed,
  }) => switch (this) {
    final ChatSearchState$Closed s => closed(s),
    final ChatSearchState$Idle s => idle(s),
    final ChatSearchState$Searching s => searching(s),
    final ChatSearchState$Populated s => populated(s),
    final ChatSearchState$Empty s => empty(s),
    final ChatSearchState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by the variants given, else [orElse].
  R maybeMap<R>({
    required R Function() orElse,
    ChatSearchStateMatch<R, ChatSearchState$Closed>? closed,
    ChatSearchStateMatch<R, ChatSearchState$Idle>? idle,
    ChatSearchStateMatch<R, ChatSearchState$Searching>? searching,
    ChatSearchStateMatch<R, ChatSearchState$Populated>? populated,
    ChatSearchStateMatch<R, ChatSearchState$Empty>? empty,
    ChatSearchStateMatch<R, ChatSearchState$Failed>? failed,
  }) => map<R>(
    closed: closed ?? (_) => orElse(),
    idle: idle ?? (_) => orElse(),
    searching: searching ?? (_) => orElse(),
    populated: populated ?? (_) => orElse(),
    empty: empty ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by the variants given, else null.
  R? mapOrNull<R>({
    ChatSearchStateMatch<R, ChatSearchState$Closed>? closed,
    ChatSearchStateMatch<R, ChatSearchState$Idle>? idle,
    ChatSearchStateMatch<R, ChatSearchState$Searching>? searching,
    ChatSearchStateMatch<R, ChatSearchState$Populated>? populated,
    ChatSearchStateMatch<R, ChatSearchState$Empty>? empty,
    ChatSearchStateMatch<R, ChatSearchState$Failed>? failed,
  }) => map<R?>(
    closed: closed ?? (_) => null,
    idle: idle ?? (_) => null,
    searching: searching ?? (_) => null,
    populated: populated ?? (_) => null,
    empty: empty ?? (_) => null,
    failed: failed ?? (_) => null,
  );

  @override
  int get hashCode => type.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _$ChatSearchStateBase && type == other.type);

  @override
  String toString() => 'ChatSearchState.$type{message: $message}';
}
