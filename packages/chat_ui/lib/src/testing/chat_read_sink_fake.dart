import 'package:chat_ui/src/open/chat_read_tracker.dart';

/// A [ChatReadSink] that records what it is told.
///
/// The server names a message by its row's id plus [serverIdOffset].
final class ChatReadSink$Fake implements ChatReadSink {
  /// What the server adds to a row's id to name its message.
  int serverIdOffset = 0;

  /// Whether the server has no message to name: no read can be sent.
  bool unnamed = false;

  /// Every read, in order.
  final List<({int upTo, Set<int> incoming})> reads = [];

  /// Whether the chat was last told visible.
  bool isVisible = false;

  /// Every call that tells something, in order, in words.
  final List<String> log = [];

  @override
  int? readMarkAt(int id) => unnamed ? null : serverIdOf(id);

  @override
  int serverIdOf(int id) => id + serverIdOffset;

  @override
  void markRead(int upTo, {required Set<int> incoming}) {
    reads.add((upTo: upTo, incoming: incoming));
    log.add('read up to $upTo');
  }

  @override
  void flush() => log.add('flush');

  @override
  void visibilityChanged({required bool visible}) {
    isVisible = visible;
    log.add('visible: $visible');
  }
}
