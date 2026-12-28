import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The in-process server's storage: a remote end which takes every part after
/// [latency] and never reads its bytes, so the transfer engine runs its real
/// parts, budgets, retries and journal against it.
///
/// Each call is a request of the server's
/// ([ChatServerRequest.upload]): one that does not reach it is a transient
/// network failure (the engine waits and tries again), one it refuses fails
/// the upload, and its message, for good. [failNext] refuses that many calls.
///
/// Example only. A development server over the network takes its place
/// once one is chosen; this one keeps the demo working with no network.
final class UploadTransport$Fake implements UploadTransport {
  /// The storage of the server [_requests] go to, which answers each call
  /// after [latency], in parts of [partBytes].
  UploadTransport$Fake(
    this._requests, {
    this.latency = const Duration(milliseconds: 150),
    int partBytes = 512 * 1024,
  }) : capabilities = UploadCapabilities(
         partSize: (_) => partBytes,
         resume: const UploadResume.unlimited(),
         reuse: const UploadReuse.lifetime(Duration(days: 1)),
       );

  /// The storage beside a server that takes no uploads, not reached while
  /// [isCut] says so.
  UploadTransport$Fake.standIn({required bool Function() isCut})
    : this(ChatServerRequests()..isCut = isCut);

  final ChatServerRequests _requests;

  /// How long a call's bytes are on their way, over what the server takes to
  /// answer ([ChatServerRequests.latency]).
  Duration latency;

  /// How many of the next calls are refused.
  int failNext = 0;

  @override
  String get id => 'demo';

  @override
  final UploadCapabilities capabilities;

  int _$uploads = 0;
  final Set<String> _$tokens = {};

  @override
  Future<UploadSession> open(UploadInfo info, {String? resumeToken}) async {
    await _call();
    if (resumeToken != null && _$tokens.contains(resumeToken)) {
      return _UploadSession(this, resumeToken, resumed: true);
    }
    final token = 'demo-${_$uploads++}';
    _$tokens.add(token);
    return _UploadSession(this, token, resumed: false);
  }

  Future<void> _call() async {
    try {
      await _requests.answer(ChatServerRequest.upload, () async {
        await Future<void>.delayed(latency);
        if (failNext == 0) return;
        failNext--;
        throw const ChatServerRefused('demo.failed');
      });
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(
        const UploadTransportException(
          'unreachable',
          kind: TransferFailureKind.network,
          transient: true,
        ),
        stackTrace,
      );
    } on ChatServerRefused catch (refused, stackTrace) {
      Error.throwWithStackTrace(
        UploadTransportException(refused.code),
        stackTrace,
      );
    }
  }
}

final class _UploadSession implements UploadSession {
  _UploadSession(this._transport, this.resumeToken, {required this.resumed});

  final UploadTransport$Fake _transport;

  @override
  final String resumeToken;

  @override
  final bool resumed;

  @override
  DateTime? get resumeExpiresAt => null;

  @override
  Future<UploadPartAck> sendPart(
    int index,
    int offset,
    UploadPartBody bytes, {
    required bool last,
  }) async {
    await _transport._call();
    return UploadPartAck(receipt: '$resumeToken/$index');
  }

  @override
  Future<RemoteRef> finish(int finalSize, List<UploadPartAck> parts) async {
    await _transport._call();
    return RemoteRef(resumeToken, attributes: {'size': '$finalSize'});
  }
}
