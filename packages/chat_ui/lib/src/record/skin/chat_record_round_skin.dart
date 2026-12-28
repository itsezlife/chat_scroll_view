import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_flight.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_round_frames.dart';
import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the picture of a round video runs on: it turns the states of a
/// `ChatRecordController` into one [RecordRoundMoment] a frame.
///
/// It stands beside a [ChatRecordSkin] and has its look and its speed. The
/// widget `ChatRecordRound` draws it; a host with parts of its own builds them
/// on [frame].
///
/// It outlives the control: the picture stays for the preview of the take,
/// and a sent one stays until it has flown into its row.
///
/// ```dart
/// final round = ChatRecordRoundSkin(skin: skin, vsync: this);
/// // Around the picture of a row:
/// ChatRecordLanding(flyer: round, itemId: item.id, child: picture);
/// ```
final class ChatRecordRoundSkin extends ChangeNotifier implements RecordFlyer {
  /// The picture beside [skin].
  ///
  /// [onScreenLight] is told when the screen becomes the light of the front
  /// camera and when it is none any more: the host raises the screen's
  /// brightness for that time and puts it back.
  ChatRecordRoundSkin({
    required this.skin,
    required TickerProvider vsync,
    ValueChanged<bool>? onScreenLight,
  }) : _onScreenLight = onScreenLight,
       _style = skin.style,
       _speed = skin.speed {
    _ticker = vsync.createTicker(_onTick);
    skin.addListener(_onSkin);
    record.addListener(_onState);
    _onState();
  }

  /// The control it belongs to; the host's, not disposed here.
  final ChatRecordSkin skin;

  /// The control's states.
  ChatRecordController get record => skin.record;

  final ValueChanged<bool>? _onScreenLight;
  late final Ticker _ticker;
  ChatRecordStyle _style;
  ChromeMotionSpeed _speed;

  /// The look and the motion of the picture.
  RecordRoundSpec get spec => _style.round;

  // --- What is drawn ---------------------------------------------------------

  /// The picture now.
  RecordRoundMoment get moment => _moment;
  RecordRoundMoment _moment = RecordRoundMoment.none;

  /// Where every part of it is.
  RecordRoundFrame get frame => RecordRoundFrame.at(_moment, spec, _place);

  /// Where it rests.
  RecordRoundPlace get place => _place;
  RecordRoundPlace _place = const RecordRoundPlace(
    box: Size.zero,
    covered: 0,
    picture: Rect.zero,
  );

  /// What the camera or the take shows; null while neither does.
  RecordPicture? get picture => _picture;
  RecordPicture? _picture;

  /// Whether the cover is the last picture itself, blurred; without one it is
  /// a placeholder.
  bool get coversPicture => _coversPicture;
  bool _coversPicture = false;

  /// The take in the preview; null while there is none.
  RecordedTake? get take => switch (record.value.phase) {
    RecordPhase$Preview(:final take) when take.kind == RecordKind.round => take,
    _ => null,
  };

  /// The first picture of the take, encoded: what the circle shows where its
  /// player has none, as when it is gone with the sending. Null while it is
  /// recorded, or where the recorder kept none.
  Uint8List? get cover => _takeCover;
  Uint8List? _takeCover;

  /// How that take may be cut; null where the session cuts no round video.
  RecordTrimRules? get trimRules => switch (record.value.phase) {
    RecordPhase$Preview(:final trimRules) => trimRules,
    _ => null,
  };

  /// Whether the take in the preview was recorded just now, and not kept from
  /// before.
  bool get wasRecorded => _wasRecorded;
  bool _wasRecorded = false;

  /// The picture waits for its row whether [startFlight] was asked or not.
  @override
  ValueListenable<RecordFlight> get flight => _flight;
  final ValueNotifier<RecordFlight> _flight = ValueNotifier(RecordFlight.none);

  /// Whether anything moves, so that a frame is asked for.
  bool get isMoving => _ticker.isActive;

  // --- Places ----------------------------------------------------------------

  Offset? Function()? _origin;

  /// The stage tells where it is, in the window; null takes it back.
  // Nobody reads it back: a setter would hide that it is a source.
  // ignore: use_setters_to_change_properties
  void placeStage(Offset? Function()? origin) => _origin = origin;

  /// The stage is [box] large and its lowest [covered] is the composer's. It
  /// is told while the stage is laid out, so nobody hears of it.
  void layOut(Size box, {double covered = 0}) {
    if (_$disposed) return;
    _box = box;
    _covered = covered;
    _place = RecordRoundPlace.of(spec, box, covered: covered);
  }

  Size _box = Size.zero;
  double _covered = 0;

  @override
  Rect? startFlight() {
    if (_$disposed ||
        spec.motion.flight == null ||
        _speed.isInstant ||
        !_moment.isShown ||
        _moment.leaving == RecordLeaving.cancelled ||
        _landingAt != null) {
      return null;
    }
    return frame.picture.shift(_origin?.call() ?? Offset.zero);
  }

  @override
  void land(Rect? Function() target, {bool flies = true, Color? color}) {
    if (_$disposed ||
        _flight.value != RecordFlight.waiting ||
        !_row.take(target)) {
      return;
    }
    if (flies) {
      _landingAt = _now;
    } else {
      _row.clear();
      _flies = false;
      _leftAt = _now;
    }
    _refresh();
  }

  /// The row's own picture comes over the flying one, and hides it as it
  /// fades off the row.
  @override
  ({Rect rect, double shown})? get arriving {
    if (_$disposed || _moment.landingFor == null || !_flies) return null;
    final RecordRoundFrame(:picture, :arrival) = frame;
    return (
      rect: picture.shift(_origin?.call() ?? Offset.zero),
      shown: arrival,
    );
  }

  final RecordRowTarget _row = RecordRowTarget();
  bool _flies = true;

  // --- The camera ------------------------------------------------------------

  /// What the camera can do now, and what it does. It stays as it was while
  /// the picture leaves.
  RecordCamera get camera => _camera;
  RecordCamera _camera = const RecordCamera();

  /// Whether the picture has buttons: the recording is not over, and there is
  /// a camera that can be told something. They are there while the camera
  /// opens where it is known by then, and do nothing until it records.
  bool get hasCamera =>
      spec.camera != null &&
      !_moment.isFinished &&
      (camera.canSwitch || camera.hasFlash);

  /// Whether a tap changes the camera now: not while it changes already, and
  /// not before it records.
  bool get canSwitchCamera =>
      !_$disposed &&
      camera.canSwitch &&
      !camera.isSwitching &&
      !_turns &&
      _seenAt != null &&
      _isLive &&
      record.value.isRecording;

  bool get _turns => switch ((spec.motion.flip, _flippedAt)) {
    (final flip?, final at?) => _since(at) < flip.duration,
    _ => false,
  };

  bool get _isLive =>
      _moment.isShown && _moment.leaving == null && !_moment.isFinished;

  /// The button that changes the camera was tapped. A burst of taps changes it
  /// once.
  void switchCamera() {
    if (canSwitchCamera) record.switchCamera();
  }

  /// Whether two fingers bring the camera nearer now: not while it changes,
  /// and only while it records.
  bool get canZoom =>
      !_$disposed &&
      camera.canZoom &&
      !camera.isSwitching &&
      _isLive &&
      record.value.isRecording;

  /// Two fingers are [scale] times as far apart as they came down.
  void zoom(double scale) {
    if (canZoom) record.zoom(scale);
  }

  /// They let go; also told where the camera changed or paused under them, so
  /// that the next two count.
  void endZoom() {
    if (!_$disposed) record.endZoom();
  }

  /// The button of the light was tapped. A burst of taps turns it once: another
  /// counts when the light had its time to come or go.
  void toggleFlash() {
    if (_$disposed ||
        _flashes ||
        !camera.hasFlash ||
        camera.isSwitching ||
        !_isLive ||
        !record.value.isRecording) {
      return;
    }
    _flashedAt = _now;
    record.setFlash(on: !camera.isFlashOn);
    _refresh();
  }

  Duration? _flashedAt;

  bool get _flashes => switch (_flashedAt) {
    final at? => _since(at) < _lightMotion.duration,
    null => false,
  };

  /// Follows the camera as the session tells it, whoever changed it.
  void _follow(RecordCamera? camera) {
    if (camera == null || camera == _camera) return;
    final changes = camera.isSwitching && !_camera.isSwitching;
    _camera = camera;
    if (changes) {
      _flippedAt = _now;
      _cover();
    }
    final lights = camera.lightsScreen && camera.isFlashOn;
    if (lights != _lights) {
      _lightFrom = _light;
      _lightAt = _now;
      _lights = lights;
    }
  }

  /// Whether the screen is the light of the camera now.
  bool get isScreenLight => _toldLight;
  bool _toldLight = false;

  void _tellLight() {
    final lights = !_$disposed && _lights && _isLive;
    if (lights == _toldLight) return;
    _toldLight = lights;
    _onScreenLight?.call(lights);
  }

  bool _lights = false;
  double _lightFrom = 0;
  Duration _lightAt = Duration.zero;

  MotionSpec get _lightMotion =>
      camera.isFlashOn ? spec.motion.lightOn : spec.motion.lightOff;

  double get _light {
    final to = _lights ? 1.0 : 0.0;
    final t = RecordMoment.progressOf(_lightMotion, _since(_lightAt));
    return _lightFrom + (to - _lightFrom) * t;
  }

  // --- The take ----------------------------------------------------------------

  /// The take in the preview is thrown away, by the control's rules: they may
  /// ask first. A burst of taps does it once.
  void discard() {
    if (!_$disposed && take != null) record.tap(RecordButton.cancel);
  }

  // --- Time ------------------------------------------------------------------

  // The picture's own time, which a speed scales and a still one stops.
  Duration _now = Duration.zero;
  Duration _ticked = Duration.zero;

  Duration? _shownAt;
  Duration? _seenAt;
  Duration? _flippedAt;
  Duration? _leftAt;
  Duration? _waitsAt;
  Duration? _landingAt;
  RecordLeaving? _leaving;
  Duration _elapsed = Duration.zero;
  Duration? _longest;
  bool _isFinished = false;
  bool _$disposed = false;

  static const Duration _farAhead = Duration(hours: 1);

  Duration _since(Duration at) => _speed.isInstant ? _farAhead : _now - at;

  Duration? _sinceOr(Duration? at) => at == null ? null : _since(at);

  void _onTick(Duration elapsed) {
    final passed = elapsed - _ticked;
    _ticked = elapsed;
    const second = Duration(seconds: 1);
    _now += _speed.isInstant
        ? passed
        : passed *
              (second.inMicroseconds / _speed.scale(second).inMicroseconds);
    _refresh();
  }

  void _refresh() {
    _moment = switch (_shownAt) {
      null => RecordRoundMoment.none,
      final shownAt => RecordRoundMoment(
        age: _since(shownAt),
        elapsed: _elapsed,
        longest: _longest,
        seenFor: _sinceOr(_seenAt),
        flippedFor: _sinceOr(_flippedAt),
        clock: _speed.isInstant ? spec.motion.sheen : _now - shownAt,
        light: _light,
        isFinished: _isFinished,
        leaving: _leaving,
        leftFor: _sinceOr(_leftAt) ?? Duration.zero,
        waitedFor: _sinceOr(_waitsAt) ?? Duration.zero,
        landingFor: _sinceOr(_landingAt),
        target: _row.rect?.shift(-(_origin?.call() ?? Offset.zero)),
        flies: _flies,
        isMirrored: record.isMirrored,
      ),
    };
    if (_leaving != null && (_speed.isInstant || frame.isOver)) _end();
    _tellFlight();
    _tellLight();
    _run();
    notifyListeners();
  }

  void _tellFlight() {
    final fly = spec.motion.flight;
    _flight.value = switch (_moment.landingFor) {
      _ when _moment.leaving != RecordLeaving.sent || fly == null || !_flies =>
        RecordFlight.none,
      null => RecordFlight.waiting,
      final landing when landing < fly.duration => RecordFlight.flying,
      _ => RecordFlight.landed,
    };
  }

  void _end() {
    _shownAt = null;
    _reset();
    _picture = null;
    _moment = RecordRoundMoment.none;
  }

  void _reset() {
    _seenAt = null;
    _flippedAt = null;
    _flashedAt = null;
    _camera = const RecordCamera();
    _lights = false;
    _lightFrom = 0;
    _leftAt = null;
    _waitsAt = null;
    _landingAt = null;
    _leaving = null;
    _row.clear();
    _flies = true;
    _isFinished = false;
    _wasRecorded = false;
    _coversPicture = false;
    _takeCover = null;
    _elapsed = Duration.zero;
  }

  bool get _moves {
    final shownAt = _shownAt;
    if (shownAt == null || _speed.isInstant) return false;
    if (_leaving != null) return true;
    final motion = spec.motion;
    final age = _since(shownAt);
    if (age < motion.enter.duration ||
        (spec.isVeiled && age < motion.veil.duration)) {
      return true;
    }
    final seen = _sinceOr(_seenAt);
    return switch (seen) {
          null =>
            spec.sheenWidth > 0 && _elapsed == Duration.zero && !_isFinished,
          final seen => seen < motion.uncover.duration,
        } ||
        _turns ||
        _flashes ||
        ((_lights ? 1.0 : 0.0) != _light);
  }

  void _run() {
    final moves = _moves;
    if (moves && !_ticker.isActive) {
      _ticked = Duration.zero;
      _ticker.start();
    } else if (!moves && _ticker.isActive) {
      _ticker.stop();
    }
  }

  // --- States ----------------------------------------------------------------

  void _onSkin() {
    if (_$disposed || (skin.style == _style && skin.speed == _speed)) return;
    _style = skin.style;
    _speed = skin.speed;
    _place = RecordRoundPlace.of(spec, _box, covered: _covered);
    _refresh();
  }

  void _onState() {
    if (_$disposed) return;
    final phase = record.value.phase;
    if (phase.kind != RecordKind.round && phase is! RecordPhase$Idle) {
      return _leave(RecordLeaving.cancelled);
    }
    switch (phase) {
      case RecordPhase$Starting():
        if (spec.comesAtStart && record.value.showsStart) {
          _show();
          _follow(record.value.camera);
        }
      case RecordPhase$RecordingHeld(:final recording) ||
          RecordPhase$RecordingLocked(:final recording) ||
          RecordPhase$Paused(:final recording):
        _show();
        _wasRecorded = true;
        _elapsed = recording.elapsed;
        _follow(record.value.camera);
        _see(recording.picture);
      case RecordPhase$Preview(:final take, :final picture):
        _show();
        _isFinished = true;
        _elapsed = take.duration;
        _takeCover = take.cover;
        _see(picture);
      case RecordPhase$Finishing():
        return _leave(RecordLeaving.sent);
      case RecordPhase$Idle():
        // One that was handed over is on its way; its row is waited for.
        if (_leaving == RecordLeaving.sent) {
          _waitsAt ??= _now;
        } else {
          return _leave(RecordLeaving.cancelled);
        }
      case RecordPhase$Refused():
        if (_leaving == RecordLeaving.sent) _leaving = null;
        return _leave(RecordLeaving.cancelled);
      case RecordPhase$DictatingHeld() ||
          RecordPhase$DictatingLocked() ||
          RecordPhase$DictationPaused():
        break;
    }
    _refresh();
  }

  void _show() {
    if (_shownAt != null && _leaving == null) return;
    // One that comes back untaken is where it was.
    final comesBack =
        _leaving == RecordLeaving.sent &&
        _landingAt == null &&
        record.value.phase is RecordPhase$Preview;
    final wasRecorded = _wasRecorded;
    _reset();
    if (comesBack) {
      _wasRecorded = wasRecorded;
      return;
    }
    _shownAt = _now;
    _picture = null;
    _longest = record.longestOf(RecordKind.round);
  }

  void _see(RecordPicture? picture) {
    if (_picture != null && picture == null) _cover();
    _picture = picture;
    _look();
  }

  /// Covers what is seen: with itself where there is something.
  void _cover() {
    if (_seenAt == null) return;
    _seenAt = null;
    _coversPicture = _picture != null;
  }

  /// Uncovers a picture that moves.
  void _look() {
    final picture = _picture;
    if (picture == null) {
      _coversPicture = false;
    } else if (picture.isStill && !_isFinished) {
      _cover();
      // One that comes still is its own cover.
      _coversPicture = true;
    } else if (!camera.isSwitching || _isFinished) {
      _seenAt ??= _now;
    }
  }

  void _leave(RecordLeaving how) {
    if (_shownAt == null || _leaving != null) return;
    _leaving = how;
    _leftAt = _now;
    _refresh();
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _tellLight();
    skin.removeListener(_onSkin);
    record.removeListener(_onState);
    _ticker.dispose();
    _flight.dispose();
    super.dispose();
  }
}
