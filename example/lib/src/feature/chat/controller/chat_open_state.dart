import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// What happened in a chat while it opened, when there was no chat on screen
/// to show it: whoever shows the chat now tells it.
@immutable
final class ChatOpenMissed {
  /// Nothing, unless given.
  const ChatOpenMissed({
    this.notices = const [],
    this.readElsewhere = false,
    this.historyStale = false,
  });

  /// What the chat's outbox told, in order; of each send only where it stood
  /// last.
  final List<OutboxNotice> notices;

  /// Whether the chat was read on another device after its opening position
  /// was found ([OpenedChat.readElsewhere]).
  final bool readElsewhere;

  /// Whether account sync could not list what changed in the chat after its
  /// opening position was found ([OpenedChat.historyStale]).
  final bool historyStale;
}

/// Where the open of a chat stands.
sealed class ChatOpenState extends _$ChatOpenStateBase {
  const ChatOpenState({required super.message});

  /// The chat is being read. [isLong] is whether that has outlasted the
  /// grace a spinner waits for.
  const factory ChatOpenState.opening({bool isLong, String message}) =
      ChatOpenState$Opening;

  /// The chat can be shown.
  const factory ChatOpenState.opened({
    required OpenedChat chat,
    ChatOpenMissed missed,
    String message,
  }) = ChatOpenState$Opened;

  /// The chat could not be read; it may be opened again.
  const factory ChatOpenState.failed({required Object error, String message}) =
      ChatOpenState$Failed;
}

/// See [ChatOpenState.opening].
final class ChatOpenState$Opening extends ChatOpenState {
  /// See [ChatOpenState.opening].
  const ChatOpenState$Opening({this.isLong = false, super.message = 'opening'});

  /// Whether the open has taken long enough to say so.
  final bool isLong;

  @override
  String get type => 'opening';
}

/// See [ChatOpenState.opened].
final class ChatOpenState$Opened extends ChatOpenState {
  /// See [ChatOpenState.opened].
  const ChatOpenState$Opened({
    required this.chat,
    this.missed = const ChatOpenMissed(),
    super.message = 'opened',
  });

  /// The chat as it opened.
  final OpenedChat chat;

  /// What happened in it meanwhile.
  final ChatOpenMissed missed;

  @override
  String get type => 'opened';
}

/// See [ChatOpenState.failed].
final class ChatOpenState$Failed extends ChatOpenState {
  /// See [ChatOpenState.failed].
  const ChatOpenState$Failed({required this.error, super.message = 'failed'});

  /// What kept the chat from being read; the page words it.
  final Object error;

  @override
  String get type => 'failed';
}

/// Pattern matching for [ChatOpenState].
typedef ChatOpenStateMatch<R, S extends ChatOpenState> = R Function(S element);

@immutable
abstract base class _$ChatOpenStateBase {
  const _$ChatOpenStateBase({required this.message});

  /// The variant's name.
  abstract final String type;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Whether this is [ChatOpenState.opening].
  bool get isOpening => this is ChatOpenState$Opening;

  /// Whether this is [ChatOpenState.opened].
  bool get isOpened => this is ChatOpenState$Opened;

  /// Whether this is [ChatOpenState.failed].
  bool get isFailed => this is ChatOpenState$Failed;

  /// Answers by variant.
  R map<R>({
    required ChatOpenStateMatch<R, ChatOpenState$Opening> opening,
    required ChatOpenStateMatch<R, ChatOpenState$Opened> opened,
    required ChatOpenStateMatch<R, ChatOpenState$Failed> failed,
  }) => switch (this) {
    final ChatOpenState$Opening s => opening(s),
    final ChatOpenState$Opened s => opened(s),
    final ChatOpenState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by the variants given, else [orElse].
  R maybeMap<R>({
    required R Function() orElse,
    ChatOpenStateMatch<R, ChatOpenState$Opening>? opening,
    ChatOpenStateMatch<R, ChatOpenState$Opened>? opened,
    ChatOpenStateMatch<R, ChatOpenState$Failed>? failed,
  }) => map<R>(
    opening: opening ?? (_) => orElse(),
    opened: opened ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by the variants given, else null.
  R? mapOrNull<R>({
    ChatOpenStateMatch<R, ChatOpenState$Opening>? opening,
    ChatOpenStateMatch<R, ChatOpenState$Opened>? opened,
    ChatOpenStateMatch<R, ChatOpenState$Failed>? failed,
  }) => map<R?>(
    opening: opening ?? (_) => null,
    opened: opened ?? (_) => null,
    failed: failed ?? (_) => null,
  );

  @override
  int get hashCode => type.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _$ChatOpenStateBase && type == other.type);

  @override
  String toString() => 'ChatOpenState.$type{message: $message}';
}
