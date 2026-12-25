import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/edit/attach_edit_results.dart';
import 'package:flutter/foundation.dart';

/// What the picture of one item says of itself in the box.
///
/// | Item | Mark |
/// | --- | --- |
/// | edited | the pencil |
/// | video | play, but under a spoiler; its length, once known |
/// | animation, or what moves without sound | GIF |
/// | a large photo that goes in high quality | HD |
/// | a video with a chosen quality | "720p" |
/// | gone after a time | its seconds, or 1 for one view |
@immutable
final class ConfirmBoxMarks {
  /// Exactly these.
  const ConfirmBoxMarks({
    this.isEdited = false,
    this.hasPlay = false,
    this.isGif = false,
    this.isHd = false,
    this.length,
    this.quality,
    this.timer,
  });

  /// Those of [item] in [box].
  factory ConfirmBoxMarks.of(ConfirmBoxController box, AttachItem item) {
    final isEdited = ConfirmBoxPictures.editedOf(item) != null;
    if (box.style.badges == null) return ConfirmBoxMarks(isEdited: isEdited);
    final settings = AttachEditResults.settingsOf(item);
    final size = item.effectiveDimensions;
    final isGif = item.isAnimated;
    final isVideo = !isGif && item.effectiveKind == AttachKind.video;
    return ConfirmBoxMarks(
      isEdited: isEdited,
      hasPlay: isVideo && !item.spoiler,
      isGif: isGif,
      isHd:
          item.effectiveKind == AttachKind.photo &&
          (box.panel.options.value.highQuality ||
              (settings?.photoHd ?? false)) &&
          (size?.longSide ?? 0) > box.selection.policy.standardPhotoSide,
      length: isVideo ? item.effectiveDuration : null,
      quality: isVideo && settings?.videoStep != null && size != null
          ? '${size.width < size.height ? size.width : size.height}p'
          : null,
      timer: switch (item.timer) {
        null => null,
        AttachTimer(after: null) => '1',
        AttachTimer(:final after?) => '${after.inSeconds}',
      },
    );
  }

  /// Whether an edit made it.
  final bool isEdited;

  /// Whether the play disc is on it.
  final bool hasPlay;

  /// Whether it moves without sound.
  final bool isGif;

  /// Whether it goes in high quality.
  final bool isHd;

  /// How long it plays.
  final Duration? length;

  /// The quality chosen for a video.
  final String? quality;

  /// The seconds it is seen for.
  final String? timer;

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxMarks &&
      other.isEdited == isEdited &&
      other.hasPlay == hasPlay &&
      other.isGif == isGif &&
      other.isHd == isHd &&
      other.length == length &&
      other.quality == quality &&
      other.timer == timer;

  @override
  int get hashCode =>
      Object.hash(isEdited, hasPlay, isGif, isHd, length, quality, timer);
}
