/// Where a send of the user's got to, as a chat's binding tells it: what a
/// host announces to assistive technology.
enum OutboxSendPhase {
  /// The outbox accepted the message, or a retry of it: it is on its way.
  started,

  /// The server has the message.
  sent,

  /// The message was not sent; the user can retry or delete it.
  failed,
}
