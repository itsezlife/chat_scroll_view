import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

/// Plays what is played once, each kind with the engine its ordinary messages
/// play with.
final class OncePlayer implements PlayerBackend {
  const OncePlayer._(this._voice, this._round);

  /// The player over [backends]; null where nothing here plays both kinds.
  static OncePlayer? over(PlayerBackends backends) => switch ((
    backends.backendFor(SoundKind.voiceMessage, 'audio/ogg'),
    backends.backendFor(SoundKind.roundMessage, 'video/mp4'),
  )) {
    (final voice?, final round?) => OncePlayer._(voice, round),
    _ => null,
  };

  final PlayerBackend _voice;
  final PlayerBackend _round;

  @override
  PlayerEngine create(
    MediaKey key, {
    bool withEffects = false,
    PlayerEngineUse use = const PlayerEngineUse(),
  }) => (use.hasPicture ? _round : _voice).create(
    key,
    withEffects: withEffects,
    use: use,
  );

  @override
  AdjustSupport get effects => _round.effects;

  @override
  PlayerFrameReader openFrames(MediaKey key) => _round.openFrames(key);

  @override
  SoundArbiter get arbiter => _voice.arbiter;

  @override
  PictureInPicture get pictureInPicture => _round.pictureInPicture;
}
