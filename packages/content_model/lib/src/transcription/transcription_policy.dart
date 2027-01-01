import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/transcription/transcription.dart';
import 'package:content_model/src/transcription/transcription_state.dart';
import 'package:meta/meta.dart';

/// A trait of a message that can keep the transcribe button off it.
enum TranscriptionBar {
  /// Not sent yet, or still uploading.
  unsent,

  /// Goes after it is opened.
  viewOnce,

  /// Shown in a link preview or a page.
  linkPreview,

  /// A prepared reply, not a message of a chat.
  quickReply,

  /// In an end-to-end encrypted chat whose recordings the recogniser behind
  /// the seam could send away. Not given where it keeps them on the device.
  secret,

  /// Waits for its time to be sent.
  scheduled,

  /// Shown to the user alone and not kept.
  ephemeral,

  /// Shown in a chat's log of actions.
  actionLog,
}

/// How the transcribe button stands on an item.
enum TranscriptionButton {
  /// Not there.
  hidden,

  /// There, with a lock: a tap is the host's to answer.
  locked,

  /// There.
  ready,
}

/// What a tap on the transcribe button does.
enum TranscriptionTap {
  /// Nothing.
  ignore,

  /// Asks for the transcript, and shows it as it comes.
  transcribe,

  /// Shows the transcript there is.
  open,

  /// Hides it.
  close,

  /// Hides it and drops the request that runs.
  cancel,
}

/// How a transcript in which nothing was recognised shows.
enum TranscriptionEmpty {
  /// A small notice in the transcript's place.
  notice,

  /// Nothing: the button is closed again.
  closed,

  /// As a failure.
  failure,
}

/// How long a transcript is worth keeping.
enum TranscriptionKeep {
  /// With the message, between launches.
  withMessage,

  /// Until the app closes.
  session,

  /// As long as its row is there.
  row,
}

/// Where the transcribe button is, what the host's answers look like on it,
/// and how a transcript behaves.
///
/// Who may transcribe is not here: it is the host's answer
/// ([Transcription.accessTo]), its plans, trials and length limits behind it.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | On a voice | with a waveform | yes | yes | yes |
/// | On a round video | yes | yes | yes | yes |
/// | Not on | unsent, view once, link preview, quick reply, secret | view once, link preview, scheduled, secret | unsent, view once, link preview, scheduled, action log | unsent, ephemeral |
/// | Access hidden | hidden | hidden | hidden | ready, refused on the tap |
/// | Access locked | locked | locked | locked | ready, refused on the tap |
/// | Access too long | ready, refused on the tap | the same | the same | the same |
/// | Tap while nothing is heard yet | ignored | ignored | ignored | ignored |
/// | Tap while a model downloads | ignored | ignored | ignored | ignored |
/// | Tap on text still coming | ignored | ignored | ignored | ignored |
/// | Nothing recognised | a notice | a notice | a notice | as a failure |
/// | Tap after a failure | asks again | asks again | asks again | asks again |
/// | Text kept | with the message | with the message | for the session | with the message |
/// | Open state kept | yes | no | no | no |
///
/// A platform value is a preset, never a fork: a host with another design
/// gives its own.
@immutable
final class TranscriptionPolicy {
  /// A policy of the given parts.
  const TranscriptionPolicy({
    this.kinds = const [MediaItemKind.voice, MediaItemKind.round],
    this.voiceNeedsWaveform = false,
    this.bars = const {TranscriptionBar.unsent},
    this.asksAccessOnTap = false,
    this.closeCancels = false,
    this.empty = TranscriptionEmpty.notice,
    this.keep = TranscriptionKeep.session,
    this.keepsOpen = false,
  });

  /// See the table.
  static const TranscriptionPolicy android = TranscriptionPolicy(
    voiceNeedsWaveform: true,
    bars: {
      TranscriptionBar.unsent,
      TranscriptionBar.viewOnce,
      TranscriptionBar.linkPreview,
      TranscriptionBar.quickReply,
      TranscriptionBar.secret,
    },
    keep: TranscriptionKeep.withMessage,
    keepsOpen: true,
  );

  /// See the table.
  static const TranscriptionPolicy ios = TranscriptionPolicy(
    bars: {
      TranscriptionBar.viewOnce,
      TranscriptionBar.linkPreview,
      TranscriptionBar.scheduled,
      TranscriptionBar.secret,
    },
    keep: TranscriptionKeep.withMessage,
  );

  /// See the table.
  static const TranscriptionPolicy desktop = TranscriptionPolicy(
    bars: {
      TranscriptionBar.unsent,
      TranscriptionBar.viewOnce,
      TranscriptionBar.linkPreview,
      TranscriptionBar.scheduled,
      TranscriptionBar.actionLog,
    },
  );

  /// See the table.
  static const TranscriptionPolicy web = TranscriptionPolicy(
    bars: {TranscriptionBar.unsent, TranscriptionBar.ephemeral},
    asksAccessOnTap: true,
    empty: TranscriptionEmpty.failure,
    keep: TranscriptionKeep.withMessage,
  );

  /// The kinds of item with the button.
  final List<MediaItemKind> kinds;

  /// Whether a voice message without a waveform has no button.
  final bool voiceNeedsWaveform;

  /// The traits that keep the button off a message.
  final Set<TranscriptionBar> bars;

  /// Whether the button is the same for everyone, the host's access read
  /// only when it is tapped.
  final bool asksAccessOnTap;

  /// Whether text still coming can be closed, which drops its request, and
  /// whether a request goes with the chat it was made in. No preset has it: a
  /// request outlives the surface that asked.
  final bool closeCancels;

  /// How an empty transcript shows.
  final TranscriptionEmpty empty;

  /// How long a transcript is worth keeping: the host's to do.
  final TranscriptionKeep keep;

  /// Whether an open transcript is open again when its row comes back.
  final bool keepsOpen;

  /// The button on [item] of a message with [traits], for the host's
  /// [access]. A [MediaItem.lifetime] that ends counts as
  /// [TranscriptionBar.viewOnce].
  TranscriptionButton buttonOf(
    MediaItem item, {
    required TranscriptionAccess access,
    Set<TranscriptionBar> traits = const {},
  }) {
    final barred =
        !kinds.contains(item.kind) ||
        bars.any(traits.contains) ||
        (item.lifetime.isLimited && bars.contains(TranscriptionBar.viewOnce)) ||
        (voiceNeedsWaveform &&
            item.kind == MediaItemKind.voice &&
            item.audio is! AudioDetails$Voice);
    if (barred) return TranscriptionButton.hidden;
    if (asksAccessOnTap) return TranscriptionButton.ready;
    return switch (access) {
      TranscriptionAccess.allowed ||
      TranscriptionAccess.tooLong => TranscriptionButton.ready,
      TranscriptionAccess.locked => TranscriptionButton.locked,
      TranscriptionAccess.hidden => TranscriptionButton.hidden,
    };
  }

  /// What a tap on the button does while the transcript is at [state] and
  /// [open] or not.
  TranscriptionTap tapOn(TranscriptionState state, {required bool open}) =>
      switch (state) {
        TranscriptionState$None() ||
        TranscriptionState$Failed() => TranscriptionTap.transcribe,
        TranscriptionState$Pending() ||
        TranscriptionState$Downloading() => TranscriptionTap.ignore,
        TranscriptionState$Partial() =>
          open && closeCancels
              ? TranscriptionTap.cancel
              : TranscriptionTap.ignore,
        TranscriptionState$Done() =>
          open ? TranscriptionTap.close : TranscriptionTap.open,
      };
}
