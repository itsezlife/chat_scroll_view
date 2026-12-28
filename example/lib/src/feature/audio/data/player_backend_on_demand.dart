import 'package:mpx_core/mpx_core.dart'
    show AdjustSupport, MediaKey, SoundArbiter;
import 'package:mpx_player/mpx_player.dart';

/// A [PlayerBackend] made with the first engine asked of it.
///
/// A platform's backend starts native readers and channels, which an app
/// where nothing plays has no need of, and its first frame even less.
final class PlayerBackend$OnDemand implements PlayerBackend {
  /// The backend [make] makes, under the app's [arbiter].
  PlayerBackend$OnDemand({
    required this.arbiter,
    required PlayerBackend Function() make,
  }) : _make = make;

  final PlayerBackend Function() _make;
  late final PlayerBackend _$backend = _make();

  @override
  final SoundArbiter arbiter;

  @override
  PlayerEngine create(
    MediaKey key, {
    bool withEffects = false,
    PlayerEngineUse use = const PlayerEngineUse(),
  }) => _$backend.create(key, withEffects: withEffects, use: use);

  @override
  AdjustSupport get effects => _$backend.effects;

  @override
  PlayerFrameReader openFrames(MediaKey key) => _$backend.openFrames(key);

  @override
  PictureInPicture get pictureInPicture => _$backend.pictureInPicture;
}
