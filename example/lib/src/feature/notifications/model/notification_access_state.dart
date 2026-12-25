import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:flutter/foundation.dart';

/// {@template notification_access_state}
/// Whether the app may post notifications, as last read from the platform
/// (`data`, null before the first read), and what is being done about it.
/// {@endtemplate}
sealed class NotificationAccessState extends _$NotificationAccessStateBase {
  /// {@macro notification_access_state}
  const NotificationAccessState({
    required super.data,
    required super.message,
    super.error,
  });

  /// Idle
  /// {@macro notification_access_state}
  const factory NotificationAccessState.idle({
    required NotificationAccess? data,
    String message,
    Object? error,
  }) = NotificationAccessState$Idle;

  /// Processing
  /// {@macro notification_access_state}
  const factory NotificationAccessState.processing({
    required NotificationAccess? data,
    String message,
    Object? error,
  }) = NotificationAccessState$Processing;

  /// Failed
  /// {@macro notification_access_state}
  const factory NotificationAccessState.failed({
    required NotificationAccess? data,
    String message,
    Object? error,
  }) = NotificationAccessState$Failed;

  /// Initial
  /// {@macro notification_access_state}
  factory NotificationAccessState.initial({
    NotificationAccess? data,
    String? message,
    Object? error,
  }) => NotificationAccessState$Idle(
    data: data,
    message: message ?? 'Initial',
    error: error,
  );
}

/// Idle
final class NotificationAccessState$Idle extends NotificationAccessState {
  /// Idle
  const NotificationAccessState$Idle({
    required super.data,
    super.message = 'Idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// Processing
final class NotificationAccessState$Processing extends NotificationAccessState {
  /// Processing
  const NotificationAccessState$Processing({
    required super.data,
    super.message = 'Processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// Failed
final class NotificationAccessState$Failed extends NotificationAccessState {
  /// Failed
  const NotificationAccessState$Failed({
    required super.data,
    super.message = 'Failed',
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

  /// Type alias for [NotificationAccessState].
  abstract final String type;

  /// The access as last read; null before the first read.
  @nonVirtual
  final NotificationAccess? data;

  /// Message or description.
  @nonVirtual
  final String message;

  /// Error object.
  @nonVirtual
  final Object? error;

  /// Whether the platform's prompt can ask: when the app suggests it.
  bool get isAskable => data == NotificationAccess.askable;

  /// Whether notifications are known not to show.
  bool get isMissing => switch (data) {
    null => false,
    final access => !access.shows,
  };

  /// Check if is Idle.
  bool get isIdle => this is NotificationAccessState$Idle;

  /// Check if is Processing.
  bool get isProcessing => this is NotificationAccessState$Processing;

  /// Check if is Failed.
  bool get isFailed => this is NotificationAccessState$Failed;

  /// Pattern matching for [NotificationAccessState].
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

  /// Pattern matching for [NotificationAccessState].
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

  /// Pattern matching for [NotificationAccessState].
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
      (other is _$NotificationAccessStateBase &&
          type == other.type &&
          identical(data, other.data));

  @override
  String toString() => 'NotificationAccessState.$type{message: $message}';
}
