import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:http/http.dart' as http;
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
/// | an Edge Function's HTTP 5xx / 408 / 429, or a transient slug (`internal_error`, `service_unavailable`, `database_error`, `rate_limited`) | [BackendUnreachable.answered] |
/// | an Edge Function's other error slug | [BackendRefused] with it |
/// | an RPC refused for a reason the caller caused (SQLSTATE 28000 or PGRST301–303 `unauthorized`, 22023 `malformed_frame`, 42501 `forbidden`, 23505 `user_taken`, P0002 `not_found`) | [BackendRefused] |
/// | a reaction refused by the chat's rules (SQLSTATE RX001, the reason as its message) | [BackendRefused] with that reason (`BackendReactionsAdapter.denialOf`) |
/// | any other RPC failure | [BackendUnreachable.answered] |
/// | an Auth failure the server may get over: a fetch that can be retried, a 5xx | [BackendUnreachable], [BackendUnreachable.answered]; any other is [BackendRefused] `unauthorized` |
///
/// The two kinds of unreachable differ for the connection status: an HTTP
/// status, a slug and a database error came from the server (answered); a
/// timeout and the client's own errors did not.
///
/// [probe] asks Auth's health endpoint ([health]) with the publishable
/// key: no session, a few bytes, any status an answer.
final class SupabaseBackendTransport implements BackendTransport {
  /// Calls [client], waiting [timeout] at most for each answer; [health]
  /// and [apiKey] are what [probe] asks.
  SupabaseBackendTransport(
    this.client, {
    required this.health,
    required this.apiKey,
    this.timeout = const Duration(seconds: 10),
    this.probeTimeout = const Duration(seconds: 5),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// A transport over [client] of the project the launch flags name
  /// (`SUPABASE_URL`, its publishable key).
  factory SupabaseBackendTransport.demo(SupabaseClient client) =>
      SupabaseBackendTransport(
        client,
        health: Uri.parse('${DemoConfig.supabaseUrl}/auth/v1/health'),
        apiKey: DemoConfig.supabasePublishableKey,
      );

  /// The client.
  final SupabaseClient client;

  /// The project's Auth health endpoint (`<url>/auth/v1/health`).
  final Uri health;

  /// The project's publishable key, which the health endpoint takes.
  final String apiKey;

  /// How long one call waits for its answer.
  final Duration timeout;

  /// How long a probe waits for its answer.
  final Duration probeTimeout;

  final http.Client _http;

  @override
  Future<bool> probe() async {
    try {
      await _http
          .get(health, headers: {'apikey': apiKey})
          .timeout(probeTimeout);
      return true;
    } on Object {
      // Nothing came back: what the probe is there to find out.
      return false;
    }
  }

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
        throw BackendUnreachable.answered(error);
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
        throw BackendUnreachable.answered(error);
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
            'RX001' => BackendRefused(error.message),
            'P0002' => BackendRefused('not_found', error.message),
            _ => BackendUnreachable.answered(error),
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

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) {
    var stopped = false;
    // The database sends the events (`realtime.send`); the client only
    // listens, on a private channel the server lets the topic's user into.
    var channel = client.channel(
      topic,
      opts: const RealtimeChannelConfig(private: true),
    );
    void heard(String event, Map<String, dynamic> message) {
      if (stopped) return;
      // A broadcast arrives as `{type, event, payload}`; the event's own
      // fields are its payload.
      onEvent(event, switch (message['payload']) {
        final Map<String, dynamic> payload => payload,
        final Map<Object?, Object?> payload => Map<String, dynamic>.from(
          payload,
        ),
        _ => message,
      });
    }

    for (final event in const ['action', 'status']) {
      channel = channel.onBroadcast(
        event: event,
        callback: (message) => heard(event, message),
      );
    }
    channel.subscribe((status, _) {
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
        'rate_limited' => BackendUnreachable.answered(failure['slug']),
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
