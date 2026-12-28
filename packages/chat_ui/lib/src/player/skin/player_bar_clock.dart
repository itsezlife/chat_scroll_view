import 'package:chat_ui/src/listeners/frame_pace.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:flutter/foundation.dart';

/// Tells that time went by for what shows the position of a player's item: its
/// line and its times.
///
/// The player itself tells only that somebody moved it: a position that goes on
/// is no change of its state. The clock ticks only while the item plays, as
/// often as [step] asks for: with every frame where that is close to one
/// ([byFrames]), else by a timer, which asks for no frame between. Once the player has nothing it
/// stands at the last position, so that a row that leaves leaves as it was.
final class PlayerBarClock extends ChangeNotifier {
  /// A clock of [player].
  PlayerBarClock(PlayerControls player) : _player = player {
    _listen(player);
    _onPlayer();
  }

  void _listen(PlayerControls player) => player
    ..addListener(_onPlayer)
    ..addMoveListener(_onPlayer);

  void _unlisten(PlayerControls player) => player
    ..removeListener(_onPlayer)
    ..removeMoveListener(_onPlayer);

  /// The shortest step: a frame of a fast screen.
  static const Duration shortest = Duration(milliseconds: 8);

  /// A step this short is taken with every frame: a timer would be out of step
  /// with the screen, and some frames would show none and some two.
  static const Duration byFrames = Duration(milliseconds: 50);

  /// The longest step: a time in whole seconds is never late by more.
  static const Duration longest = Duration(milliseconds: 250);

  PlayerControls _player;
  late final FramePace _pace = FramePace(_tick);
  Duration _position = Duration.zero;

  /// The player it is of.
  PlayerControls get player => _player;
  set player(PlayerControls value) {
    if (value == _player) return;
    _unlisten(_player);
    _listen(_player = value);
    _onPlayer();
  }

  /// Where the item is.
  Duration get position => _position;

  /// How long a step is, between [shortest] and [longest].
  Duration get step => _step;
  Duration _step = longest;
  set step(Duration value) {
    final held = value < shortest
        ? shortest
        : value > longest
        ? longest
        : value;
    if (held == _step) return;
    _step = held;
    _run();
  }

  /// Whether nobody sees it now.
  bool get isMuted => _isMuted;
  bool _isMuted = false;
  set isMuted(bool value) {
    if (value == _isMuted) return;
    _isMuted = value;
    _run();
  }

  void _onPlayer() {
    if (_player.reading != null) _tick();
    _run();
  }

  void _run() {
    final isPlaying = _player.reading?.phase == PlayerBarPhase.playing;
    _pace.every = switch (isPlaying && !_isMuted) {
      true when _step <= byFrames => Duration.zero,
      true => _step,
      false => null,
    };
  }

  bool _tick() {
    final position = _player.position;
    if (position == _position) return false;
    _position = position;
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _pace.stop();
    _unlisten(_player);
    super.dispose();
  }
}
