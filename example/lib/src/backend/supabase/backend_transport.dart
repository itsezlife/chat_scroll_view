import 'dart:typed_data';

/// The wire under `BackendClient`: the session, the Edge Functions and RPCs
/// called as the signed-in user and Realtime, all in JSON, and the bytes of
/// Storage's files.
///
/// Only the client reads it. Every call answers JSON or throws a
/// `BackendFailure`; an Edge Function's body that is not JSON is a
/// [FormatException], which the client reads as a malformed answer. The real one
/// is `BackendTransport$Supabase`; a test passes an in-memory server, so its
/// JSON goes through the client's own decoding.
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

  /// The bytes of the file at [path] of [bucket] as the signed-in user, from
  /// [start] up to but without [end] (the file's end where null).
  ///
  /// A server that does not serve ranges answers the whole file: how many
  /// came tells. A path with no file, or one the user may not read, is refused
  /// as `not_found`.
  Future<Uint8List> download(
    String bucket,
    String path, {
    int start = 0,
    int? end,
  });

  /// Asks the server the lightest question it has, signed in or not;
  /// answers whether any answer came back (an error status counts: the
  /// server was reached). Never throws. The connection status probes with
  /// it while the server goes unanswered.
  Future<bool> probe();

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

  /// Follows the broadcast events of the private channel [topic] (the
  /// server sends them; the channel's policy lets only its user in):
  /// [onEvent] with each event's name and payload, [onLink] with each
  /// change of the link, as [followInserts]. The returned function stops
  /// it; calling it again does nothing.
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  });
}
