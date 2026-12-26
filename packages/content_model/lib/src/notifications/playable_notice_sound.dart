import 'package:content_model/src/notifications/notice_sound.dart';
import 'package:content_model/src/notifications/tone_catalog.dart';
import 'package:meta/meta.dart';

/// A [NoticeSound] turned into what a player can play now.
///
/// | The choice | Its file | What plays |
/// | --- | --- | --- |
/// | none, or volume 0 | — | [PlayableNoticeSound.silence] |
/// | standard | — | [PlayableNoticeSound.standard] |
/// | a tone | ready | [PlayableNoticeSound.file] |
/// | a tone | pending, missing, or the catalogue threw | [PlayableNoticeSound.standard], at the tone's volume |
///
/// A tone that cannot be played is never silence: the user asked to be told.
@immutable
sealed class PlayableNoticeSound {
  const PlayableNoticeSound._();

  /// Nothing plays.
  const factory PlayableNoticeSound.silence() = PlayableNoticeSound$Silence;

  /// The app's own notification sound, at [volume] when given.
  const factory PlayableNoticeSound.standard({double? volume}) =
      PlayableNoticeSound$Standard;

  /// The file at [uri], at [volume] when given.
  const factory PlayableNoticeSound.file(Uri uri, {double? volume}) =
      PlayableNoticeSound$File;

  /// What [sound] plays, its tone looked up in [catalog]. Never throws.
  static Future<PlayableNoticeSound> of(
    NoticeSound sound,
    ToneCatalog catalog,
  ) async {
    if (sound.isSilent) return const PlayableNoticeSound.silence();
    final standard = PlayableNoticeSound.standard(volume: sound.volume);
    if (sound is! NoticeSound$Tone) return standard;
    try {
      return switch (await catalog.resolve(sound.id)) {
        ToneFile$Ready(:final uri) => PlayableNoticeSound.file(
          uri,
          volume: sound.volume,
        ),
        ToneFile$Pending() || ToneFile$Missing() => standard,
      };
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.resolveFailed.report(error, stackTrace);
      return standard;
    }
  }
}

/// See [PlayableNoticeSound.silence].
final class PlayableNoticeSound$Silence extends PlayableNoticeSound {
  /// Nothing plays.
  const PlayableNoticeSound$Silence() : super._();

  @override
  bool operator ==(Object other) => other is PlayableNoticeSound$Silence;

  @override
  int get hashCode => (PlayableNoticeSound$Silence).hashCode;

  @override
  String toString() => 'PlayableNoticeSound.silence';
}

/// See [PlayableNoticeSound.standard].
final class PlayableNoticeSound$Standard extends PlayableNoticeSound {
  /// The app's own notification sound.
  const PlayableNoticeSound$Standard({this.volume}) : super._();

  /// How loud, 0 to 1, or null when not chosen.
  final double? volume;

  @override
  bool operator ==(Object other) =>
      other is PlayableNoticeSound$Standard && other.volume == volume;

  @override
  int get hashCode => Object.hash(PlayableNoticeSound$Standard, volume);

  @override
  String toString() => 'PlayableNoticeSound.standard(volume: $volume)';
}

/// See [PlayableNoticeSound.file].
final class PlayableNoticeSound$File extends PlayableNoticeSound {
  /// The file at [uri].
  const PlayableNoticeSound$File(this.uri, {this.volume}) : super._();

  /// Where the file is.
  final Uri uri;

  /// How loud, 0 to 1, or null when not chosen.
  final double? volume;

  @override
  bool operator ==(Object other) =>
      other is PlayableNoticeSound$File &&
      other.uri == uri &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(PlayableNoticeSound$File, uri, volume);

  @override
  String toString() => 'PlayableNoticeSound.file(volume: $volume)';
}
