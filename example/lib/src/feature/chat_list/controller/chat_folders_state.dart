import 'package:content_model/content_model.dart' show ChatFilters;
import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// What the folders page shows, carried by every [ChatFoldersState].
@immutable
final class ChatFoldersStateEntity {
  /// The user's [filters].
  const ChatFoldersStateEntity({required this.filters});

  /// The user's folders, in the order of their tabs.
  final ChatFilters filters;

  /// This with the given fields replaced.
  ChatFoldersStateEntity copyWith({ChatFilters? filters}) =>
      ChatFoldersStateEntity(filters: filters ?? this.filters);
}

/// Where the folders page stands.
sealed class ChatFoldersState extends _$ChatFoldersStateBase {
  const ChatFoldersState({
    required super.data,
    required super.message,
    super.error,
  });

  /// No command runs.
  const factory ChatFoldersState.idle({
    required ChatFoldersStateEntity data,
    String message,
    Object? error,
  }) = ChatFoldersState$Idle;

  /// A command runs.
  const factory ChatFoldersState.processing({
    required ChatFoldersStateEntity data,
    String message,
    Object? error,
  }) = ChatFoldersState$Processing;

  /// The last command was refused or threw; `error` says why.
  const factory ChatFoldersState.failed({
    required ChatFoldersStateEntity data,
    String message,
    Object? error,
  }) = ChatFoldersState$Failed;

  /// Before anything happened.
  factory ChatFoldersState.initial({required ChatFoldersStateEntity data}) =>
      ChatFoldersState$Idle(data: data, message: 'initial');
}

/// See [ChatFoldersState.idle].
final class ChatFoldersState$Idle extends ChatFoldersState {
  /// See [ChatFoldersState.idle].
  const ChatFoldersState$Idle({
    required super.data,
    super.message = 'idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// See [ChatFoldersState.processing].
final class ChatFoldersState$Processing extends ChatFoldersState {
  /// See [ChatFoldersState.processing].
  const ChatFoldersState$Processing({
    required super.data,
    super.message = 'processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// See [ChatFoldersState.failed].
final class ChatFoldersState$Failed extends ChatFoldersState {
  /// See [ChatFoldersState.failed].
  const ChatFoldersState$Failed({
    required super.data,
    super.message = 'failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [ChatFoldersState].
typedef ChatFoldersStateMatch<R, S extends ChatFoldersState> =
    R Function(S element);

@immutable
abstract base class _$ChatFoldersStateBase {
  const _$ChatFoldersStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// The variant's name.
  abstract final String type;

  /// What the screen shows, whatever the phase.
  @nonVirtual
  final ChatFoldersStateEntity data;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Why the last operation failed.
  @nonVirtual
  final Object? error;

  /// Whether this is [ChatFoldersState.idle].
  bool get isIdle => this is ChatFoldersState$Idle;

  /// Whether this is [ChatFoldersState.processing].
  bool get isProcessing => this is ChatFoldersState$Processing;

  /// Whether this is [ChatFoldersState.failed].
  bool get isFailed => this is ChatFoldersState$Failed;

  /// Answers by variant.
  R map<R>({
    required ChatFoldersStateMatch<R, ChatFoldersState$Idle> idle,
    required ChatFoldersStateMatch<R, ChatFoldersState$Processing> processing,
    required ChatFoldersStateMatch<R, ChatFoldersState$Failed> failed,
  }) => switch (this) {
    final ChatFoldersState$Idle s => idle(s),
    final ChatFoldersState$Processing s => processing(s),
    final ChatFoldersState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by variant, [orElse] for one not given.
  R maybeMap<R>({
    required R Function() orElse,
    ChatFoldersStateMatch<R, ChatFoldersState$Idle>? idle,
    ChatFoldersStateMatch<R, ChatFoldersState$Processing>? processing,
    ChatFoldersStateMatch<R, ChatFoldersState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by variant, null for one not given.
  R? mapOrNull<R>({
    ChatFoldersStateMatch<R, ChatFoldersState$Idle>? idle,
    ChatFoldersStateMatch<R, ChatFoldersState$Processing>? processing,
    ChatFoldersStateMatch<R, ChatFoldersState$Failed>? failed,
  }) => map<R?>(
    idle: idle ?? (_) => null,
    processing: processing ?? (_) => null,
    failed: failed ?? (_) => null,
  );

  @override
  int get hashCode => Object.hash(type, data);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _$ChatFoldersStateBase &&
          type == other.type &&
          identical(data, other.data);

  @override
  String toString() => 'ChatFoldersState.$type{message: $message}';
}
