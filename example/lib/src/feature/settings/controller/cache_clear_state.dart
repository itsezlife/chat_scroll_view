import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// Where the message cache's clear stands.
sealed class CacheClearState extends _$CacheClearStateBase {
  const CacheClearState({required super.message, super.error});

  /// Not asked for yet.
  const factory CacheClearState.idle({String message, Object? error}) =
      CacheClearState$Idle;

  /// The cache is being dropped.
  const factory CacheClearState.processing({String message, Object? error}) =
      CacheClearState$Processing;

  /// The cache is dropped.
  const factory CacheClearState.succeeded({String message, Object? error}) =
      CacheClearState$Succeeded;

  /// The cache is still there; `error` says why.
  const factory CacheClearState.failed({String message, Object? error}) =
      CacheClearState$Failed;
}

/// See [CacheClearState.idle].
final class CacheClearState$Idle extends CacheClearState {
  /// See [CacheClearState.idle].
  const CacheClearState$Idle({super.message = 'idle', super.error});

  @override
  String get type => 'idle';
}

/// See [CacheClearState.processing].
final class CacheClearState$Processing extends CacheClearState {
  /// See [CacheClearState.processing].
  const CacheClearState$Processing({super.message = 'processing', super.error});

  @override
  String get type => 'processing';
}

/// See [CacheClearState.succeeded].
final class CacheClearState$Succeeded extends CacheClearState {
  /// See [CacheClearState.succeeded].
  const CacheClearState$Succeeded({super.message = 'succeeded', super.error});

  @override
  String get type => 'succeeded';
}

/// See [CacheClearState.failed].
final class CacheClearState$Failed extends CacheClearState {
  /// See [CacheClearState.failed].
  const CacheClearState$Failed({super.message = 'failed', super.error});

  @override
  String get type => 'failed';
}

/// Pattern matching for [CacheClearState].
typedef CacheClearStateMatch<R, S extends CacheClearState> =
    R Function(S element);

@immutable
abstract base class _$CacheClearStateBase {
  const _$CacheClearStateBase({required this.message, this.error});

  /// The variant's name.
  abstract final String type;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Why the last operation failed.
  @nonVirtual
  final Object? error;

  /// Whether this is [CacheClearState.idle].
  bool get isIdle => this is CacheClearState$Idle;

  /// Whether this is [CacheClearState.processing].
  bool get isProcessing => this is CacheClearState$Processing;

  /// Whether this is [CacheClearState.succeeded].
  bool get isSucceeded => this is CacheClearState$Succeeded;

  /// Whether this is [CacheClearState.failed].
  bool get isFailed => this is CacheClearState$Failed;

  /// Answers by variant.
  R map<R>({
    required CacheClearStateMatch<R, CacheClearState$Idle> idle,
    required CacheClearStateMatch<R, CacheClearState$Processing> processing,
    required CacheClearStateMatch<R, CacheClearState$Succeeded> succeeded,
    required CacheClearStateMatch<R, CacheClearState$Failed> failed,
  }) => switch (this) {
    final CacheClearState$Idle s => idle(s),
    final CacheClearState$Processing s => processing(s),
    final CacheClearState$Succeeded s => succeeded(s),
    final CacheClearState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by variant, [orElse] for one not given.
  R maybeMap<R>({
    required R Function() orElse,
    CacheClearStateMatch<R, CacheClearState$Idle>? idle,
    CacheClearStateMatch<R, CacheClearState$Processing>? processing,
    CacheClearStateMatch<R, CacheClearState$Succeeded>? succeeded,
    CacheClearStateMatch<R, CacheClearState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    succeeded: succeeded ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by variant, null for one not given.
  R? mapOrNull<R>({
    CacheClearStateMatch<R, CacheClearState$Idle>? idle,
    CacheClearStateMatch<R, CacheClearState$Processing>? processing,
    CacheClearStateMatch<R, CacheClearState$Succeeded>? succeeded,
    CacheClearStateMatch<R, CacheClearState$Failed>? failed,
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
      other is _$CacheClearStateBase && type == other.type;

  @override
  String toString() => 'CacheClearState.$type{message: $message}';
}
