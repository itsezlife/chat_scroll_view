import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:content_model/content_model.dart' show TransportLink;

/// A [BackendTransport] that tells [link] how each of [inner]'s calls went:
/// the evidence the connection status reads the backend's reachability
/// from, rather than the device's network flag. It sits under the one client
/// every call goes through, so no call is missed.
///
/// | The call | [link] hears |
/// | --- | --- |
/// | answered | answered |
/// | refused ([BackendFailure$Refused]) | answered: the server said no |
/// | [BackendFailure$Unreachable.answered] (a 5xx, a transient slug) | answered: reached, only busy |
/// | [BackendFailure$Unreachable] with nothing back (a timeout, a socket) | unanswered |
/// | any other failure (a body that is not JSON) | answered: something came back |
///
/// Signing in is a call like the others. The live feed is not one: its
/// link is the feed's own (`SyncSource$Supabase.live`).
final class BackendTransport$Observed implements BackendTransport {
  /// [inner], its calls reported to [link].
  BackendTransport$Observed(this.inner, {required this.link});

  /// The transport that makes the calls.
  final BackendTransport inner;

  /// The link the calls' outcomes feed.
  final TransportLink link;

  @override
  bool get signedIn => inner.signedIn;

  @override
  Future<void> signInAnonymously() => _observed(inner.signInAnonymously);

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) => _observed(() => inner.invoke(function, body));

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) =>
      _observed(() => inner.rpc(function, params));

  @override
  Future<Uint8List> download(
    String bucket,
    String path, {
    int start = 0,
    int? end,
  }) => _observed(() => inner.download(bucket, path, start: start, end: end));

  @override
  Future<bool> probe() => inner.probe();

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) => inner.followInserts(
    table: table,
    column: column,
    value: value,
    onInsert: onInsert,
    onLink: onLink,
  );

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) => inner.followBroadcast(topic: topic, onEvent: onEvent, onLink: onLink);

  Future<T> _observed<T>(Future<T> Function() call) async {
    try {
      final answer = await call();
      link.answered();
      return answer;
    } on BackendFailure$Unreachable catch (failure) {
      failure.answered ? link.answered() : link.unanswered();
      rethrow;
    } on Object {
      link.answered();
      rethrow;
    }
  }
}
