import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_error_dto.dart';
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
/// | no answer within [timeout], the client's own transport error | [BackendFailure$Unreachable] |
/// | an Edge Function's HTTP 5xx / 408 / 429, or a transient slug (`internal_error`, `service_unavailable`, `database_error`, `rate_limited`) | [BackendFailure$Unreachable.answered] |
/// | an Edge Function's other error slug | [BackendFailure$Refused] with it |
/// | an RPC refused for a reason the caller caused (SQLSTATE 28000 or PGRST301–303 `unauthorized`, 22023 `malformed_frame`, 42501 `forbidden`, 23505 `user_taken`, P0002 `not_found`) | [BackendFailure$Refused] |
/// | a reaction refused by the chat's rules (SQLSTATE RX001, the reason as its message) | [BackendFailure$Refused] with that reason (`ReactionRefusal.denialOf`) |
/// | any other RPC failure | [BackendFailure$Unreachable.answered] |
/// | a file that is not in its bucket, or not there for the user | [BackendFailure$Refused] `not_found`; without the bucket `bucket_not_found` |
/// | Storage's 401 / 403, its 5xx / 408 / 429 | [BackendFailure$Refused] `unauthorized`, [BackendFailure$Unreachable.answered] |
/// | an Auth failure the server may get over: a fetch that can be retried, a 5xx | [BackendFailure$Unreachable], [BackendFailure$Unreachable.answered]; any other is [BackendFailure$Refused] `unauthorized` |
///
/// "Any other RPC failure" takes in a function or a table whose migration the
/// project does not have (PGRST202, 42P01): it may have it later, and until
/// then nothing it answers may be read as "there is none".
///
/// A [download] waits [timeout] for the answer and then for each piece of the
/// body: a long file may take longer as a whole.
///
/// The two kinds of unreachable differ for the connection status: an HTTP
/// status, a slug and a database error came from the server (answered); a
/// timeout and the client's own errors did not.
///
/// [probe] asks Auth's health endpoint ([health]) with the publishable
/// key: no session, a few bytes, any status an answer.
final class BackendTransport$Supabase implements BackendTransport {
  /// Calls [client], waiting [timeout] at most for each answer; [health]
  /// and [apiKey] are what [probe] asks.
  BackendTransport$Supabase(
    this.client, {
    required this.health,
    required this.apiKey,
    this.timeout = const Duration(seconds: 10),
    this.probeTimeout = const Duration(seconds: 5),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// A transport over [client] of the project at [url], with its
  /// [publishableKey].
  factory BackendTransport$Supabase.ofProject(
    SupabaseClient client, {
    required String url,
    required String publishableKey,
  }) => BackendTransport$Supabase(
    client,
    health: Uri.parse('$url/auth/v1/health'),
    apiKey: publishableKey,
  );

  /// The client.
  final SupabaseClient client;

  /// The project's Auth health endpoint (`<url>/auth/v1/health`).
  final Uri health;

  /// The project's publishable key, which the health endpoint takes.
  final String apiKey;

  /// How long one call waits for its answer, and a file for more of its bytes.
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
  Future<void> signInAnonymously() async {
    try {
      await client.auth.signInAnonymously().timeout(timeout);
    } on AuthException catch (error) {
      throw _authFailureOf(error);
    } on Exception catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) async {
    final FunctionResponse response;
    try {
      response = await client.functions
          .invoke(function, body: body)
          .timeout(timeout);
    } on Exception catch (error) {
      throw _failureOf(error);
    }
    final data = switch (response.data) {
      final String text when text.isNotEmpty => jsonDecode(text) as Object?,
      final other => other,
    };
    return switch (data) {
      {'error': final Map<String, dynamic> error} =>
        throw BackendFailure.ofError(BackendErrorDto.fromJson(error)),
      final Map<String, dynamic> json => json,
      final other => throw FormatException('$function answered $other'),
    };
  }

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async {
    try {
      return await client
          .rpc<Object?>(function, params: params)
          .timeout(timeout);
    } on Exception catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<Uint8List> download(
    String bucket,
    String path, {
    int start = 0,
    int? end,
  }) async {
    final file = client.storage.from(bucket);
    if (start > 0 || end != null) {
      // The header names the last byte, not the one after it.
      final last = switch (end) {
        final end? => '${end - 1}',
        null => '',
      };
      file.setHeader('range', 'bytes=$start-$last');
    }
    try {
      return await _collected(file.downloadStream(path).timeout(timeout));
    } on StorageException catch (error) {
      throw _storageFailureOf(error);
    } on Exception catch (error) {
      throw _failureOf(error);
    }
  }

  // [chunks] as one, or their first error at once. `Stream.forEach` and an
  // `await for` end only when the cancel does, and the cancel of a request
  // nothing answered never does.
  static Future<Uint8List> _collected(Stream<Uint8List> chunks) {
    final collected = Completer<Uint8List>();
    final bytes = BytesBuilder(copy: false);
    late final StreamSubscription<Uint8List> reading;
    reading = chunks.listen(
      bytes.add,
      onError: (Object error, StackTrace stackTrace) {
        if (collected.isCompleted) return;
        collected.completeError(error, stackTrace);
        unawaited(reading.cancel());
      },
      onDone: () {
        if (!collected.isCompleted) collected.complete(bytes.takeBytes());
      },
    );
    return collected.future;
  }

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

  // What a call's [error] says of the server: the table of the class.
  static BackendFailure _failureOf(Exception error) => switch (error) {
    FunctionException(details: {'error': final Map<String, dynamic> error}) =>
      BackendFailure.ofError(BackendErrorDto.fromJson(error)),
    // The functions client's own word for a request nothing answered.
    FunctionsFetchException() => BackendFailure.unreachable(error),
    FunctionException(status: >= 500 || 408 || 429) => BackendFailure.busy(
      error,
    ),
    FunctionException(:final status, :final reasonPhrase) =>
      BackendFailure.refused('http_$status', reasonPhrase),
    PostgrestException(:final code, :final message) => switch (code) {
      '28000' ||
      'PGRST301' ||
      'PGRST302' ||
      'PGRST303' => BackendFailure.refused('unauthorized', message),
      '22023' => BackendFailure.refused('malformed_frame', message),
      '42501' => BackendFailure.refused('forbidden', message),
      '23505' => BackendFailure.refused('user_taken', message),
      // The reactions' own code: the message is the slug.
      'RX001' => BackendFailure.refused(message),
      'P0002' => BackendFailure.refused('not_found', message),
      _ => BackendFailure.busy(error),
    },
    // A timeout and the client's own transport errors (a closed socket, a
    // failed lookup, a session it could not refresh).
    _ => BackendFailure.unreachable(error),
  };

  // The same of a file. The client hands over the response's status and its
  // body as text; Storage puts a status of its own in that body, and it is the
  // one that counts: a missing file comes as a 400 that says 404.
  static BackendFailure _storageFailureOf(StorageException error) {
    final body = switch (_jsonOf(error.message)) {
      final Map<String, dynamic> body => body,
      _ => const <String, dynamic>{},
    };
    final status = int.tryParse('${body['statusCode'] ?? error.statusCode}');
    final message = switch (body['message']) {
      final String message => message,
      _ => error.message,
    };
    return switch (status) {
      // Not a status: the client's word for a request nothing answered.
      null => BackendFailure.unreachable(error),
      >= 500 || 408 || 429 => BackendFailure.busy(error),
      401 || 403 => BackendFailure.refused('unauthorized', message),
      404 when message.startsWith('Bucket') => BackendFailure.refused(
        'bucket_not_found',
        message,
      ),
      404 => BackendFailure.refused('not_found', message),
      _ => BackendFailure.refused('http_$status', message),
    };
  }

  static Object? _jsonOf(String text) {
    try {
      return jsonDecode(text) as Object?;
    } on FormatException {
      // A gateway's page: the response's own status tells.
      return null;
    }
  }

  // The same of a sign-in, whose refusal is Auth's own.
  static BackendFailure _authFailureOf(AuthException error) => switch (error) {
    AuthRetryableFetchException() => BackendFailure.unreachable(error),
    AuthException(:final statusCode)
        when (int.tryParse(statusCode ?? '') ?? 0) >= 500 =>
      BackendFailure.busy(error),
    AuthException(:final message) => BackendFailure.refused(
      'unauthorized',
      message,
    ),
  };
}
