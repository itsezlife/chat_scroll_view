import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatBodyPartHold;
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset;

/// The claim of a side of a round video on a press that stays there.
@internal
@immutable
final class MediaScanHold implements ChatBodyPartHold {
  /// The claim of the side of [item] that runs it [forward] or back, in the
  /// body that is [owner].
  const MediaScanHold({
    required this.owner,
    required this.item,
    required this.forward,
  });

  /// Who hears of the hold.
  final MediaScanHoldOwner owner;

  /// The item.
  final MediaItemId item;

  /// Which side it is.
  final bool forward;

  @override
  bool start(Offset press) => owner.scanStarted(item, forward: forward);

  @override
  void end({required bool cancelled}) => owner.scanEnded(item);

  @override
  bool operator ==(Object other) =>
      other is MediaScanHold &&
      identical(other.owner, owner) &&
      other.item == item &&
      other.forward == forward;

  @override
  int get hashCode => Object.hash(owner, item, forward);
}

/// The body whose rounds [MediaScanHold]s start on.
@internal
abstract interface class MediaScanHoldOwner {
  /// A side of [item] is held; whether it runs.
  bool scanStarted(MediaItemId item, {required bool forward});

  /// The hold on [item] is over.
  void scanEnded(MediaItemId item);
}
