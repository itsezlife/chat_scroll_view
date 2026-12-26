import 'dart:async';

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
  ViewOncePlayback(
    this._once, {
    this.interval = const Duration(milliseconds: 50),
  });

  final ViewOnceController _once;

  /// How often the position is told.
  final Duration interval;

  final Map<MediaItemId, _Read<MediaPlaybackState>> _states = {};
  final Map<MediaItemId, _Read<WidgetBuilder?>> _pictures = {};
  static const ValueListenable<MediaPlaybackLevel?> _silent = _Still(null);

  bool _isOpen(MediaItemId id) => _once.value.request?.entry.item.id == id;

  @override
  ValueListenable<MediaPlaybackState> stateOf(MediaItemId id) =>
      _states[id] ??= _Read(
        _once,
        () => _stateOf(id),
        interval: interval,
        moves: () => _isOpen(id) && _phase == MediaPlaybackPhase.playing,
      );

  MediaPlaybackPhase? get _phase => switch (_once.value) {
    ViewOnceState$Shown(:final phase) => switch (phase) {
      ViewOncePhase.loading => MediaPlaybackPhase.loading,
      ViewOncePhase.playing => MediaPlaybackPhase.playing,
      ViewOncePhase.held => MediaPlaybackPhase.paused,
    },
    // It goes as it looked: the row does not turn back to its play control.
    ViewOnceState$Leaving() => MediaPlaybackPhase.playing,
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
  late final ValueListenable<MediaItemId?> playingRound = _Read(
    _once,
    () => switch (_once.value.request) {
      final request? when request.isRound => request.entry.item.id,
      _ => null,
    },
  );

  @override
  bool get playsPictures => true;

  @override
  ValueListenable<WidgetBuilder?> pictureOf(MediaItemId id) =>
      _pictures[id] ??= _Read(
        _once,
        () => _isOpen(id) && (_once.player?.value.firstFrameRendered ?? false)
            ? _picture
            : null,
        followsPlayer: true,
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
    (playingRound as _Read<MediaItemId?>).dispose();
    _states.clear();
    _pictures.clear();
  }
}

/// A value read from the controller, told when it is another one. It hears the
/// controller only while someone hears it.
final class _Read<T> extends ChangeNotifier implements ValueListenable<T> {
  _Read(
    this._once,
    this._read, {
    this.interval,
    this.moves,
    this.followsPlayer = false,
  });

  final ViewOnceController _once;
  final T Function() _read;
  final Duration? interval;

  /// Whether the value changes by itself now, every [interval].
  final bool Function()? moves;

  /// Whether what the small player tells changes it too.
  final bool followsPlayer;

  ValueListenable<PlayerState>? _player;
  Timer? _timer;
  late T _value;
  bool _isGone = false;

  @override
  T get value => hasListeners ? _value : _read();

  @override
  void addListener(VoidCallback listener) {
    if (_isGone) return;
    if (!hasListeners) {
      _value = _read();
      _once.addListener(_look);
      _sync();
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    if (_isGone) return;
    super.removeListener(listener);
    if (!hasListeners) _leave();
  }

  void _look() {
    _sync();
    final value = _read();
    if (value == _value) return;
    _value = value;
    notifyListeners();
  }

  void _sync() {
    if (followsPlayer && !identical(_player, _once.player)) {
      _player?.removeListener(_look);
      _player = _once.player?..addListener(_look);
    }
    final interval = this.interval;
    if (interval != null && (moves?.call() ?? false)) {
      _timer ??= Timer.periodic(interval, (_) => _look());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _leave() {
    _timer?.cancel();
    _timer = null;
    _player?.removeListener(_look);
    _player = null;
    _once.removeListener(_look);
  }

  @override
  void dispose() {
    if (_isGone) return;
    _leave();
    _isGone = true;
    super.dispose();
  }
}

/// A value that never changes.
final class _Still<T> implements ValueListenable<T> {
  const _Still(this.value);

  @override
  final T value;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
