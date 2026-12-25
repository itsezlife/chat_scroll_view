import 'package:chat_outbox/chat_outbox.dart'
    show DeliveryMark, OutgoingAppearance, OutgoingAppearancePolicy;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;

/// How the user's own messages of one chat are on their way, as its rows and
/// the message menu read it, by row id.
abstract interface class MessageDelivery {
  /// Whether [partId], a body part of a request on a message, is the error
  /// badge of a message that was not sent.
  static bool isFailedBadge(Object? partId) => partId is FailedBadgePart;

  /// Notifies when [glyphOf] may answer otherwise: a message's status, a
  /// pending edit, or how far the chat's peers have read. None need move the
  /// row, so the time pill cannot wait for one.
  Listenable get changes;

  /// What the time pill of the message at [messageId] shows; null for a row
  /// the chat does not hold, or one that shows no mark.
  DeliveryGlyph? glyphOf(int messageId);

  /// Whether the message is on its way: its menu cancels the send. A sent
  /// message under a pending edit is not, though it shows the clock.
  bool isSending(int messageId);

  /// Whether the message was not sent: it has the error badge, and its menu
  /// is Retry and Delete.
  bool isFailed(int messageId);

  /// Whether the message has an edit the server has not applied yet: its
  /// menu offers Cancel editing.
  bool isEditPending(int messageId);

  /// Sends the failed message again; a repeat while a retry of it is under
  /// way is dropped, and any other row is left as it is.
  Future<void> retry(int messageId);

  /// How the row appears, asked once as it is first built; null for a row
  /// that is not a fresh send. [atBottom] is whether the list shows its
  /// newest message, for a send that did not say; [policy] is the platform's
  /// at the row, the outbox's own unless given.
  OutgoingAppearance? entranceOf(
    int messageId, {
    required bool atBottom,
    required bool reduceMotion,
    OutgoingAppearancePolicy? policy,
  });
}

/// What the time pill of the user's own message shows: the glyph of its
/// [DeliveryMark], the one rule every kind of message follows.
///
/// The outbox says how far a message on its way got; once the server has
/// it, only the server knows whether a peer read it, so [read] is the
/// server's message status and never the outbox's.
enum DeliveryGlyph {
  /// Preparing, uploading or publishing: a clock.
  sending,

  /// The server has it: one check.
  sent,

  /// A peer read it: two checks.
  read,

  /// It failed: the error badge (beside the time, or beside the bubble on
  /// iOS), which opens Retry and Delete.
  notSent;

  /// The glyph of [mark]; null for [DeliveryMark.none], which shows none.
  static DeliveryGlyph? of(DeliveryMark mark) => switch (mark) {
    DeliveryMark.none => null,
    DeliveryMark.clock => sending,
    DeliveryMark.sent => sent,
    DeliveryMark.read => read,
    DeliveryMark.failed => notSent,
  };

  /// The spoken status: "sending", "sent" (read is still sent) or "not
  /// sent".
  String label(AppLocalizations l10n) => switch (this) {
    sending => l10n.deliverySending,
    sent || read => l10n.deliverySent,
    notSent => l10n.deliveryNotSent,
  };
}

/// The error badge of a failed message as a part of its bubble: a tap on
/// it (a click on desktop) is a `menu` body part, so the viewport opens the
/// message menu as it does for any message, with this part on the request.
///
/// [pointerKind] is the kind of the press that found the part, for the
/// `badgeMenuOpened` event.
@immutable
final class FailedBadgePart {
  /// The badge of the message [messageId], found by a press of
  /// [pointerKind].
  const FailedBadgePart(this.messageId, {required this.pointerKind});

  /// The message whose badge it is.
  final int messageId;

  /// The kind of the press that found it.
  final PointerDeviceKind pointerKind;

  @override
  bool operator ==(Object other) =>
      other is FailedBadgePart &&
      other.messageId == messageId &&
      other.pointerKind == pointerKind;

  @override
  int get hashCode => Object.hash(messageId, pointerKind);
}

/// The operation of the `outbox` diagnostics events the outgoing bubbles
/// emit.
enum OutgoingRowOp implements DiagnosticOp {
  /// The error badge of a failed message opened its menu (debug): `pointer`
  /// is the press's kind (`touch`, `mouse`, …), with the chat, the client
  /// message id and the row's scroll id.
  badgeMenuOpened,
}
