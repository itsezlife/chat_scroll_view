import 'package:chat_scroll_view/src/chat_scroll/chat_inline_hit.dart';
import 'package:flutter/painting.dart' show Offset;

/// The claim of a body part on a horizontal drag that starts on it, carried
/// by its hit ([ChatInlineHit$BodyPart.drag]).
///
/// The viewport asks for the hit as the pointer goes down. Once the pointer
/// has moved past the slop, and sideways before it did so up or down, the
/// drag is the part's: the list does not scroll with it, no **span gesture**
/// or drag selection starts, and no tap or long press follows. Until then the
/// press is anyone's: a vertical move scrolls the list, a press that stays
/// becomes a long press, one that lifts is the tap.
///
/// In **message selection**, on a press that caught a fling, and on one the
/// host barred, the claim is not offered: the drag is then the list's.
///
/// The viewport interprets nothing of the drag. It calls [start] once, then
/// [update] for every move, then [end] once, whatever ends it, and calls none
/// of them for a press that became something else. The body may be gone by the
/// time of a later call; it then does nothing.
///
/// A body gives an equal claim for an equal part: hits are compared by value.
abstract interface class ChatBodyPartDrag {
  /// How far the pointer moves sideways before the drag begins, or null for
  /// the device's slop.
  ///
  /// A longer one than the device's holds the pointer from the device's on:
  /// neither the list nor a page round it takes it meanwhile, and a pointer
  /// that lifts before the drag began is the tap.
  double? get slop;

  /// Whether a mouse's primary press is the drag at once, before any move:
  /// the click on the part is then a drag that went nowhere, and its tap
  /// never comes.
  bool get startsAtMousePress;

  /// Whether every pointer's primary press is the drag at once, a finger's
  /// too, and in any direction: neither a scroll, a long press nor a tap can
  /// start on the part.
  bool get startsAtPress;

  /// The drag is the part's: the pointer went down at [press], and is at
  /// [global] now.
  void start(Offset press, Offset global);

  /// The pointer moved to [global].
  void update(Offset global);

  /// The drag is over: the pointer lifted, or was taken away when
  /// [cancelled].
  void end({required bool cancelled});
}
