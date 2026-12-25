import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_error_dto.dart';

/// Answers one call of a function: JSON, or a thrown failure.
typedef BackendAnswer<T> =
    FutureOr<T> Function(String function, Map<String, Object?> body);

/// A [BackendTransport] whose answers are the test's own: [invoke] and [rpc]
/// ask the functions given, and a call the test did not expect fails it.
///
/// A body `{error}` is thrown as the failure it tells, as the real transport
/// does. For a server that keeps state, see `BackendServer$Fake`.
final class BackendTransport$Fake implements BackendTransport {
  /// Edge Functions answered by the first argument, RPCs by the second.
  BackendTransport$Fake({
    BackendAnswer<Map<String, dynamic>>? invoke,
    BackendAnswer<Object?>? rpc,
  }) : _invoke = invoke ?? _unexpected,
       _rpc = rpc ?? _unexpected;

  final BackendAnswer<Map<String, dynamic>> _invoke;
  final BackendAnswer<Object?> _rpc;

  /// Every call in order, its function first.
  final List<(String, Map<String, Object?>)> calls = [];

  /// The broadcast listeners, by topic.
  final Map<String, void Function(String event, Map<String, dynamic> payload)>
  topics = {};

  /// The inserts' listener, once followed.
  void Function(Map<String, dynamic> row)? onInsert;

  /// The client over this transport.
  late final BackendClient client = BackendClient(this);

  static Never _unexpected(String function, Map<String, Object?> body) =>
      throw StateError('unexpected $function $body');

  @override
  bool get signedIn => true;

  @override
  Future<void> signInAnonymously() async {}

  @override
  Future<bool> probe() async => true;

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) async {
    calls.add((function, body));
    final answer = await _invoke(function, body);
    if (answer case {'error': final Map<String, dynamic> error}) {
      throw BackendFailure.ofError(BackendErrorDto.fromJson(error));
    }
    return answer;
  }

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async {
    calls.add((function, params));
    return await _rpc(function, params);
  }

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) {
    this.onInsert = onInsert;
    scheduleMicrotask(() => onLink(up: true));
    return () => this.onInsert = null;
  }

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) {
    topics[topic] = onEvent;
    scheduleMicrotask(() => onLink(up: true));
    return () => topics.remove(topic);
  }
}
