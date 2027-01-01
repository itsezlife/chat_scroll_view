import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_audio_row_policy.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';
import 'package:message_media/src/policy/row/media_transcript_look.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';
import 'package:mpx_core/mpx_core.dart' show MediaStatus, MediaStatusIcon;

/// Where an item that is seen or heard once plays.
enum MediaViewOncePlay {
  /// On a surface of its own, over the chat.
  ownSurface,

  /// Not here: the row says to open it on another device.
  elsewhere,
}

/// What varies per platform on the rows that play: voice, audio and round.
///
/// | Voice row | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Needs the whole file | yes | yes | no, streams | yes |
/// | Clock, idle | total, `mm:ss` | total, `m:ss` | total | total |
/// | Clock, active | elapsed | remaining, every 0.5 s | "elapsed / total" | "elapsed / total" |
/// | Clock while downloading | total | total | the bytes | total |
/// | Bars and gap | 2 + 1 | 2 + 2 | 2 + 1, at most 100 | 2 + 2 |
/// | Bar height | 2 to 16 | 2 to 18, on a base line | 3 to 17 | 4 to 23, on a base line |
/// | A bar shows | its first peak | its loudest | its loudest, a peak on a border counted once | the same |
/// | The highest bar is | a full peak | the item's loudest | the item's loudest | the item's loudest |
/// | Played colour moves | through the bars | bar by bar | through the bars | through the bars |
/// | Waveform's width | what the row leaves | the same | the same | 190 to 256 by length; 152 to 190 in a compact window |
/// | Seek | in any state, one on release | while active, on release | while active; holds the sound; time on hover | mouse: any state, live. Touch: while playing, on release |
/// | Speed button on the row | no | no | no | no |
/// | Speed button's tap | 1, 1.5, 2 | the same | 1 and the last other, 1.7 at first | the menu |
/// | Speed menu | long press | long press | hover | tap |
/// | Speed change told | yes | yes | no | no |
/// | Level behind the control | spectrum, 130 ms late | peak | the waveform's | none |
///
/// | Audio row | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Needs the whole file | no | no | no | no |
/// | Name | title | title | "performer – title" | "performer — title" |
/// | Info line | performer | performer, or the size | length and size; the clock while active | the same |
/// | Time | "elapsed / total" on a third line | none | "elapsed / total" while active | elapsed, beside the seek line |
/// | Cover on the control | yes | yes | yes | yes |
/// | Control | 44 | 44 | 44 | 48 |
/// | Row, alone | 78, three lines, 270 wide at least | the file row's | the file row's | 64 |
/// | A long name is cut | at its end | in its middle | in its middle | in its middle |
/// | Scrim over the cover | 39 % | 30 % | 33 % | 30 % |
/// | Seek line | in the performer's place while active, on release | none | none | in the info line once started, live |
///
/// | Round row | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Silent loop when idle | with autoplay | with autoplay | with autoplay | with autoplay |
/// | One seen once, sent or received | covered and still, its length told | the same, no length | covered and still, its length told | the same |
/// | Grows to | the shorter side − 28, keyboard down, portrait | 404, or the width − 20 | — | — |
/// | Clock, active | remaining | elapsed | remaining, the started second counted | remaining |
/// | Mark while silent | — | — | — | a crossed speaker |
/// | Ring seek | while paused, from the press, live, each 100 ms, plays after; a hold scans | while active, taps too, live, to 0.99, plays after | while paused, on release | none |
/// | The chat follows to the next | fewer than 5 rows away | when both show | always | never |
/// | Stands still meanwhile | other rounds | nothing | everything | videos |
/// | Screen kept on | yes | no | yes | no |
/// | Buffering shows after | 1 s, then at once | 0.75 s | 0.5 s, fades 500 / 200 ms | at once |
///
/// | Every row | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Counts as listened ([opened]) | when asked | when playing | when playing | on the first progress |
/// | Unlistened mark goes | at once | at once | at once | when the server confirms |
/// | Seen or heard once | its own surface | its own surface | its own surface | elsewhere |
/// | Transcript's states ([transcription]) | [TranscriptionPolicy.android] | [TranscriptionPolicy.ios] | [TranscriptionPolicy.desktop] | [TranscriptionPolicy.web] |
/// | Transcribe button | 30 × 24, touch + 8 | 30 × 30, radius 10 | 28 × 22, radius 4 | 32 × 24, radius 5, beside the waveform |
/// | Room beside the waveform | 34 | 34 | 38 | 36 |
/// | Shortest load | 350 ms | — | — | — |
/// | A model that downloads | in the text's place | the same | the same | the same |
/// | A failure's reason | in the text's place | the same | the same | the same |
/// | Transcript stands | in the caption's place | under the waveform | under the waveform | after the row |
/// | Selected | — | in the menu's preview | in place | in place |
/// | In the message's Copy | yes | yes | yes | no |
/// | Row keeps its top | over 20 % of the list | always | as any row | always |
/// | Word being said is tinted | 220 ms in, 160 ms between | no | no | no |
///
/// A platform value is a preset, never a fork: a host with another design
/// changes one part with [copyWith], or gives its own.
@immutable
final class MediaRowPolicy {
  /// A policy of the given parts.
  const MediaRowPolicy({
    required this.voice,
    required this.audio,
    required this.round,
    required this.opened,
    required this.transcription,
    required this.transcript,
    this.viewOnce = MediaViewOncePlay.ownSurface,
  });

  /// See the table.
  const MediaRowPolicy.android()
    : this(
        voice: MediaVoiceRowPolicy.android,
        audio: MediaAudioRowPolicy.android,
        round: MediaRoundRowPolicy.android,
        opened: ContentOpenedPolicy.android,
        transcription: TranscriptionPolicy.android,
        transcript: MediaTranscriptLook.android,
      );

  /// See the table.
  const MediaRowPolicy.ios()
    : this(
        voice: MediaVoiceRowPolicy.ios,
        audio: MediaAudioRowPolicy.ios,
        round: MediaRoundRowPolicy.ios,
        opened: ContentOpenedPolicy.ios,
        transcription: TranscriptionPolicy.ios,
        transcript: MediaTranscriptLook.ios,
      );

  /// See the table.
  const MediaRowPolicy.desktop()
    : this(
        voice: MediaVoiceRowPolicy.desktop,
        audio: MediaAudioRowPolicy.desktop,
        round: MediaRoundRowPolicy.desktop,
        opened: ContentOpenedPolicy.desktop,
        transcription: TranscriptionPolicy.desktop,
        transcript: MediaTranscriptLook.desktop,
      );

  /// See the table. Its waveform's width follows the window and its seek the
  /// pointer, whatever system the browser runs on.
  const MediaRowPolicy.web()
    : this(
        voice: MediaVoiceRowPolicy.web,
        audio: MediaAudioRowPolicy.web,
        round: MediaRoundRowPolicy.web,
        opened: ContentOpenedPolicy.web,
        transcription: TranscriptionPolicy.web,
        transcript: MediaTranscriptLook.web,
        viewOnce: MediaViewOncePlay.elsewhere,
      );

  /// The voice row.
  final MediaVoiceRowPolicy voice;

  /// The audio form of the file row.
  final MediaAudioRowPolicy audio;

  /// The round video.
  final MediaRoundRowPolicy round;

  /// When a message counts as listened, and when its mark goes.
  final ContentOpenedPolicy opened;

  /// Where the transcribe button is, and how a transcript behaves.
  final TranscriptionPolicy transcription;

  /// How the button looks, and where the transcript stands.
  final MediaTranscriptLook transcript;

  /// Where an item seen or heard once plays.
  final MediaViewOncePlay viewOnce;

  /// Whether an item of [kind] plays only when all of it is here.
  bool needsWholeFile(MediaItemKind kind) => switch (kind) {
    MediaItemKind.voice => voice.needsWholeFile,
    MediaItemKind.audio => audio.needsWholeFile,
    _ => false,
  };

  /// What the play control of an item of [kind] shows, its transfer at
  /// [transfer] and its playback at [playback]:
  ///
  /// | | Shows |
  /// | --- | --- |
  /// | sending | [transfer]'s own: the cancel in its arc |
  /// | playing | pause |
  /// | paused | play |
  /// | not here, and all of it is needed | [transfer]'s own: download, or cancel in its arc |
  /// | loading, its bytes on their way | pause, in a turning arc |
  /// | loading, all of it here | pause: what is here is not waited for |
  /// | anything else | play |
  MediaStatus controlOf(
    MediaItemKind kind,
    MediaStatus transfer,
    MediaPlaybackState playback,
  ) {
    if (transfer.upload) return transfer;
    final phase = switch (playback) {
      MediaPlaybackState$Active(:final phase) => phase,
      _ => null,
    };
    final absent =
        transfer.icon == MediaStatusIcon.download ||
        transfer.icon == MediaStatusIcon.cancel;
    return switch (phase) {
      MediaPlaybackPhase.playing => const MediaStatus.icon(
        MediaStatusIcon.pause,
      ),
      MediaPlaybackPhase.paused => const MediaStatus.icon(MediaStatusIcon.play),
      _ when absent && needsWholeFile(kind) => transfer,
      MediaPlaybackPhase.loading when absent => const MediaStatus.progress(
        null,
        icon: MediaStatusIcon.pause,
      ),
      MediaPlaybackPhase.loading => const MediaStatus.icon(
        MediaStatusIcon.pause,
      ),
      null => const MediaStatus.icon(MediaStatusIcon.play),
    };
  }

  /// What stands in the middle of a round video, or null for nothing: the
  /// download, or its cancel, of one that is not here; a play glyph where it
  /// does not loop by itself ([loops]). One that is a slot's has none.
  MediaStatus? roundMarkOf(
    MediaStatus transfer,
    MediaPlaybackState playback, {
    required bool loops,
  }) {
    if (transfer.upload) return transfer;
    if (playback is MediaPlaybackState$Active) return null;
    return switch (transfer.icon) {
      MediaStatusIcon.download || MediaStatusIcon.cancel => transfer,
      _ when loops => null,
      _ => const MediaStatus.icon(MediaStatusIcon.play),
    };
  }

  /// This policy with some parts replaced.
  MediaRowPolicy copyWith({
    MediaVoiceRowPolicy? voice,
    MediaAudioRowPolicy? audio,
    MediaRoundRowPolicy? round,
    ContentOpenedPolicy? opened,
    TranscriptionPolicy? transcription,
    MediaTranscriptLook? transcript,
    MediaViewOncePlay? viewOnce,
  }) => MediaRowPolicy(
    voice: voice ?? this.voice,
    audio: audio ?? this.audio,
    round: round ?? this.round,
    opened: opened ?? this.opened,
    transcription: transcription ?? this.transcription,
    transcript: transcript ?? this.transcript,
    viewOnce: viewOnce ?? this.viewOnce,
  );
}
