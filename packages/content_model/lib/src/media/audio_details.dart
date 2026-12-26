import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/media/waveform.dart';
import 'package:meta/meta.dart';

/// What only audio has, beside the general facts of its descriptor (its
/// length, size, MIME type and file name).
///
/// | Kind of item | Details |
/// | --- | --- |
/// | `voice` | [AudioDetails.voice]: its waveform |
/// | `audio` | [AudioDetails.track]: title, performer, cover |
/// | `round`, and every other | none |
///
/// The variants share no field, so a voice with a performer cannot be
/// built. An item without details still draws: a voice as a flat waveform, a
/// track under its file name.
@immutable
sealed class AudioDetails {
  /// A voice recording's [waveform].
  const factory AudioDetails.voice(Waveform waveform) = AudioDetails$Voice;

  /// An audio file's tags, each null when the file has none: its [title],
  /// its [performer], and the picture its [cover] names.
  const factory AudioDetails.track({
    String? title,
    String? performer,
    ContentKey? cover,
  }) = AudioDetails$Track;

  const AudioDetails._();
}

/// [AudioDetails.voice].
final class AudioDetails$Voice extends AudioDetails {
  /// See [AudioDetails.voice].
  const AudioDetails$Voice(this.waveform) : super._();

  /// The recording's loudness profile.
  final Waveform waveform;

  @override
  bool operator ==(Object other) =>
      other is AudioDetails$Voice && other.waveform == waveform;

  @override
  int get hashCode => Object.hash(AudioDetails$Voice, waveform);

  @override
  String toString() => 'AudioDetails.voice($waveform)';
}

/// [AudioDetails.track].
final class AudioDetails$Track extends AudioDetails {
  /// See [AudioDetails.track].
  const AudioDetails$Track({this.title, this.performer, this.cover})
    : super._();

  /// The track's title, or null without one.
  final String? title;

  /// Who performs it, or null when the file does not say.
  final String? performer;

  /// The picture of its cover, or null without one. It loads like any
  /// content, and a row draws without it.
  final ContentKey? cover;

  @override
  bool operator ==(Object other) =>
      other is AudioDetails$Track &&
      other.title == title &&
      other.performer == performer &&
      other.cover == cover;

  @override
  int get hashCode => Object.hash(AudioDetails$Track, title, performer, cover);

  // The tags are user content: they stay out of logs.
  @override
  String toString() =>
      'AudioDetails.track(${cover == null ? 'no cover' : 'cover'})';
}
