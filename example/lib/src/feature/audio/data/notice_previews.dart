import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/model/cue_samples.dart';
import 'package:chat_ui/chat_ui.dart' show SoundPreview, SoundPreview$Play;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeSoundSlot;
import 'package:content_model/content_model.dart'
    show
        PlayableNoticeSound,
        PlayableNoticeSound$File,
        PlayableNoticeSound$Silence,
        PlayableNoticeSound$Standard;
import 'package:mpx_cues/mpx_cues.dart'
    show SamplePlayback, SamplePlayer, SampleSource, SampleUse;

/// Plays the sound the user chooses for notices, one at a time.
///
/// The user asked to hear it: the app's sound switch and the device's ringer
/// do not silence it.
final class NoticePreviews {
  /// Previews played by [player], silent without one; the default sound is
  /// the notice's in [samples].
  NoticePreviews({required this.player, this.samples = CueSamples.app});

  /// What plays; null where nothing can.
  final SamplePlayer? player;

  /// The app's own samples.
  final CueSamples samples;

  // Which request is the last one: a file read for an earlier one is dropped.
  int _$turn = 0;
  SamplePlayback? _$sounding;

  /// Does what a picker asks.
  void take(SoundPreview preview) {
    _$turn++;
    _$sounding?.stop();
    _$sounding = null;
    if (preview case SoundPreview$Play(:final sound)) unawaited(_play(sound));
  }

  Future<void> _play(PlayableNoticeSound sound) async {
    final player = this.player;
    final (source, volume) = switch (sound) {
      PlayableNoticeSound$Standard(:final volume) => (
        samples.of[ChromeSoundSlot.notice],
        volume,
      ),
      PlayableNoticeSound$File(:final uri, :final volume)
          when uri.isScheme('file') =>
        (SampleSource.file(uri.toFilePath()), volume),
      PlayableNoticeSound$File() ||
      PlayableNoticeSound$Silence() => (null, null),
    };
    if (player == null || source == null) return;
    final turn = _$turn;
    await player.load(source);
    if (turn != _$turn) return;
    _$sounding = player.play(
      source,
      volume: volume ?? 1,
      use: SampleUse.askedFor,
    );
  }
}
