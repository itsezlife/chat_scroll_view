import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// Where the question which reactions there are stands with the server. What
/// the answer was is the controller's `available`, whatever the state.
sealed class AvailableReactionsState extends _$AvailableReactionsStateBase {
  const AvailableReactionsState({required super.message, super.error});

  /// Not asked yet.
  const factory AvailableReactionsState.idle({String message, Object? error}) =
      AvailableReactionsState$Idle;

  /// The server is asked; the last answer stands.
  const factory AvailableReactionsState.processing({
    String message,
    Object? error,
  }) = AvailableReactionsState$Processing;

  /// The server has answered.
  const factory AvailableReactionsState.succeeded({
    String message,
    Object? error,
  }) = AvailableReactionsState$Succeeded;

  /// The server was not reached or refused, as `error` says; the last answer
  /// stands.
  const factory AvailableReactionsState.failed({
    String message,
    Object? error,
  }) = AvailableReactionsState$Failed;
}

/// See [AvailableReactionsState.idle].
final class AvailableReactionsState$Idle extends AvailableReactionsState {
  /// See [AvailableReactionsState.idle].
  const AvailableReactionsState$Idle({super.message = 'idle', super.error});

  @override
  String get type => 'idle';
}

/// See [AvailableReactionsState.processing].
final class AvailableReactionsState$Processing extends AvailableReactionsState {
  /// See [AvailableReactionsState.processing].
  const AvailableReactionsState$Processing({
    super.message = 'processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// See [AvailableReactionsState.succeeded].
final class AvailableReactionsState$Succeeded extends AvailableReactionsState {
  /// See [AvailableReactionsState.succeeded].
  const AvailableReactionsState$Succeeded({
    super.message = 'succeeded',
    super.error,
  });

  @override
  String get type => 'succeeded';
}

/// See [AvailableReactionsState.failed].
final class AvailableReactionsState$Failed extends AvailableReactionsState {
  /// See [AvailableReactionsState.failed].
  const AvailableReactionsState$Failed({super.message = 'failed', super.error});

  @override
  String get type => 'failed';
}

/// Pattern matching for [AvailableReactionsState].
typedef AvailableReactionsStateMatch<R, S extends AvailableReactionsState> =
    R Function(S element);

@immutable
abstract base class _$AvailableReactionsStateBase {
  const _$AvailableReactionsStateBase({required this.message, this.error});

  /// The variant's name.
  abstract final String type;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Why the last operation failed.
  @nonVirtual
  final Object? error;

  /// Whether this is [AvailableReactionsState.idle].
  bool get isIdle => this is AvailableReactionsState$Idle;

  /// Whether this is [AvailableReactionsState.processing].
  bool get isProcessing => this is AvailableReactionsState$Processing;

  /// Whether this is [AvailableReactionsState.succeeded].
  bool get isSucceeded => this is AvailableReactionsState$Succeeded;

  /// Whether this is [AvailableReactionsState.failed].
  bool get isFailed => this is AvailableReactionsState$Failed;

  /// Answers by variant.
  R map<R>({
    required AvailableReactionsStateMatch<R, AvailableReactionsState$Idle> idle,
    required AvailableReactionsStateMatch<R, AvailableReactionsState$Processing>
    processing,
    required AvailableReactionsStateMatch<R, AvailableReactionsState$Succeeded>
    succeeded,
    required AvailableReactionsStateMatch<R, AvailableReactionsState$Failed>
    failed,
  }) => switch (this) {
    final AvailableReactionsState$Idle s => idle(s),
    final AvailableReactionsState$Processing s => processing(s),
    final AvailableReactionsState$Succeeded s => succeeded(s),
    final AvailableReactionsState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by variant, [orElse] for one not given.
  R maybeMap<R>({
    required R Function() orElse,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Idle>? idle,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Processing>?
    processing,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Succeeded>?
    succeeded,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    succeeded: succeeded ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by variant, null for one not given.
  R? mapOrNull<R>({
    AvailableReactionsStateMatch<R, AvailableReactionsState$Idle>? idle,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Processing>?
    processing,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Succeeded>?
    succeeded,
    AvailableReactionsStateMatch<R, AvailableReactionsState$Failed>? failed,
  }) => map<R?>(
    idle: idle ?? (_) => null,
    processing: processing ?? (_) => null,
    succeeded: succeeded ?? (_) => null,
    failed: failed ?? (_) => null,
  );

  @override
  int get hashCode => type.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _$AvailableReactionsStateBase && type == other.type;

  @override
  String toString() => 'AvailableReactionsState.$type{message: $message}';
}
