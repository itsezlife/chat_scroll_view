import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:content_model/content_model.dart';

/// The operation of the `outbox` diagnostics event the demo's fake server
/// emits.
enum ChatServerOp implements DiagnosticOp {
  /// The server played a scripted event (debug): `event` is the script's
  /// name (`peer`, `conflict`, `reject`, `holdAnswer`, ...), with the chat and
  /// the client message id of the send it acted on (none for a peer posted
  /// on its own).
  fakeServer,
}

/// What the demo's fake server does to a chat's next send, armed by
/// [ChatServer$Fake.script] and played once.
enum ChatServerScript {
  /// A peer posts a message while the next send uploads: the outgoing row
  /// moves up by one under it.
  peer,

  /// A peer's message takes the next id unseen, so the next send's proposal
  /// conflicts; it arrives after the answer.
  conflict,

  /// The next send is rejected, retryable.
  reject,

  /// The next send is refused as a server denial.
  deny,

  /// The next send's items are asked for again, once.
  reupload,

  /// The next send is stored past a peer's message, at an id other than its
  /// proposal, as a replay of an earlier attempt would be answered.
  replay,

  /// The next edit is refused: the message goes back to its text before
  /// the edit, and the chat says the edit failed.
  rejectEdit,

  /// The next delete is refused: the server keeps the message, and the
  /// chat drops the delete silently (the row stays gone until the chat
  /// reads the message again).
  rejectDelete,

  /// The next choice of reactions is refused: the message goes back to the
  /// server's reactions, and the chat says why.
  rejectReaction,

  /// The next send waits [ChatServer$Fake.answerHold] before the server
  /// handles it and answers: a publish after a long upload stays out that
  /// long, so the app can be sent to the background (or the network cut)
  /// while it does.
  holdAnswer,
}
