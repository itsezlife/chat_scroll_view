import 'package:attach_model/attach_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_editor/mpx_editor.dart' show MotionLoss;

/// Why the camera took no video.
enum AttachVideoRefusal {
  /// Only photos may be sent here: a hold asked for a video.
  notAllowed,

  /// The microphone a video needs was refused.
  microphone,
}

/// An **attach interaction**: something the sheet did that the host may give
/// feedback for (a bulletin, a sound). The sheet draws its own motion (a
/// shake) and plays the policy's haptic; words are the host's.
@immutable
sealed class AttachInteraction {
  const AttachInteraction._();

  /// A send was refused: the caption is [over] code points past the limit.
  const factory AttachInteraction.captionTooLong({required int over}) =
      AttachInteraction$CaptionTooLong;

  /// An item could not join the selection, for [reason].
  const factory AttachInteraction.refused(AttachRefusal reason) =
      AttachInteraction$Refused;

  /// A send was refused in one-send mode (a slow mode): the selection would
  /// go as more than one send unit (a file beside photos, an item that
  /// never groups).
  const factory AttachInteraction.oneSendRefused() =
      AttachInteraction$OneSendRefused;

  /// The camera took no video, for [reason].
  const factory AttachInteraction.videoRefused(AttachVideoRefusal reason) =
      AttachInteraction$VideoRefused;

  /// A folder on the Files page could not be listed any more (its storage was
  /// taken away), or the system file picker did not open.
  const factory AttachInteraction.filesUnavailable() =
      AttachInteraction$FilesUnavailable;

  /// A photo or a video of the confirm box could not be opened in the editor.
  const factory AttachInteraction.editNotOpened() =
      AttachInteraction$EditNotOpened;

  /// The last change of a video could not be saved once its page had closed:
  /// the video has the edit before it.
  const factory AttachInteraction.editNotFinished() =
      AttachInteraction$EditNotFinished;

  /// The edits of [items] kept from the last time are lost: they are in the
  /// selection as they were picked.
  const factory AttachInteraction.editsLost({required int items}) =
      AttachInteraction$EditsLost;

  /// Something that moved in the editor of the confirm box is not in the edit
  /// as it was, by [loss].
  const factory AttachInteraction.motionLost(MotionLoss loss) =
      AttachInteraction$MotionLost;
}

/// [AttachInteraction.filesUnavailable].
final class AttachInteraction$FilesUnavailable extends AttachInteraction {
  /// Files that could not be reached.
  const AttachInteraction$FilesUnavailable() : super._();

  @override
  bool operator ==(Object other) => other is AttachInteraction$FilesUnavailable;

  @override
  int get hashCode => (AttachInteraction$FilesUnavailable).hashCode;

  @override
  String toString() => 'AttachInteraction.filesUnavailable()';
}

/// [AttachInteraction.motionLost].
final class AttachInteraction$MotionLost extends AttachInteraction {
  /// What was lost of the motion.
  const AttachInteraction$MotionLost(this.loss) : super._();

  /// What was lost.
  final MotionLoss loss;

  @override
  bool operator ==(Object other) =>
      other is AttachInteraction$MotionLost && other.loss == loss;

  @override
  int get hashCode => Object.hash(AttachInteraction$MotionLost, loss);

  @override
  String toString() => 'AttachInteraction.motionLost(${loss.name})';
}

/// [AttachInteraction.editsLost].
final class AttachInteraction$EditsLost extends AttachInteraction {
  /// The edits of [items] lost.
  const AttachInteraction$EditsLost({required this.items}) : super._();

  /// How many items came back without them.
  final int items;

  @override
  bool operator ==(Object other) =>
      other is AttachInteraction$EditsLost && other.items == items;

  @override
  int get hashCode => Object.hash(AttachInteraction$EditsLost, items);

  @override
  String toString() => 'AttachInteraction.editsLost(items: $items)';
}

/// [AttachInteraction.editNotFinished].
final class AttachInteraction$EditNotFinished extends AttachInteraction {
  /// A change that could not be saved.
  const AttachInteraction$EditNotFinished() : super._();

  @override
  bool operator ==(Object other) => other is AttachInteraction$EditNotFinished;

  @override
  int get hashCode => (AttachInteraction$EditNotFinished).hashCode;

  @override
  String toString() => 'AttachInteraction.editNotFinished()';
}

/// [AttachInteraction.editNotOpened].
final class AttachInteraction$EditNotOpened extends AttachInteraction {
  /// An item that could not be opened.
  const AttachInteraction$EditNotOpened() : super._();

  @override
  bool operator ==(Object other) => other is AttachInteraction$EditNotOpened;

  @override
  int get hashCode => (AttachInteraction$EditNotOpened).hashCode;

  @override
  String toString() => 'AttachInteraction.editNotOpened()';
}

/// [AttachInteraction.oneSendRefused].
final class AttachInteraction$OneSendRefused extends AttachInteraction {
  /// A send refused in one-send mode.
  const AttachInteraction$OneSendRefused() : super._();

  @override
  bool operator ==(Object other) => other is AttachInteraction$OneSendRefused;

  @override
  int get hashCode => (AttachInteraction$OneSendRefused).hashCode;

  @override
  String toString() => 'AttachInteraction.oneSendRefused()';
}

/// [AttachInteraction.videoRefused].
final class AttachInteraction$VideoRefused extends AttachInteraction {
  /// A video refused for [reason].
  const AttachInteraction$VideoRefused(this.reason) : super._();

  /// Why.
  final AttachVideoRefusal reason;

  @override
  bool operator ==(Object other) =>
      other is AttachInteraction$VideoRefused && other.reason == reason;

  @override
  int get hashCode => Object.hash(AttachInteraction$VideoRefused, reason);

  @override
  String toString() => 'AttachInteraction.videoRefused(${reason.name})';
}

/// [AttachInteraction.captionTooLong].
final class AttachInteraction$CaptionTooLong extends AttachInteraction {
  /// A caption [over] the limit.
  const AttachInteraction$CaptionTooLong({required this.over}) : super._();

  /// How many code points past the limit.
  final int over;

  @override
  bool operator ==(Object other) =>
      other is AttachInteraction$CaptionTooLong && other.over == over;

  @override
  int get hashCode => Object.hash(AttachInteraction$CaptionTooLong, over);

  @override
  String toString() => 'AttachInteraction.captionTooLong(over: $over)';
}

/// [AttachInteraction.refused].
final class AttachInteraction$Refused extends AttachInteraction {
  /// A refusal for [reason].
  const AttachInteraction$Refused(this.reason) : super._();

  /// Why.
  final AttachRefusal reason;

  @override
  bool operator ==(Object other) =>
      other is AttachInteraction$Refused && other.reason == reason;

  @override
  int get hashCode => Object.hash(AttachInteraction$Refused, reason);

  @override
  String toString() => 'AttachInteraction.refused(${reason.name})';
}
