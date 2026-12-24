import 'package:content_model/content_model.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// {@template reactors_state_entity}
/// What a [ReactorsState] carries: the reactors read so far, and what is
/// known of the rest.
/// {@endtemplate}
class ReactorsStateEntity extends Equatable {
  /// {@macro reactors_state_entity}
  const ReactorsStateEntity({
    required this.only,
    required this.expected,
    this.reactors = const [],
    this.cursor,
    this.hasMore = true,
  });

  /// Identity: the one reaction listed, or null for all of them.
  final Reaction? only;

  /// How many the whole list holds: by the message's counts until the server
  /// has told.
  final int expected;

  /// The reactors read, the newest first.
  final List<Reactor> reactors;

  /// Asks for the page after [reactors]; null before the first one.
  final String? cursor;

  /// Whether there is a page still to ask for.
  final bool hasMore;

  /// Whether nothing was read yet and there is something to read.
  bool get isUnread => reactors.isEmpty && hasMore;

  /// The list with [page] read after it.
  ReactorsStateEntity withPage(ReactorsPage page) => ReactorsStateEntity(
    only: only,
    expected: page.total,
    reactors: List.unmodifiable([...reactors, ...page.reactors]),
    cursor: page.nextCursor,
    hasMore: page.nextCursor != null,
  );

  @override
  List<Object?> get props => [only, expected, reactors, cursor, hasMore];
}

/// {@template reactors_state}
/// ReactorsState.
/// {@endtemplate}
sealed class ReactorsState extends _$ReactorsStateBase {
  /// {@macro reactors_state}
  const ReactorsState({
    required super.data,
    required super.message,
    super.error,
  });

  /// Idle
  /// {@macro reactors_state}
  const factory ReactorsState.idle({
    required ReactorsStateEntity data,
    String message,
    Object? error,
  }) = ReactorsState$Idle;

  /// Processing
  /// {@macro reactors_state}
  const factory ReactorsState.processing({
    required ReactorsStateEntity data,
    String message,
    Object? error,
  }) = ReactorsState$Processing;

  /// Failed
  /// {@macro reactors_state}
  const factory ReactorsState.failed({
    required ReactorsStateEntity data,
    String message,
    Object? error,
  }) = ReactorsState$Failed;

  /// Initial
  /// {@macro reactors_state}
  factory ReactorsState.initial({
    required ReactorsStateEntity data,
    String? message,
    Object? error,
  }) => ReactorsState$Idle(
    data: data,
    message: message ?? 'Initial',
    error: error,
  );
}

/// Idle
final class ReactorsState$Idle extends ReactorsState {
  /// {@macro reactors_state}
  const ReactorsState$Idle({
    required super.data,
    super.message = 'Idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// Processing
final class ReactorsState$Processing extends ReactorsState {
  /// {@macro reactors_state}
  const ReactorsState$Processing({
    required super.data,
    super.message = 'Processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// Failed
final class ReactorsState$Failed extends ReactorsState {
  /// {@macro reactors_state}
  const ReactorsState$Failed({
    required super.data,
    super.message = 'Failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [ReactorsState].
typedef ReactorsStateMatch<R, S extends ReactorsState> = R Function(S element);

@immutable
abstract base class _$ReactorsStateBase {
  const _$ReactorsStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// Type alias for [ReactorsState].
  abstract final String type;

  /// Data entity payload.
  @nonVirtual
  final ReactorsStateEntity data;

  /// Message or description.
  @nonVirtual
  final String message;

  /// Error object.
  @nonVirtual
  final Object? error;

  /// Check if is Idle.
  bool get isIdle => this is ReactorsState$Idle;

  /// Check if is Processing.
  bool get isProcessing => this is ReactorsState$Processing;

  /// Check if is Failed.
  bool get isFailed => this is ReactorsState$Failed;

  /// Pattern matching for [ReactorsState].
  R map<R>({
    required ReactorsStateMatch<R, ReactorsState$Idle> idle,
    required ReactorsStateMatch<R, ReactorsState$Processing> processing,
    required ReactorsStateMatch<R, ReactorsState$Failed> failed,
  }) => switch (this) {
    ReactorsState$Idle s => idle(s),
    ReactorsState$Processing s => processing(s),
    ReactorsState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Pattern matching for [ReactorsState].
  R maybeMap<R>({
    required R Function() orElse,
    ReactorsStateMatch<R, ReactorsState$Idle>? idle,
    ReactorsStateMatch<R, ReactorsState$Processing>? processing,
    ReactorsStateMatch<R, ReactorsState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Pattern matching for [ReactorsState].
  R? mapOrNull<R>({
    ReactorsStateMatch<R, ReactorsState$Idle>? idle,
    ReactorsStateMatch<R, ReactorsState$Processing>? processing,
    ReactorsStateMatch<R, ReactorsState$Failed>? failed,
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
      (other is _$ReactorsStateBase &&
          type == other.type &&
          identical(data, other.data));

  @override
  String toString() => 'ReactorsState.$type{message: $message}';
}
