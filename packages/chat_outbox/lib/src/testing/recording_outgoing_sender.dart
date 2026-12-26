import 'dart:async';
import 'dart:collection';

import 'package:chat_outbox/src/send/outgoing_message_sender.dart';
import 'package:chat_outbox/src/send/outgoing_take.dart';
import 'package:content_model/content_model.dart' show MediaItemId;

/// An [OutgoingMessageSender] with no server behind it, for tests of the
/// outbox and of hosts that drive one: it records every request and answers
/// each from a script.
///
/// Each call takes the next scripted answer ([answerWith], [answerBy],
/// [throwOnNext]). With none scripted it answers as an accept-if-next
/// server that takes every proposal: published at the proposed id (or at
/// no id of its own under a strategy that proposes none).
///
/// A request with a file that still grows (`OutgoingSendRequest.growing`) is
/// answered once the file is finished, as by a sender that uploads it while
/// it is written; [received] is what it read of it.
final class RecordingOutgoingSender<M> implements OutgoingMessageSender<M> {
  /// A sender with nothing scripted.
  RecordingOutgoingSender();

  final List<OutgoingSendRequest<M>> _requests = [];
  final Queue<FutureOr<OutgoingSendAnswer<M>> Function(OutgoingSendRequest<M>)>
  _$script = Queue();

  /// Every request so far, in order.
  List<OutgoingSendRequest<M>> get requests => List.unmodifiable(_requests);

  final Map<MediaItemId, List<int>> _$received = {};

  /// How far each growing file was read, by item: the byte counts in the
  /// order they came, the last one the whole file's.
  Map<MediaItemId, List<int>> get received => {
    for (final MapEntry(:key, :value) in _$received.entries)
      key: List.unmodifiable(value),
  };

  /// The next call answers [answer].
  void answerWith(OutgoingSendAnswer<M> answer) => _$script.add((_) => answer);

  /// The next call answers what [answer] gives for its request, which may
  /// wait (a test holding the server's answer).
  void answerBy(
    FutureOr<OutgoingSendAnswer<M>> Function(OutgoingSendRequest<M> request)
    answer,
  ) => _$script.add(answer);

  /// The next call throws [error].
  void throwOnNext(Object error) =>
      _$script.add((_) => Error.throwWithStackTrace(error, StackTrace.current));

  @override
  Future<OutgoingSendAnswer<M>> send(OutgoingSendRequest<M> request) async {
    _requests.add(request);
    await Future.wait([
      for (final MapEntry(:key, :value) in request.growing.entries)
        _read(key, value),
    ]);
    if (_$script.isEmpty) {
      return OutgoingSendAnswer<M>.sent(serverMessageId: request.proposedId);
    }
    final next = _$script.removeFirst();
    return next(request);
  }

  Future<void> _read(MediaItemId id, OutgoingTakeFile$Growing file) {
    final read = _$received[id] = [];
    final whole = Completer<void>();
    void follow() {
      final OutgoingFileGrowth(:bytes, :isFinished) = file.growth.value;
      if (read.isEmpty || read.last != bytes) read.add(bytes);
      if (!isFinished || whole.isCompleted) return;
      file.growth.removeListener(follow);
      whole.complete();
    }

    file.growth.addListener(follow);
    follow();
    return whole.future;
  }
}
