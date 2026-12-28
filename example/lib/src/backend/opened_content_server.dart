import 'package:content_model/content_model.dart' show CachedChatId;

/// Where the account keeps which voices and round videos were opened: the
/// server, whose word every device of the account, and the sender, is told
/// through the update log (the `contentOpened` update).
// ignore: one_member_abstracts
abstract interface class OpenedContentServer {
  /// The user opened [messages] of [chat], by the server's ids. One that is
  /// the user's own, is gone or was opened before changes nothing, so asking
  /// again after a lost answer is safe.
  ///
  /// A server not reached is [OpenedContentUnreachable]; any other failure is
  /// its refusal.
  Future<void> open(CachedChatId chat, Set<int> messages);
}

/// An [OpenedContentServer] was not reached: asked again later, it may answer.
final class OpenedContentUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const OpenedContentUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => switch (cause) {
    final cause? => '$cause',
    null => 'The server was not reached',
  };
}
