import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access.dart';
import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// The permission as last read, carried by every [NotificationAccessState].
@immutable
final class NotificationAccessStateEntity {
  /// The [access] read; null before the first read.
  const NotificationAccessStateEntity({this.access});

  /// Whether the app may post notifications; null until it was read.
  final NotificationAccess? access;

  /// This with the given fields replaced.
  NotificationAccessStateEntity copyWith({NotificationAccess? access}) =>
      NotificationAccessStateEntity(access: access ?? this.access);
}

/// Where the notification permission stands.
sealed class NotificationAccessState extends _$NotificationAccessStateBase {
  const NotificationAccessState({
    required super.data,
    required super.message,
    super.error,
  });

  /// No request runs.
  const factory NotificationAccessState.idle({
    required NotificationAccessStateEntity data,
    String message,
    Object? error,
  }) = NotificationAccessState$Idle;

  /// The platform's prompt or its settings are opening.
  const factory NotificationAccessState.processing({
    required NotificationAccessStateEntity data,
    String message,
    Object? error,
  }) = NotificationAccessState$Processing;

  /// The platform threw; `error` says what.
  const factory NotificationAccessState.failed({
    required NotificationAccessStateEntity data,
    String message,
    Object? error,
  }) = NotificationAccessState$Failed;

  /// Before anything happened.
  factory NotificationAccessState.initial({
    required NotificationAccessStateEntity data,
  }) => NotificationAccessState$Idle(data: data, message: 'initial');
}

/// See [NotificationAccessState.idle].
final class NotificationAccessState$Idle extends NotificationAccessState {
  /// See [NotificationAccessState.idle].
  const NotificationAccessState$Idle({
    required super.data,
    super.message = 'idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// See [NotificationAccessState.processing].
final class NotificationAccessState$Processing extends NotificationAccessState {
  /// See [NotificationAccessState.processing].
  const NotificationAccessState$Processing({
    required super.data,
    super.message = 'processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// See [NotificationAccessState.failed].
final class NotificationAccessState$Failed extends NotificationAccessState {
  /// See [NotificationAccessState.failed].
  const NotificationAccessState$Failed({
    required super.data,
    super.message = 'failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [NotificationAccessState].
typedef NotificationAccessStateMatch<R, S extends NotificationAccessState> =
    R Function(S element);

@immutable
abstract base class _$NotificationAccessStateBase {
  const _$NotificationAccessStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// The variant's name.
  abstract final String type;

  /// What the screen shows, whatever the phase.
  @nonVirtual
  final NotificationAccessStateEntity data;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Why the last operation failed.
  @nonVirtual
  final Object? error;

  /// Whether this is [NotificationAccessState.idle].
  bool get isIdle => this is NotificationAccessState$Idle;

  /// Whether this is [NotificationAccessState.processing].
  bool get isProcessing => this is NotificationAccessState$Processing;

  /// Whether this is [NotificationAccessState.failed].
  bool get isFailed => this is NotificationAccessState$Failed;

  /// Answers by variant.
  R map<R>({
    required NotificationAccessStateMatch<R, NotificationAccessState$Idle> idle,
    required NotificationAccessStateMatch<R, NotificationAccessState$Processing>
    processing,
    required NotificationAccessStateMatch<R, NotificationAccessState$Failed>
    failed,
  }) => switch (this) {
    final NotificationAccessState$Idle s => idle(s),
    final NotificationAccessState$Processing s => processing(s),
    final NotificationAccessState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by variant, [orElse] for one not given.
  R maybeMap<R>({
    required R Function() orElse,
    NotificationAccessStateMatch<R, NotificationAccessState$Idle>? idle,
    NotificationAccessStateMatch<R, NotificationAccessState$Processing>?
    processing,
    NotificationAccessStateMatch<R, NotificationAccessState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by variant, null for one not given.
  R? mapOrNull<R>({
    NotificationAccessStateMatch<R, NotificationAccessState$Idle>? idle,
    NotificationAccessStateMatch<R, NotificationAccessState$Processing>?
    processing,
    NotificationAccessStateMatch<R, NotificationAccessState$Failed>? failed,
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
      other is _$NotificationAccessStateBase &&
          type == other.type &&
          identical(data, other.data);

  @override
  String toString() => 'NotificationAccessState.$type{message: $message}';
}
