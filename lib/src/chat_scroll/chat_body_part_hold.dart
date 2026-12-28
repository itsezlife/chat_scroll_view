import 'package:chat_scroll_view/src/chat_scroll/chat_inline_hit.dart';
import 'package:flutter/painting.dart' show Offset;

/// The claim of a body part on a press that stays on it, carried by its hit
/// ([ChatInlineHit$BodyPart.hold]).
///
/// The viewport asks for the hit as the press becomes a long press. A claim
/// that takes it has the pointer until it lifts: no **span gesture** starts,
/// the message is neither selected nor asked for its menu, its moves scroll
/// nothing, and no tap follows. One that declines leaves the long press to
/// the message.
///
/// In **message selection**, and on a press that caught a fling, the claim is
/// not offered. Neither is it under a **selection policy** without a timed
/// long press.
///
/// The viewport interprets nothing of the hold. It calls [start] once and,
/// where that took it, [end] once, whatever ends it. The body may be gone by
/// then; [end] then does nothing.
///
/// A body gives an equal claim for an equal part: hits are compared by value.
abstract interface class ChatBodyPartHold {
  /// The press that went down at [press] stayed; whether the part takes it.
  bool start(Offset press);

  /// The hold is over: the pointer lifted, or was taken away when
  /// [cancelled].
  void end({required bool cancelled});
}
