/// What each thing that can happen to a call says of the server: the one
/// table of failures, over the real Supabase client.
///
/// **Seam:** `BackendTransport$Supabase` over a `SupabaseClient` whose HTTP
/// answers are the test's.
library;

import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport_supabase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/backend_payloads.dart';

typedef _Answer = FutureOr<http.Response> Function(http.Request request);

// The transport asked, over [answer]. The client reads its JSON in an isolate
// of its own, whose start alone takes a while on a busy machine: only an
// [answer] that never comes is given a short [timeout].
BackendTransport$Supabase _transport(
  _Answer answer, {
  Duration timeout = const Duration(seconds: 30),
}) {
  final client = SupabaseClient(
    'http://backend.test',
    'key',
    httpClient: MockClient((request) async => answer(request)),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  addTearDown(client.dispose);
  return BackendTransport$Supabase(
    client,
    health: Uri.parse('http://backend.test/auth/v1/health'),
    apiKey: 'key',
    timeout: timeout,
  );
}

_Answer _json(Object? body, {int status = 200}) =>
    (request) => http.Response(
      jsonEncode(body),
      status,
      headers: const {'content-type': 'application/json'},
      request: request,
    );

Matcher _refused(String slug) =>
    isA<BackendFailure$Refused>().having((f) => f.slug, 'slug', slug);

Matcher _unreachable({required bool answered, Duration? retryAfter}) =>
    isA<BackendFailure$Unreachable>()
        .having((f) => f.answered, 'answered', answered)
        .having((f) => f.retryAfter, 'retryAfter', retryAfter);

FutureOr<http.Response> _closed(http.Request request) =>
    throw http.ClientException('Connection closed', request.url);

Future<http.Response> _silent(http.Request request) =>
    Completer<http.Response>().future;

Duration _timeoutOf(_Answer answer) => answer == _silent
    ? const Duration(milliseconds: 100)
    : const Duration(seconds: 30);

void main() {
  test('an Edge Function is asked by its name with the body, and answers its '
      'JSON', () async {
    late http.Request asked;
    final transport = _transport((request) {
      asked = request;
      return _json({'pts': 4})(request);
    });

    expect(await transport.invoke('get_state', {'limit': 1}), {'pts': 4});
    expect(asked.url.path, '/functions/v1/get_state');
    expect(jsonDecode(asked.body), {'limit': 1});
  });

  Map<String, Object?> error(String slug, {int retryAfterMs = 0}) => {
    'error': BackendPayloads.error(slug, retryAfterMs: retryAfterMs),
  };

  final functions = <(String, _Answer, Matcher)>[
    (
      'a transient slug',
      _json(error('database_error'), status: 500),
      _unreachable(answered: true),
    ),
    (
      'a rate limit',
      _json(error('rate_limited', retryAfterMs: 4000), status: 429),
      _unreachable(answered: true, retryAfter: const Duration(seconds: 4)),
    ),
    (
      'a transient slug in a 200',
      _json(error('internal_error')),
      _unreachable(answered: true),
    ),
    (
      'a refusal',
      _json(error('forbidden'), status: 403),
      _refused('forbidden'),
    ),
    ('a refusal in a 200', _json(error('forbidden')), _refused('forbidden')),
    (
      'a gateway down, its words its own',
      _json({'message': 'name resolution failed'}, status: 503),
      _unreachable(answered: true),
    ),
    (
      'a function the project does not have',
      _json({'message': 'not found'}, status: 404),
      _refused('http_404'),
    ),
    ('no answer in time', _silent, _unreachable(answered: false)),
    ('a closed socket', _closed, _unreachable(answered: false)),
    (
      "a page that is not the function's",
      (request) => http.Response('<html>', 200, request: request),
      isA<FormatException>(),
    ),
  ];
  for (final (name, answer, failure) in functions) {
    test('an Edge Function: $name', () async {
      await expectLater(
        _transport(
          answer,
          timeout: _timeoutOf(answer),
        ).invoke('get_state', const {}),
        throwsA(failure),
      );
    });
  }

  _Answer sqlState(String code) =>
      _json({'code': code, 'message': 'words'}, status: 400);

  final rpcs = <(String, _Answer, Matcher)>[
    ('not signed in', sqlState('28000'), _refused('unauthorized')),
    ('an expired token', sqlState('PGRST303'), _refused('unauthorized')),
    (
      'an argument out of range',
      sqlState('22023'),
      _refused('malformed_frame'),
    ),
    ('a chat of others', sqlState('42501'), _refused('forbidden')),
    ('a user taken', sqlState('23505'), _refused('user_taken')),
    ('nothing there', sqlState('P0002'), _refused('not_found')),
    ('any other', sqlState('53300'), _unreachable(answered: true)),
    ('no answer in time', _silent, _unreachable(answered: false)),
    ('a closed socket', _closed, _unreachable(answered: false)),
  ];
  for (final (name, answer, failure) in rpcs) {
    test('an RPC: $name', () async {
      await expectLater(
        _transport(
          answer,
          timeout: _timeoutOf(answer),
        ).rpc('pin_chat', const {}),
        throwsA(failure),
      );
    });
  }

  final signIns = <(String, _Answer, Matcher)>[
    (
      'refused',
      _json({
        'code': 422,
        'msg': 'Anonymous sign-ins are disabled',
      }, status: 422),
      _refused('unauthorized'),
    ),
    ('a closed socket', _closed, _unreachable(answered: false)),
  ];
  for (final (name, answer, failure) in signIns) {
    test('a sign-in: $name', () async {
      await expectLater(
        _transport(answer, timeout: _timeoutOf(answer)).signInAnonymously(),
        throwsA(failure),
      );
    });
  }
}
