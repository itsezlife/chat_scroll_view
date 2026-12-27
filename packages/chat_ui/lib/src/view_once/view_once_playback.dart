import 'package:chat_ui/src/listeners/derived_value.dart';
import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_player/mpx_player.dart';

/// The open view-once item, as the rows of its surface read it.
///
/// The controller makes it (`ViewOnceController.playback`); a host puts it
/// over its message with a `MediaItemPlaybackScope`. A view-once item takes no
/// intent: a seek, a speed, a scan and a pause change nothing. The one
/// exception is a toggle of an item the system held, which goes on with it.
final class ViewOncePlayback implements MediaItemPlayback {
  /// The item [_once] has open. While it plays and a row looks at it, its
  /// position is told every [interval].
  ViewOncePlayback(this._once, {this.interval = Duration.zero});

  final ViewOnceController _once;

  /// How often the position is told: zero with every frame of the screen.
  final Duration interval;

  final Map<MediaItemId, DerivedValue<MediaPlaybackState>> _states = {};
  final Map<MediaItemId, DerivedValue<WidgetBuilder?>> _pictures = {};
  static const ValueListenable<MediaPlaybackLevel?> _silent = StillValue(null);

  bool _isOpen(MediaItemId id) => _once.value.request?.entry.item.id == id;

  @override
  ValueListenable<MediaPlaybackState> stateOf(MediaItemId id) =>
      _states[id] ??= DerivedValue(
        [_once],
        () => _stateOf(id),
        tick: (state) => switch (state) {
          MediaPlaybackState$Active(phase: MediaPlaybackPhase.playing) =>
            interval,
          _ => null,
        },
      );

  MediaPlaybackPhase? get _phase => switch (_once.value) {
    ViewOnceState$Shown(:final phase) => switch (phase) {
      ViewOncePhase.loading => MediaPlaybackPhase.loading,
      ViewOncePhase.playing => MediaPlaybackPhase.playing,
      ViewOncePhase.held => MediaPlaybackPhase.paused,
    },
    // Spent, it goes as it looked. One that keeps its content is its row's
    // again from the first frame of the way back, so that what moves with the
    // sound has settled as it lands.
    ViewOnceState$Leaving(isSpent: true) => MediaPlaybackPhase.playing,
    ViewOnceState$Leaving() => null,
    ViewOnceState$Closed() => null,
  };

  MediaPlaybackState _stateOf(MediaItemId id) => switch (_phase) {
    final phase? when _isOpen(id) => MediaPlaybackState.active(
      phase,
      position: _once.position,
      duration: _once.duration,
    ),
    _ => const MediaPlaybackState.idle(),
  };

  @override
  late final ValueListenable<MediaItemId?> playingRound = DerivedValue(
    [_once],
    () => switch (_once.value.request) {
      final request? when request.isRound => request.entry.item.id,
      _ => null,
    },
  );

  @override
  bool get playsPictures => true;

  @override
  ValueListenable<WidgetBuilder?> pictureOf(MediaItemId id) =>
      _pictures[id] ??= DerivedValue(
        [_once],
        () => _isOpen(id) && (_once.player?.value.firstFrameRendered ?? false)
            ? _picture
            : null,
        follows: () => _once.player,
      );

  Widget _picture(BuildContext context) => switch (_once.player) {
    final player? => PlayerPicture(state: player, fit: BoxFit.cover),
    null => const SizedBox.shrink(),
  };

  @override
  ValueListenable<MediaPlaybackLevel?> levelOf(MediaItemId id) =>
      _once.level ?? _silent;

  @override
  void toggle(MediaItemId id) {
    if (_isOpen(id)) _once.resume();
  }

  @override
  void seek(MediaItemId id, double fraction) {}

  @override
  void beginScrub(MediaItemId id, {bool pauses = false}) {}

  @override
  void endScrub(MediaItemId id, {bool plays = false}) {}

  @override
  void setSpeed(MediaItemId id, double speed) {}

  @override
  void scan(MediaItemId id, double? rate) {}

  @override
  void openTranscript(MediaItemId id) {}

  /// Tells nothing any more.
  void dispose() {
    for (final read in [..._states.values, ..._pictures.values]) {
      read.dispose();
    }
    (playingRound as DerivedValue<MediaItemId?>).dispose();
    _states.clear();
    _pictures.clear();
  }
}
