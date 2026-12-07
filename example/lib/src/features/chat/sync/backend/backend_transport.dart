/// What the backend's account sync needs of a Supabase client: the session,
/// the Edge Functions and RPCs called as the signed-in user, and Realtime
/// inserts of one table.
///
/// Every call answers decoded JSON or throws one of two failures:
/// [BackendUnreachable] for a server not reached (no connection, a timeout,
/// an HTTP 5xx / 408 / 429, a transient slug) and [BackendRefused] for one
/// that answered no. The real one is `SupabaseBackendTransport`; a test
/// passes an in-memory server.
abstract interface class BackendTransport {
  /// Whether a session is signed in (anonymously or otherwise).
  bool get signedIn;

  /// Signs in anonymously; the session is kept by the client from then on.
  Future<void> signInAnonymously();

  /// Calls the Edge Function [function] with [body] as the signed-in user.
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  );

  /// Calls the database function [function] with [params] as the
  /// signed-in user.
  Future<Object?> rpc(String function, Map<String, Object?> params);

  /// Follows the rows inserted into [table] whose [column] equals [value]:
  /// [onInsert] with each new row, [onLink] with each change of the link
  /// (up once subscribed, down when it drops; the client resubscribes on
  /// its own). The returned function stops it; calling it again does
  /// nothing.
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  });
}

/// A backend call that did not reach the server, or that the server could
/// not answer now: retried later.
final class BackendUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const BackendUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => 'BackendUnreachable($cause)';
}

/// A backend call the server answered no to, for [slug] (`unauthorized`,
/// `malformed_frame`, `forbidden`, `user_taken`, …).
final class BackendRefused implements Exception {
  /// The refusal [slug], with the server's [message].
  const BackendRefused(this.slug, [this.message]);

  /// The backend's error slug.
  final String slug;

  /// The server's words, for the log.
  final String? message;

  @override
  String toString() =>
      'BackendRefused($slug${message == null ? '' : ': $message'})';
}
