import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// {@template unread_reactions_state_entity}
/// What an [UnreadReactionsState] carries.
/// {@endtemplate}
class UnreadReactionsStateEntity extends Equatable {
  /// {@macro unread_reactions_state_entity}
  const UnreadReactionsStateEntity({required this.count});

  /// How many messages still have an unread reaction: the server's count
  /// less what was read here since. Never below 0.
  final int count;

  @override
  List<Object?> get props => [count];
}

/// {@template unread_reactions_state}
/// UnreadReactionsState.
/// {@endtemplate}
sealed class UnreadReactionsState extends _$UnreadReactionsStateBase {
  /// {@macro unread_reactions_state}
  const UnreadReactionsState({
    required super.data,
    required super.message,
    super.error,
  });

  /// Idle
  /// {@macro unread_reactions_state}
  const factory UnreadReactionsState.idle({
    required UnreadReactionsStateEntity data,
    String message,
    Object? error,
  }) = UnreadReactionsState$Idle;

  /// Processing
  /// {@macro unread_reactions_state}
  const factory UnreadReactionsState.processing({
    required UnreadReactionsStateEntity data,
    String message,
    Object? error,
  }) = UnreadReactionsState$Processing;

  /// Failed
  /// {@macro unread_reactions_state}
  const factory UnreadReactionsState.failed({
    required UnreadReactionsStateEntity data,
    String message,
    Object? error,
  }) = UnreadReactionsState$Failed;

  /// Initial
  /// {@macro unread_reactions_state}
  factory UnreadReactionsState.initial({
    required UnreadReactionsStateEntity data,
    String? message,
    Object? error,
  }) => UnreadReactionsState$Idle(
    data: data,
    message: message ?? 'Initial',
    error: error,
  );
}

/// Idle
final class UnreadReactionsState$Idle extends UnreadReactionsState {
  /// {@macro unread_reactions_state}
  const UnreadReactionsState$Idle({
    required super.data,
    super.message = 'Idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// Processing
final class UnreadReactionsState$Processing extends UnreadReactionsState {
  /// {@macro unread_reactions_state}
  const UnreadReactionsState$Processing({
    required super.data,
    super.message = 'Processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// Failed
final class UnreadReactionsState$Failed extends UnreadReactionsState {
  /// {@macro unread_reactions_state}
  const UnreadReactionsState$Failed({
    required super.data,
    super.message = 'Failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [UnreadReactionsState].
typedef UnreadReactionsStateMatch<R, S extends UnreadReactionsState> =
    R Function(S element);

@immutable
abstract base class _$UnreadReactionsStateBase {
  const _$UnreadReactionsStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// Type alias for [UnreadReactionsState].
  abstract final String type;

  /// Data entity payload.
  @nonVirtual
  final UnreadReactionsStateEntity data;

  /// Message or description.
  @nonVirtual
  final String message;

  /// Error object.
  @nonVirtual
  final Object? error;

  /// Check if is Idle.
  bool get isIdle => this is UnreadReactionsState$Idle;

  /// Check if is Processing.
  bool get isProcessing => this is UnreadReactionsState$Processing;

  /// Check if is Failed.
  bool get isFailed => this is UnreadReactionsState$Failed;

  /// Pattern matching for [UnreadReactionsState].
  R map<R>({
    required UnreadReactionsStateMatch<R, UnreadReactionsState$Idle> idle,
    required UnreadReactionsStateMatch<R, UnreadReactionsState$Processing>
    processing,
    required UnreadReactionsStateMatch<R, UnreadReactionsState$Failed> failed,
  }) => switch (this) {
    UnreadReactionsState$Idle s => idle(s),
    UnreadReactionsState$Processing s => processing(s),
    UnreadReactionsState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Pattern matching for [UnreadReactionsState].
  R maybeMap<R>({
    required R Function() orElse,
    UnreadReactionsStateMatch<R, UnreadReactionsState$Idle>? idle,
    UnreadReactionsStateMatch<R, UnreadReactionsState$Processing>? processing,
    UnreadReactionsStateMatch<R, UnreadReactionsState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Pattern matching for [UnreadReactionsState].
  R? mapOrNull<R>({
    UnreadReactionsStateMatch<R, UnreadReactionsState$Idle>? idle,
    UnreadReactionsStateMatch<R, UnreadReactionsState$Processing>? processing,
    UnreadReactionsStateMatch<R, UnreadReactionsState$Failed>? failed,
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
      (other is _$UnreadReactionsStateBase &&
          type == other.type &&
          identical(data, other.data));

  @override
  String toString() => 'UnreadReactionsState.$type{message: $message}';
}
