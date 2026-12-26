import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_error_dto.dart';

/// Why a call to the backend did not do what it asked: the one failure of
/// every call.
sealed class BackendFailure implements Exception {
  const BackendFailure();

  /// See [BackendFailure$Unreachable].
  const factory BackendFailure.unreachable([Object? cause]) =
      BackendFailure$Unreachable;

  /// See [BackendFailure$Unreachable.answered].
  const factory BackendFailure.busy(Object? cause, {Duration? retryAfter}) =
      BackendFailure$Unreachable.answered;

  /// See [BackendFailure$Refused].
  const factory BackendFailure.refused(String slug, [String? message]) =
      BackendFailure$Refused;

  /// See [BackendFailure$Malformed].
  const factory BackendFailure.malformed(String function, Object cause) =
      BackendFailure$Malformed;

  /// The failure an Edge Function's `error` object tells: a slug the
  /// backend's errors table marks safe to retry is the server busy, any
  /// other a refusal.
  factory BackendFailure.ofError(BackendErrorDto error) => switch (error) {
    BackendErrorDto(
      slug: final slug? &&
          ('internal_error' ||
              'service_unavailable' ||
              'database_error' ||
              'rate_limited'),
      :final retryAfterMs,
    ) =>
      BackendFailure.busy(
        slug,
        retryAfter: switch (retryAfterMs) {
          final ms? when ms > 0 => Duration(milliseconds: ms),
          _ => null,
        },
      ),
    BackendErrorDto(:final slug, :final message) => BackendFailure.refused(
      slug ?? 'unknown',
      message,
    ),
  };

  /// What [ask] answers, for a seam of the backend: a server not reached, or
  /// not able to answer now, is the seam's own exception ([unreachable]). So is
  /// an answer that is not the function's: something else (a captive portal's
  /// page) answered for it. A refusal goes up as it is.
  static Future<T> reach<T>(
    Future<T> Function() ask,
    Exception Function(Object cause) unreachable,
  ) async {
    try {
      return await ask();
    } on BackendFailure catch (error, stackTrace) {
      switch (error) {
        case BackendFailure$Unreachable() || BackendFailure$Malformed():
          Error.throwWithStackTrace(unreachable(error), stackTrace);
        case BackendFailure$Refused():
          rethrow;
      }
    }
  }
}

/// A backend call that did not reach the server, or that the server could
/// not answer now: retried later.
final class BackendFailure$Unreachable extends BackendFailure {
  /// A call nothing came back for, with the transport's [cause].
  const BackendFailure$Unreachable([this.cause])
    : answered = false,
      retryAfter = null;

  /// A call the server answered it could not serve now, with [cause].
  const BackendFailure$Unreachable.answered(this.cause, {this.retryAfter})
    : answered = true;

  /// What the transport reported.
  final Object? cause;

  /// Whether the server answered (an HTTP 5xx / 408 / 429, a transient
  /// slug, a database error): reached, only not able to serve now. False
  /// when nothing came back (a timeout, a closed socket, a failed lookup),
  /// which is what reads the connection as connecting.
  final bool answered;

  /// The wait the server asked for, with a rate limit.
  final Duration? retryAfter;

  @override
  String toString() => answered
      ? 'The backend cannot answer now: $cause'
      : 'The backend was not reached: $cause';
}

/// A backend call the server answered no to, for [slug] (`unauthorized`,
/// `malformed_frame`, `forbidden`, `user_taken`, …).
final class BackendFailure$Refused extends BackendFailure {
  /// The refusal [slug], with the server's [message].
  const BackendFailure$Refused(this.slug, [this.message]);

  /// The backend's error slug.
  final String slug;

  /// The server's words, for the log.
  final String? message;

  @override
  String toString() =>
      'The backend refused: [$slug]${message == null ? '' : ' $message'}';
}

/// A backend call answered with something that is not the function's: a body
/// that is not JSON (a captive portal's page), a field missing or of another
/// type.
final class BackendFailure$Malformed extends BackendFailure {
  /// [function]'s answer, which [cause] says could not be read.
  const BackendFailure$Malformed(this.function, this.cause);

  /// The function asked.
  final String function;

  /// What its decoding threw.
  final Object cause;

  @override
  String toString() => 'The backend answered $function unreadably: $cause';
}
