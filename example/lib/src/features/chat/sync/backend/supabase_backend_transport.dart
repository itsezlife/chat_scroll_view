import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [BackendTransport] over a [SupabaseClient]: its session (kept by the
/// client across launches), its Edge Functions and RPCs (each with the
/// session's JWT, which the client attaches), and its Realtime channels.
///
/// ## Failures
///
/// | What happened | Throws |
/// | --- | --- |
/// | no answer within [timeout], the client's own transport error | [BackendUnreachable] |
/// | an Edge Function's HTTP 5xx / 408 / 429, or a transient slug (`internal_error`, `service_unavailable`, `database_error`, `rate_limited`) | [BackendUnreachable] |
/// | an Edge Function's other error slug | [BackendRefused] with it |
/// | an RPC refused for a reason the caller caused (SQLSTATE 28000 or PGRST301–303 `unauthorized`, 22023 `malformed_frame`, 42501 `forbidden`, 23505 `user_taken`, P0002 `not_found`) | [BackendRefused] |
/// | any other RPC failure | [BackendUnreachable] |
/// | an Auth failure the server may get over (a fetch that can be retried, a 5xx) | [BackendUnreachable]; any other is [BackendRefused] `unauthorized` |
final class SupabaseBackendTransport implements BackendTransport {
  /// Calls [client], waiting [timeout] at most for each answer.
  SupabaseBackendTransport(
    this.client, {
    this.timeout = const Duration(seconds: 10),
  });

  /// The client.
  final SupabaseClient client;

  /// How long one call waits for its answer.
  final Duration timeout;

  @override
  bool get signedIn => client.auth.currentSession != null;

  @override
  Future<void> signInAnonymously() => _guard(() async {
    try {
      await client.auth.signInAnonymously().timeout(timeout);
    } on AuthRetryableFetchException catch (error) {
      throw BackendUnreachable(error);
    } on AuthException catch (error) {
      if ((int.tryParse(error.statusCode ?? '') ?? 0) >= 500) {
        throw BackendUnreachable(error);
      }
      throw BackendRefused('unauthorized', error.message);
    }
  });

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) => _guard(() async {
    final FunctionResponse response;
    try {
      response = await client.functions
          .invoke(function, body: body)
          .timeout(timeout);
    } on FunctionException catch (error) {
      if (error.details case {'error': final Map<String, dynamic> failure}) {
        throw _failureOf(failure);
      }
      if (error.status >= 500 || error.status == 408 || error.status == 429) {
        throw BackendUnreachable(error);
      }
      throw BackendRefused('http_${error.status}', '${error.reasonPhrase}');
    }
    final json = switch (response.data) {
      final Map<String, dynamic> json => json,
      final String text when text.isNotEmpty =>
        jsonDecode(text) as Map<String, dynamic>,
      final other => throw FormatException('$function answered $other'),
    };
    if (json['error'] case final Map<String, dynamic> failure) {
      throw _failureOf(failure);
    }
    return json;
  });

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) =>
      _guard(() async {
        try {
          return await client
              .rpc<Object?>(function, params: params)
              .timeout(timeout);
        } on PostgrestException catch (error) {
          throw switch (error.code) {
            '28000' ||
            'PGRST301' ||
            'PGRST302' ||
            'PGRST303' => BackendRefused('unauthorized', error.message),
            '22023' => BackendRefused('malformed_frame', error.message),
            '42501' => BackendRefused('forbidden', error.message),
            '23505' => BackendRefused('user_taken', error.message),
            'P0002' => BackendRefused('not_found', error.message),
            _ => BackendUnreachable(error),
          };
        }
      });

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) {
    var stopped = false;
    final channel = client
        .channel('$table:$column=$value')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: table,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: column,
            value: value,
          ),
          callback: (payload) {
            if (!stopped) onInsert(payload.newRecord);
          },
        )
        .subscribe((status, _) {
          if (stopped) return;
          switch (status) {
            case RealtimeSubscribeStatus.subscribed:
              onLink(up: true);
            case RealtimeSubscribeStatus.channelError ||
                RealtimeSubscribeStatus.closed ||
                RealtimeSubscribeStatus.timedOut:
              onLink(up: false);
          }
        });
    return () {
      if (stopped) return;
      stopped = true;
      unawaited(client.removeChannel(channel));
    };
  }

  // A structured error of an Edge Function: its slug, transient or not.
  static Exception _failureOf(Map<String, dynamic> failure) =>
      switch (failure['slug']) {
        'internal_error' ||
        'service_unavailable' ||
        'database_error' ||
        'rate_limited' => BackendUnreachable(failure['slug']),
        final String slug => BackendRefused(slug, '${failure['message']}'),
        _ => BackendRefused('unknown', '$failure'),
      };

  // A call that never reached the server: the client's own transport
  // errors (a timeout, a closed socket, a failed lookup) are unreachable.
  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on BackendUnreachable {
      rethrow;
    } on BackendRefused {
      rethrow;
    } on FormatException {
      rethrow;
    } on TimeoutException catch (error) {
      throw BackendUnreachable(error);
    } on Exception catch (error) {
      throw BackendUnreachable(error);
    }
  }
}
