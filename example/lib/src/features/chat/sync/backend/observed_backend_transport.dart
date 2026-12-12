import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:content_model/content_model.dart' show TransportLink;

/// A [BackendTransport] that tells [link] how each of [inner]'s calls went:
/// the evidence the connection status reads the backend's reachability
/// from, rather than the device's network flag.
///
/// | The call | [link] hears |
/// | --- | --- |
/// | answered | answered |
/// | refused ([BackendRefused]) | answered: the server said no |
/// | [BackendUnreachable.answered] (a 5xx, a transient slug) | answered: reached, only busy |
/// | [BackendUnreachable] with nothing back (a timeout, a socket) | unanswered |
/// | any other failure (a malformed answer) | answered: something came back |
///
/// Signing in is a call like the others. The live feed is not one: its
/// link is the feed's own (`BackendSyncSource.live`).
final class ObservedBackendTransport implements BackendTransport {
  /// [inner], its calls reported to [link].
  ObservedBackendTransport(this.inner, {required this.link});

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
    } on BackendUnreachable catch (failure) {
      failure.answered ? link.answered() : link.unanswered();
      rethrow;
    } on Object {
      link.answered();
      rethrow;
    }
  }
}
