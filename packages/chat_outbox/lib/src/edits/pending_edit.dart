import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:meta/meta.dart';

/// A pending edit's identity: issued when the edit is made, the key every
/// server call of it carries (so the server applies it once), never reused,
/// never containing `:`.
extension type const EditId(String value) implements String {}

/// The message a pending edit changes.
///
/// A message the server numbered is [EditTarget.sent], by its server id. The
/// user's own message is [EditTarget.outgoing], by its client message id,
/// whether it is still on its way or sent already: the server knows it by
/// that id too, and an edit of it waits for its send. The host names one
/// message the same way every time, since edits of one target coalesce and
/// keep their order.
@immutable
sealed class EditTarget {
  const EditTarget._();

  /// The message the server stores at [serverMessageId].
  const factory EditTarget.sent(int serverMessageId) = EditTarget$Sent;

  /// The user's own message [clientMessageId].
  const factory EditTarget.outgoing(ClientMessageId clientMessageId) =
      EditTarget$Outgoing;

  /// The target read back from [key] ([EditTarget.key]'s form). Throws a
  /// [FormatException] for any other text.
  factory EditTarget.parse(String key) => switch (key.split(':')) {
    ['s', final id] when int.tryParse(id) != null => EditTarget.sent(
      int.parse(id),
    ),
    ['c', final id] when id.isNotEmpty => EditTarget.outgoing(
      ClientMessageId(id),
    ),
    _ => throw FormatException('Not an edit target', key),
  };

  /// The target as one string: `s:<serverMessageId>` or
  /// `c:<clientMessageId>`. Stable: journal records and ordering groups
  /// carry it.
  String get key;

  /// The kind, for diagnostics: `sent` or `outgoing`.
  String get kind;
}

/// [EditTarget.sent].
final class EditTarget$Sent extends EditTarget {
  /// See [EditTarget.sent].
  const EditTarget$Sent(this.serverMessageId) : super._();

  /// The server's id of the message.
  final int serverMessageId;

  @override
  String get key => 's:$serverMessageId';

  @override
  String get kind => 'sent';

  @override
  bool operator ==(Object other) =>
      other is EditTarget$Sent && other.serverMessageId == serverMessageId;

  @override
  int get hashCode => Object.hash(EditTarget$Sent, serverMessageId);

  @override
  String toString() => 'EditTarget.sent($serverMessageId)';
}

/// [EditTarget.outgoing].
final class EditTarget$Outgoing extends EditTarget {
  /// See [EditTarget.outgoing].
  const EditTarget$Outgoing(this.clientMessageId) : super._();

  /// The message's client message id.
  final ClientMessageId clientMessageId;

  @override
  String get key => 'c:$clientMessageId';

  @override
  String get kind => 'outgoing';

  @override
  bool operator ==(Object other) =>
      other is EditTarget$Outgoing && other.clientMessageId == clientMessageId;

  @override
  int get hashCode => Object.hash(EditTarget$Outgoing, clientMessageId);

  @override
  String toString() => 'EditTarget.outgoing($clientMessageId)';
}

/// An edit the server has not confirmed: what the message shows ([edit])
/// until it answers, and what it goes back to ([base], the version the
/// server holds) when the server refuses it or the user cancels it.
///
/// [E] is the host's edit model (the new text, entities, media): the
/// outbox keeps it as bytes through the host's codec.
@immutable
final class PendingEdit<E> {
  /// An edit [id] of [target] in [chatId].
  const PendingEdit({
    required this.chatId,
    required this.target,
    required this.id,
    required this.edit,
    required this.base,
  });

  /// The chat.
  final ChatId chatId;

  /// The message it changes.
  final EditTarget target;

  /// Its identity, the key of its server calls.
  final EditId id;

  /// The message as the edit makes it.
  final E edit;

  /// The message as the server holds it: the version before the first edit
  /// still pending, or the last one the server applied.
  final E base;

  /// This edit making the message [edit] instead.
  PendingEdit<E> withEdit(E edit) => PendingEdit(
    chatId: chatId,
    target: target,
    id: id,
    edit: edit,
    base: base,
  );

  /// This edit with [base] in place of its own.
  PendingEdit<E> withBase(E base) => PendingEdit(
    chatId: chatId,
    target: target,
    id: id,
    edit: edit,
    base: base,
  );

  @override
  bool operator ==(Object other) =>
      other is PendingEdit<E> &&
      other.chatId == chatId &&
      other.target == target &&
      other.id == id &&
      other.edit == edit &&
      other.base == base;

  @override
  int get hashCode => Object.hash(chatId, target, id, edit, base);

  // The edit and the base are the user's content.
  @override
  String toString() => 'PendingEdit($chatId, $target, $id)';
}

/// How a pending edit ended, as the host's `onSettled` hears it: what the
/// message shows from now on.
@immutable
sealed class EditSettlement<E> {
  const EditSettlement._(this.pending);

  /// The server applied it: the message shows [PendingEdit.edit], no longer
  /// pending. Also the end of a cancel that came too late (the server
  /// applied the edit while the cancel waited for its answer).
  const factory EditSettlement.applied(PendingEdit<E> pending) =
      EditSettlement$Applied<E>;

  /// The server refused it with [code] (the sender's): the message goes back
  /// to [PendingEdit.base], and the host tells the user.
  const factory EditSettlement.rejected(PendingEdit<E> pending, String code) =
      EditSettlement$Rejected<E>;

  /// The user cancelled it: the message goes back to [PendingEdit.base].
  const factory EditSettlement.cancelled(PendingEdit<E> pending) =
      EditSettlement$Cancelled<E>;

  /// Its message is gone (deleted, or a send cancelled before the server
  /// had it): nothing to show.
  const factory EditSettlement.dropped(PendingEdit<E> pending) =
      EditSettlement$Dropped<E>;

  /// The edit.
  final PendingEdit<E> pending;
}

/// [EditSettlement.applied].
final class EditSettlement$Applied<E> extends EditSettlement<E> {
  /// See [EditSettlement.applied].
  const EditSettlement$Applied(super.pending) : super._();
}

/// [EditSettlement.rejected].
final class EditSettlement$Rejected<E> extends EditSettlement<E> {
  /// See [EditSettlement.rejected].
  const EditSettlement$Rejected(super.pending, this.code) : super._();

  /// The sender's code for the refusal.
  final String code;
}

/// [EditSettlement.cancelled].
final class EditSettlement$Cancelled<E> extends EditSettlement<E> {
  /// See [EditSettlement.cancelled].
  const EditSettlement$Cancelled(super.pending) : super._();
}

/// [EditSettlement.dropped].
final class EditSettlement$Dropped<E> extends EditSettlement<E> {
  /// See [EditSettlement.dropped].
  const EditSettlement$Dropped(super.pending) : super._();
}

/// A version of a message that no pending edit shows or goes back to any
/// more, as the host's `onLetGo` hears it: the host lets go of the files
/// [content] names and [inUse] does not.
@immutable
final class EditLetGo<E> {
  /// [content] of [target] in [chatId] was let go; [inUse] is still needed.
  const EditLetGo({
    required this.chatId,
    required this.target,
    required this.content,
    required this.inUse,
  });

  /// The chat.
  final ChatId chatId;

  /// The message.
  final EditTarget target;

  /// The version let go: a replaced, refused, cancelled or dropped edit, or
  /// the version before an edit the server applied.
  final E content;

  /// The versions the message shows now or may still go back to.
  final List<E> inUse;

  // The versions are the user's content.
  @override
  String toString() => 'EditLetGo($chatId, $target, ${inUse.length} in use)';
}

/// What `ChatEdits.edit` did.
enum PendingEditOutcome {
  /// The message had not gone to the server yet: its send carries the edit
  /// instead (`ChatOutbox.rewrite`). No edit is pending; the message is the
  /// outbox's, on its way.
  folded,

  /// A pending edit was made.
  queued,

  /// A pending edit was made in place of one of the same message still
  /// queued, which never goes out; its base stays. A text edit over an
  /// edit with media still queued goes on in that edit's job, its uploads
  /// kept.
  replaced,
}

/// What `ChatEdits.cancel` did.
enum PendingEditCancelOutcome {
  /// The edit is cancelled and the host heard `EditSettlement.cancelled`.
  cancelled,

  /// The edit's server call is out: the cancel waits for its answer, and
  /// the host hears `cancelled`, or `applied` when the server applied it.
  pending,

  /// No edit of the message is pending (a repeat of a cancel, a burst).
  none,
}
