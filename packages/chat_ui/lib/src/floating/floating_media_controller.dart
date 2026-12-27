import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';
import 'package:chat_ui/src/floating/floating_media_policy.dart';
import 'package:chat_ui/src/floating/floating_media_release.dart';
import 'package:chat_ui/src/floating/floating_media_state.dart';
import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:message_media/message_media.dart' show MediaRowPictures;
import 'package:mpx_core/mpx_core.dart' show SoundKind;
import 'package:mpx_player/mpx_player.dart';

/// The media item whose picture a playing [item] is; null when no row can
/// show it.
typedef FloatingMediaItemOf = MediaItemId? Function(PlaybackItem item);

/// The round video that floats over the app while its row cannot show it,
/// with no widget: the shared player and the rows in, one
/// [FloatingMediaState] out, and what the user does on it.
///
/// One for the app, above its screens. It observes playback and commands it;
/// a float that hides or a window that goes leaves the item playing, and only
/// one the user throws out ends it. The player and the rows are the host's and
/// are not disposed here.
///
/// | Call | Shown | Otherwise |
/// | --- | --- | --- |
/// | [toggle] | pauses or plays | nothing |
/// | [reveal] | tells the reveal listeners, where the policy reveals | nothing |
/// | [letGo] | rests and keeps the place, or throws it out | nothing |
/// | [dismiss] | throws it out; the skin answers with [dismissed] | nothing |
final class FloatingMediaController
    implements ValueListenable<FloatingMediaState> {
  /// The float of [player]'s round videos.
  ///
  /// [rows] knows whether a row shows an item's picture; it is the one the
  /// chats have in scope. [recording] is whether a round is being recorded
  /// now. [itemOf] finds the media item of what plays, which a
  /// [ChatPlaybackEntry] tells by itself. [afterFrame] calls back at the end
  /// of a frame, for tests.
  FloatingMediaController({
    required SharedPlayer player,
    required MediaRowPictures rows,
    required this.policy,
    this.places,
    this.slot = 'round',
    ValueListenable<bool>? recording,
    FloatingMediaItemOf? itemOf,
    void Function(VoidCallback callback)? afterFrame,
  }) : _player = player,
       _rows = rows,
       _recording = recording,
       _itemOf = itemOf ?? _entryOf,
       _afterFrame = afterFrame ?? _nextFrame {
    if (!policy.isOffered) return;
    _player.voice.state.addListener(_slotChanged);
    _player.voice.picture.addListener(_look);
    _recording?.addListener(_look);
    _slotChanged();
  }

  static MediaItemId? _entryOf(PlaybackItem item) =>
      ChatPlaybackEntry.of(item)?.item.id;

  static void _nextFrame(VoidCallback callback) => SchedulerBinding.instance
    ..addPostFrameCallback((_) => callback())
    ..ensureVisualUpdate();

  final SharedPlayer _player;
  final MediaRowPictures _rows;
  final ValueListenable<bool>? _recording;
  final FloatingMediaItemOf _itemOf;
  final void Function(VoidCallback callback) _afterFrame;

  /// How it behaves.
  final FloatingMediaPolicy policy;

  /// Where its place is kept over a restart.
  final FloatingMediaPlaces? places;

  /// The name its place is kept under.
  final String slot;

  final ControllerValue<FloatingMediaState> _state = ControllerValue(
    const FloatingMediaState.absent(),
  );
  final ControllerValue<Object?> _window = ControllerValue(null);

  final ControllerListeners<ValueChanged<PlaybackItem>> _revealListeners =
      ControllerListeners();
  final ControllerListeners<VoidCallback> _moveListeners =
      ControllerListeners();
  final Map<FloatingMediaPlaceKey, FloatingMediaPlace> _kept = {};
  // The windows, the one the user was in last at the end.
  final List<Object> _windows = [];
  bool _isDisposed = false;

  // The place given last, for a window of a size without one.
  FloatingMediaPlace? _last;
  PlaybackQueue? _thrown;
  PlaybackItem? _item;
  ValueListenable<bool>? _row;
  bool _rowHad = false;
  // The look that is waited for: a row tells what it shows at the end of a
  // frame, so an item that has just started is not judged before.
  Object? _wait;

  void _slotChanged() {
    final playing = _player.voice.state.value.item;
    final item = playing?.kind == SoundKind.roundMessage ? playing : null;
    if (item != _item) {
      _row?.removeListener(_look);
      _item = item;
      _rowHad = false;
      _row = null;
      _wait = null;
      if (item != null) {
        if (_itemOf(item) case final id?) {
          _row = _rows.canShow(id)..addListener(_look);
        }
        if (_state.value.item == null) _waitForRow();
      }
    }
    _look();
    final position = switch (_player.voice.state.value) {
      PlaybackSlotState$Holding(:final position) => position,
      _ => null,
    };
    if (position == _movedTo) return;
    _movedTo = position;
    _moveListeners.tell((listener) => listener());
  }

  // Where the item was moved last.
  Duration? _movedTo;

  void _waitForRow() {
    final wait = _wait = Object();
    _afterFrame(
      () => _afterFrame(() {
        if (!identical(_wait, wait)) return;
        _wait = null;
        _look();
      }),
    );
  }

  void _look() {
    if (_isDisposed || !policy.isOffered) return;
    final was = _state.value;
    final item = _item;
    if (item == null) {
      if (was.item != null) {
        _state.value = FloatingMediaState.absent(
          last: was is FloatingMediaState$Dismissing
              ? FloatingMediaEnd.thrownOut
              : FloatingMediaEnd.ended,
        );
      }
      return;
    }
    _rowHad = _rowHad || (_row?.value ?? false);
    if (_wait != null || was is FloatingMediaState$Dismissing) return;
    if (_row?.value ?? false) {
      if (was.item != null) {
        _state.value = const FloatingMediaState.absent(
          last: FloatingMediaEnd.toRow,
        );
      }
      return;
    }
    _state.value = switch (_hiddenBy) {
      final by? => FloatingMediaState.hidden(item, by: by),
      null => FloatingMediaState.shown(
        item,
        isOn: _player.voice.state.value.isOn,
      ),
    };
  }

  FloatingMediaHiddenBy? get _hiddenBy {
    final slot = _player.voice;
    if (_isSuppressed) return FloatingMediaHiddenBy.host;
    if (policy.hidesWhileRecording && (_recording?.value ?? false)) {
      return FloatingMediaHiddenBy.recording;
    }
    final hasPicture =
        !policy.waitsForPicture ||
        (slot.picture.value?.firstFrameRendered ?? false);
    return slot.state.value is PlaybackSlotState$Failed || !hasPicture
        ? FloatingMediaHiddenBy.noPicture
        : null;
  }

  @override
  FloatingMediaState get value => _state.value;

  @override
  void addListener(VoidCallback listener) => _state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _state.removeListener(listener);

  /// Hears that [progress] was moved rather than went on: also of an item that
  /// stands, by whoever moved it.
  void addMoveListener(VoidCallback listener) => _moveListeners.add(listener);

  /// Stops telling [listener].
  void removeMoveListener(VoidCallback listener) =>
      _moveListeners.remove(listener);

  /// The player's picture of the item.
  ValueListenable<PlayerState?> get picture => _player.voice.picture;

  /// How much of the item has played, 0 to 1; null while its length is not
  /// known. It moves every frame: read it while painting.
  double? get progress {
    final length = switch (_player.voice.state.value) {
      PlaybackSlotState$Holding(:final duration, :final item) =>
        duration ?? item.duration,
      _ => null,
    };
    if (length == null || length <= Duration.zero) return null;
    final at = _player.voice.position.inMicroseconds / length.inMicroseconds;
    return at.clamp(0, 1).toDouble();
  }

  /// Where the item's row has its picture, or had it as the float came in for
  /// it, in the window's coordinates; null when no row had it since the item
  /// started. For a picture that flies between the two.
  Rect? get rowRect {
    if (_item case final item? when _rowHad) {
      if (_itemOf(item) case final id?) return _rows.rectOf(id);
    }
    return null;
  }

  /// Hides the float for a while; its item plays on.
  bool get isSuppressed => _isSuppressed;
  bool _isSuppressed = false;
  set isSuppressed(bool value) {
    _isSuppressed = value;
    _look();
  }

  /// Pauses the item, or plays it.
  void toggle() {
    if (_isDisposed) return;
    if (_state.value case FloatingMediaState$Shown(:final isOn)) {
      isOn ? _player.voice.pause() : _player.voice.play();
    }
  }

  /// Asks to show the item's message; for a double tap, whose first tap has
  /// toggled the item already: it is toggled back.
  void reveal() {
    if (_isDisposed || !policy.reveals) return;
    if (_state.value case FloatingMediaState$Shown(:final item)) {
      toggle();
      _revealListeners.tell((listener) => listener(item));
    }
  }

  /// Hears the items whose message is to be shown.
  void addRevealListener(ValueChanged<PlaybackItem> listener) =>
      _revealListeners.add(listener);

  /// Stops telling [listener].
  void removeRevealListener(ValueChanged<PlaybackItem> listener) =>
      _revealListeners.remove(listener);

  /// What becomes of the float the user let go of at [box] with the finger's
  /// [velocity]: it rests, and the place is kept, or it is thrown out. Null
  /// when it does not show any more.
  FloatingMediaLetGo? letGo(
    Rect box,
    Offset velocity,
    FloatingMediaLayout layout,
  ) {
    if (_isDisposed || _state.value is! FloatingMediaState$Shown) return null;
    final goes = policy.release.letGo(box, velocity, layout, policy.rest);
    switch (goes) {
      case FloatingMediaLetGo$Rests(:final place):
        _last = place;
        _kept[_keyOf(layout)] = place;
        if (policy.keep != FloatingMediaKeep.whileRunning) {
          places?.keepPlace(_keyOf(layout), place);
        }
      case FloatingMediaLetGo$Goes(:final edge):
        dismiss(edge);
    }
    return goes;
  }

  /// Sends it out of the window past [edge], as if thrown. The skin calls
  /// [dismissed] once it is out.
  void dismiss([AxisDirection edge = AxisDirection.right]) {
    if (_isDisposed) return;
    if (_state.value case FloatingMediaState$Shown(:final item)) {
      _thrown = _player.voice.queue.value;
      _state.value = FloatingMediaState.dismissing(item, edge: edge);
      if (policy.stops == FloatingMediaStop.atOnce) _player.voice.pause();
    }
  }

  /// Hears that the float that was thrown out has left the window; its item
  /// ends, unless the user has started another since.
  void dismissed() {
    if (_isDisposed || _state.value is! FloatingMediaState$Dismissing) return;
    _state.value = const FloatingMediaState.absent(
      last: FloatingMediaEnd.thrownOut,
    );
    if (identical(_player.voice.queue.value, _thrown)) {
      _player.voice.close();
    } else if (_item != null) {
      _waitForRow();
    }
    _thrown = null;
  }

  /// Where the float rests in [layout].
  Rect rectIn(FloatingMediaLayout layout) {
    final box = policy.size.boxIn(layout.size);
    final key = _keyOf(layout);
    final place =
        _kept[key] ??
        (policy.keep == FloatingMediaKeep.whileRunning
            ? null
            : places?.placeOf(key)) ??
        _last ??
        policy.rest.firstPlace(box, layout);
    return policy.rest.rectOf(place, box, layout);
  }

  FloatingMediaPlaceKey _keyOf(FloatingMediaLayout layout) => (
    slot: slot,
    window: policy.keep == FloatingMediaKeep.perWindowSize ? layout.size : null,
  );

  /// The window the float is in; null without one.
  ///
  /// It is the one the user was in last, also while none of them is active.
  /// When that one goes, the float is in the one they were in before.
  ValueListenable<Object?> get window => _window;

  /// A window that can show the float is there.
  void attach(Object window) {
    if (_isDisposed || _windows.contains(window)) return;
    _windows.insert(0, window);
    _window.value = _windows.last;
  }

  /// The user went to [window].
  void activate(Object window) {
    if (_isDisposed || !_windows.remove(window)) return;
    _windows.add(window);
    _window.value = window;
  }

  /// [window] is gone, and a float it was throwing out with it.
  void detach(Object window) {
    if (_isDisposed) return;
    final had = _window.value == window;
    _windows.remove(window);
    if (had) dismissed();
    _window.value = _windows.lastOrNull;
  }

  /// Ends it, and the item of a float that was thrown out. Every call after
  /// is a no-op.
  void dispose() {
    if (_isDisposed) return;
    _player.voice.state.removeListener(_slotChanged);
    _player.voice.picture.removeListener(_look);
    _recording?.removeListener(_look);
    _row?.removeListener(_look);
    if (_state.value is FloatingMediaState$Dismissing &&
        identical(_player.voice.queue.value, _thrown)) {
      _player.voice.close();
    }
    _isDisposed = true;
    _wait = null;
    _revealListeners.close();
    _moveListeners.close();
    _state.dispose();
    _window.dispose();
  }
}
