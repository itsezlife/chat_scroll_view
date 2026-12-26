import 'package:flutter/widgets.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';

/// Builds one part of a round video's row in the box of the package's own,
/// [stock].
typedef MediaRoundSlotBuilder =
    Widget Function(BuildContext context, MediaCellData data, Widget stock);

/// The builders a host puts in place of single parts of a round video's row;
/// the package draws the parts left null.
///
/// A part keeps its place, its hits and its semantics whoever draws it. The
/// control of a round that is not here yet is
/// `MediaChromeSlots.statusControl`, as on every item. The row a round with
/// an open transcript is has the voice row's slots
/// (`MediaVoiceRowPolicy.slots`), with [picture] in its disc.
@immutable
final class MediaRoundRowSlots {
  /// The given builders.
  const MediaRoundRowSlots({
    this.picture,
    this.ring,
    this.clock,
    this.pausedGlyph,
    this.scan,
    this.transcriptButton,
  });

  /// The picture in its circle: the silent loop, and the player's over it.
  final MediaRoundSlotBuilder? picture;

  /// The progress ring, over the whole circle.
  final MediaRoundSlotBuilder? ring;

  /// The time's pill with its marks.
  final MediaRoundSlotBuilder? clock;

  /// The glyph in the middle of a paused round.
  final MediaRoundSlotBuilder? pausedGlyph;

  /// What shows while a side is held, over the whole circle.
  final MediaRoundSlotBuilder? scan;

  /// The transcribe button beside the circle.
  final MediaRoundSlotBuilder? transcriptButton;

  /// These slots with some builders replaced.
  MediaRoundRowSlots copyWith({
    MediaRoundSlotBuilder? picture,
    MediaRoundSlotBuilder? ring,
    MediaRoundSlotBuilder? clock,
    MediaRoundSlotBuilder? pausedGlyph,
    MediaRoundSlotBuilder? scan,
    MediaRoundSlotBuilder? transcriptButton,
  }) => MediaRoundRowSlots(
    picture: picture ?? this.picture,
    ring: ring ?? this.ring,
    clock: clock ?? this.clock,
    pausedGlyph: pausedGlyph ?? this.pausedGlyph,
    scan: scan ?? this.scan,
    transcriptButton: transcriptButton ?? this.transcriptButton,
  );
}
