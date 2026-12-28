import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_chrome_slots.dart';
import 'package:message_media/src/chrome/media_countdown_ring.dart';
import 'package:message_media/src/layout/media_file_row.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:message_media/src/outgoing/media_send_state.dart';
import 'package:message_media/src/paint/media_audio_row_cell.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:message_media/src/paint/media_round_cell.dart';
import 'package:message_media/src/paint/media_row_cell.dart';
import 'package:message_media/src/paint/media_voice_row_cell.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart';
import 'package:message_media/src/policy/message_media_policy.dart';
import 'package:message_media/src/policy/row/media_row_policy.dart';
import 'package:mpx_core/mpx_core.dart';

/// What a cell builder draws: one laid-out cell and its item.
@immutable
final class MediaCellData {
  /// The [cell] of [item] in [block].
  const MediaCellData({
    required this.cell,
    required this.item,
    required this.block,
    required this.family,
    required this.autoplay,
    this.downloadContext,
    this.fileRow,
    this.fileStack,
    this.chrome,
    this.correlation = ChatCorrelation.none,
    this.sendState = MediaSendState.none,
    this.fileRowColors,
    this.rows,
    this.pressable = false,
    this.isOutgoing = false,
    this.contentOpened = true,
    this.countdown,
  });

  /// The cell: rect, fit, neighbours and resolved corner radii.
  final MediaCell cell;

  /// The item the cell draws.
  final MediaItem item;

  /// The block the cell sits in.
  final MediaBlock block;

  /// The platform family of the policy that laid it out.
  final MessageMediaPlatform family;

  /// Whether the cell plays inline, muted (the policy's autoplay for this
  /// cell).
  final bool autoplay;

  /// The class of conversation the media is shown in, which the scope's
  /// auto-download rules weigh.
  final AutoDownloadContext? downloadContext;

  /// A file row's laid-out geometry; null for a box, or a row whose layout
  /// step reported none.
  final MediaFileRow? fileRow;

  /// The file rows' policy (type, strings, corners, mirroring) a row cell
  /// draws by; null for a box.
  final MediaFileStackPolicy? fileStack;

  /// The policy's chrome slots, whose info badge (a box's) and status
  /// control and sent check (a box's and a row's) the cell draws; null keeps
  /// the stock parts.
  final MediaChromeSlots? chrome;

  /// The ids a slot's failure names.
  final ChatCorrelation correlation;

  /// Where the message stands if it is being sent: a failed one shows no
  /// status control.
  final MediaSendState sendState;

  /// The colours of a file row's box (its disc, the disc's icon, the box
  /// fill) for the message's side; null keeps the row's defaults.
  final MediaFileRowColors? fileRowColors;

  /// The policy of the rows that play.
  final MediaRowPolicy? rows;

  /// Whether a press on the cell's controls is shown: not in message
  /// selection, nor in a view that takes no gestures.
  final bool pressable;

  /// Whether the message is the user's own.
  final bool isOutgoing;

  /// Whether the message's media was listened to or seen: by the user, or on
  /// an own message by someone it was sent to.
  final bool contentOpened;

  /// The time what stays some seconds has left, once it was opened
  /// (`MediaVeilDisc`); null while none runs.
  final MediaRunningCountdown? countdown;

  @override
  bool operator ==(Object other) =>
      other is MediaCellData &&
      other.cell == cell &&
      other.item == item &&
      other.block == block &&
      other.family == family &&
      other.autoplay == autoplay &&
      other.downloadContext == downloadContext &&
      other.fileRow == fileRow &&
      other.fileStack == fileStack &&
      other.chrome == chrome &&
      other.correlation == correlation &&
      other.sendState == sendState &&
      other.fileRowColors == fileRowColors &&
      other.rows == rows &&
      other.pressable == pressable &&
      other.isOutgoing == isOutgoing &&
      other.contentOpened == contentOpened &&
      other.countdown == countdown;

  @override
  int get hashCode => Object.hash(
    cell,
    item,
    block,
    family,
    autoplay,
    downloadContext,
    fileRow,
    fileStack,
    chrome,
    correlation,
    sendState,
    fileRowColors,
    rows,
    pressable,
    isOutgoing,
    contentOpened,
    countdown,
  );
}

/// Builds the widget of one cell, sized to the cell's rect by the view.
typedef MediaCellBuilder =
    Widget Function(BuildContext context, MediaCellData data);

/// The cell builders of a message media policy, one per shape, each
/// replaceable on its own.
///
/// | Builder | Kinds | Default |
/// | --- | --- | --- |
/// | [box] | photo, video, animation | [MediaBoxCell] |
/// | [row] | file and custom kinds | [MediaRowCell] |
/// | [audio] | audio | [MediaAudioRowCell] |
/// | [voice] | voice | [MediaVoiceRowCell] |
/// | [round] | round | [MediaRoundCell] |
@immutable
final class MediaCellBuilders {
  /// The given builders; each defaults to the package's own.
  const MediaCellBuilders({
    this.box = MediaBoxCell.builder,
    this.row = MediaRowCell.builder,
    this.audio = MediaAudioRowCell.builder,
    this.voice = MediaVoiceRowCell.builder,
    this.round = MediaRoundCell.builder,
  });

  /// Builds a box (photo, video, animation).
  final MediaCellBuilder box;

  /// Builds a file row (file and custom kinds).
  final MediaCellBuilder row;

  /// Builds the row of an audio file.
  final MediaCellBuilder audio;

  /// Builds the row of a voice message.
  final MediaCellBuilder voice;

  /// Builds a round video, and the row it is with its transcript.
  final MediaCellBuilder round;

  /// The builder of a cell of [kind].
  MediaCellBuilder of(MediaItemKind kind) => switch (kind) {
    MediaItemKind.audio => audio,
    MediaItemKind.voice => voice,
    MediaItemKind.round => round,
    _ => kind.isPicture ? box : row,
  };

  /// A copy with the given builders replaced.
  MediaCellBuilders copyWith({
    MediaCellBuilder? box,
    MediaCellBuilder? row,
    MediaCellBuilder? audio,
    MediaCellBuilder? voice,
    MediaCellBuilder? round,
  }) => MediaCellBuilders(
    box: box ?? this.box,
    row: row ?? this.row,
    audio: audio ?? this.audio,
    voice: voice ?? this.voice,
    round: round ?? this.round,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaCellBuilders &&
      other.box == box &&
      other.row == row &&
      other.audio == audio &&
      other.voice == voice &&
      other.round == round;

  @override
  int get hashCode => Object.hash(box, row, audio, voice, round);
}
