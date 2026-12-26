import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:chat_ui/src/record/chat_record_state.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_dust.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_wave.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the stock skin of a chat's record control runs on: it turns the
/// states of a [ChatRecordController] into one [RecordMoment] a frame, and
/// keeps the control on screen while it leaves.
///
/// One per [ChatRecordController], made beside it. The widgets
/// `ChatRecordRow`, `ChatRecordButton` and `ChatRecordLeading` draw it; a host
/// with parts of its own builds them on [moment], or leaves this out and
/// draws the controller's states itself.
///
/// ```dart
/// final skin = ChatRecordSkin(record: record, vsync: this);
/// // The composer: its panel is the record row while
/// // skin.panel.value == ChatRecordPanel.recording.
/// ```
final class ChatRecordSkin extends ChangeNotifier {
  /// A skin of [record] in [style], [ChatRecordStyle.android] by default.
  /// The same [random] gives the same waves and grains.
  ///
  /// [hintsShown] tells how often a hint was shown before, for the ones that
  /// are shown a few times only, and [onHintShown] hears of each: the host
  /// keeps the count. Without them every skin counts for itself.
  ChatRecordSkin({
    required this.record,
    required TickerProvider vsync,
    ChatRecordStyle style = ChatRecordStyle.android,
    math.Random? random,
    int Function(RecordHint hint)? hintsShown,
    ValueChanged<RecordHint>? onHintShown,
  }) : _hintsShown = hintsShown,
       _onHintShown = onHintShown,
       _style = style,
       _random = random ?? math.Random() {
    _ticker = vsync.createTicker(_onTick);
    _makeWaves();
    record
      ..addListener(_onState)
      ..addRequestListener(_onRequest);
    _onState();
  }

  /// The control that is drawn; the host's, not disposed here.
  final ChatRecordController record;

  final math.Random _random;
  late final Ticker _ticker;

  // --- Look ------------------------------------------------------------------

  /// The look and the motion.
  ChatRecordStyle get style => _style;
  ChatRecordStyle _style;
  set style(ChatRecordStyle value) {
    if (_$disposed || value == _style) return;
    final waves = _style.waves;
    _style = value;
    if (!listEquals(waves, value.waves)) _makeWaves();
    _circleLevel = _easeOf(value);
    _layOut();
    notifyListeners();
  }

  /// How fast it all moves; an instant one has no motion at all, the waves
  /// and the grains included. The stock widgets set it from the motion scope.
  ChromeMotionSpeed get speed => _speed;
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;
  set speed(ChromeMotionSpeed value) {
    if (_$disposed || value == _speed) return;
    _speed = value;
    _run();
  }

  void _makeWaves() => _waves = List.unmodifiable([
    for (final spec in _style.waves) RecordWave(spec, random: _random),
  ]);

  static RecordLevelEase _easeOf(ChatRecordStyle style) => RecordLevelEase(
    rise: style.circle.levelRise,
    fall: style.circle.levelRise,
  );

  // --- What is drawn ---------------------------------------------------------

  /// The control now.
  RecordMoment get moment => _moment;
  RecordMoment _moment = RecordMoment.none;

  /// The waves around the button, back to front.
  List<RecordWave> get waves => _waves;
  List<RecordWave> _waves = const [];

  /// The grains of a cancelled button, null when there are none.
  RecordDust? get dust => _dust;
  RecordDust? _dust;

  /// The circle as it was when the button was cancelled.
  RecordCircleFrame? get cancelledCircle => _cancelledCircle;
  RecordCircleFrame? _cancelledCircle;

  /// The radius of the dot as the recording was cancelled.
  double get cancelledDot => _cancelledDot;
  double _cancelledDot = 0;

  /// When the bin of a cancelled recording shuts.
  RecordBinTimes get binTimes => _dust?.times ?? const RecordBinTimes();

  /// Where the dot is from the middle of the button, in the row's direction;
  /// null while the row is not laid out.
  Offset? get dotPlace => _dotPlace;
  Offset? _dotPlace;

  /// How long it is recorded, as text.
  String get time => _style.row.timeFormat.format(_elapsed);

  /// How long it is recorded.
  Duration get elapsed => _elapsed;
  Duration _elapsed = Duration.zero;

  /// The text [time] was before it last changed in more than its last digit,
  /// and how far it has rolled to the new one.
  ({String from, double progress}) get timeRoll => (
    from: _rollFrom,
    progress: _style.row.timeRoll == 0 || _speed.isInstant
        ? 1
        : RecordMoment.shareOf(_style.motion.timeRoll, _now - _rolledAt),
  );
  String _rollFrom = '';
  Duration _rolledAt = Duration.zero;

  /// What the composer's panel slot has: the controller's panel, and the
  /// recording's while it leaves.
  ValueListenable<ChatRecordPanel> get panel => _panel;
  final ValueNotifier<ChatRecordPanel> _panel = ValueNotifier(
    ChatRecordPanel.none,
  );

  // --- The hint --------------------------------------------------------------

  final int Function(RecordHint hint)? _hintsShown;
  final ValueChanged<RecordHint>? _onHintShown;
  final Map<RecordHint, int> _hintCounts = {};
  Timer? _hintTimer;

  /// The hint over the button that tells what holding and tapping it does;
  /// null while there is none.
  ValueListenable<RecordHint?> get kindHint => _kindHint;
  final ValueNotifier<RecordHint?> _kindHint = ValueNotifier(null);

  /// Takes the hint away: something was touched, or recorded.
  void hideHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    if (!_$disposed) _kindHint.value = null;
  }

  void _onRequest(RecordIntent intent) {
    if (_$disposed || intent is! RecordIntent$ShowHint) return;
    final hint = intent.hint;
    // The others are not about the button.
    if (hint != RecordHint.hold && hint != RecordHint.kind) return;
    final before = _hintsShown?.call(hint) ?? _hintCounts[hint] ?? 0;
    if (!record.skinPolicy.shows(hint, shown: before)) return;
    _hintCounts[hint] = before + 1;
    _onHintShown?.call(hint);
    _kindHint.value = hint;
    _hintTimer?.cancel();
    _hintTimer = Timer(_style.hint.shows, hideHint);
  }

  // --- Places ----------------------------------------------------------------

  Rect? Function()? _buttonRect;
  Rect? Function()? _rowRect;
  RecordWidthClass _width = RecordWidthClass.narrow;

  /// The button tells where it is, in the window; null takes it back.
  // One of a pair with the row's; a setter would hide that it is a source.
  // ignore: use_setters_to_change_properties
  void placeButton(Rect? Function()? rect) => _buttonRect = rect;

  /// The row tells where it is, in the window; null takes it back.
  // See [placeButton].
  // ignore: use_setters_to_change_properties
  void placeRow(Rect? Function()? rect) => _rowRect = rect;

  /// How wide the window is, for the gesture's rules.
  RecordWidthClass get width => _width;
  set width(RecordWidthClass value) {
    if (value == _width) return;
    _width = value;
    _layOut();
  }

  /// Reads the places again and tells the controller; the stock widgets call
  /// it after a layout.
  void layOut() {
    if (!_$disposed) _layOut();
  }

  void _layOut() {
    final button = _buttonRect?.call();
    final row = _rowRect?.call();
    final isMirrored = record.isMirrored;
    if (button != null && row != null) {
      _rowWidth = isMirrored
          ? row.right - button.left
          : button.right - row.left;
      final spec = _style.row;
      final start = isMirrored
          ? button.center.dx - row.right
          : row.left - button.center.dx;
      _dotPlace = Offset(
        start + spec.dotCentre,
        row.center.dy - button.center.dy,
      );
    }
    record.layout = ChatRecordLayout(
      rowWidth: _rowWidth,
      lockHeight: _style.lock?.travel ?? 0,
      width: _width,
    );
  }

  double _rowWidth = double.infinity;

  // --- Taps ------------------------------------------------------------------

  /// The cancel action was tapped. Nothing happens unless a locked recording
  /// is there, so a burst of taps cancels once.
  void cancel() {
    if (_mayTap) record.tap(RecordButton.cancel);
  }

  /// The pause was tapped: it pauses, or goes on with a paused recording.
  void pause() {
    if (_mayTap) record.tap(RecordButton.pause);
  }

  bool get _mayTap =>
      !_$disposed && _moment.isLocked && _moment.leaving == null;

  // --- Time ------------------------------------------------------------------

  // The skin's own time, which a speed scales and an idle control stops.
  Duration _now = Duration.zero;
  Duration _ticked = Duration.zero;

  Duration? _shownAt;
  Duration? _lockedAt;
  Duration? _leftAt;
  RecordLeaving? _leaving;
  double _cancelProgress = 0;
  double _liftProgress = 0;
  double _lockShown = 0;
  bool _wantsLock = true;
  double _level = 0;
  RecordKind _kind = RecordKind.voice;
  bool _isPaused = false;
  double _paused = 0;
  bool _isOutside = false;
  late RecordLevelEase _circleLevel = _easeOf(_style);

  // How fast the slide goes, for a button that is thrown.
  double _slideSpeed = 0;
  double _slideAt = 0;
  Duration _slideTime = Duration.zero;

  bool _$disposed = false;

  void _onTick(Duration elapsed) {
    final passed = elapsed - _ticked;
    _ticked = elapsed;
    advance(passed);
  }

  /// Moves everything [passed] on. The ticker does it; a test may.
  @visibleForTesting
  void advance(Duration passed) {
    if (_$disposed || passed < Duration.zero) return;
    // How much of the skin's time passes in a real second.
    const second = Duration(seconds: 1);
    final scaled = _speed.isInstant
        ? passed
        : passed *
              (second.inMicroseconds / _speed.scale(second).inMicroseconds);
    _now += scaled;
    // After a long gap the waves and the lock go on by a step, not by a jump.
    final seconds = math.min(scaled.inMicroseconds / 1e6, 0.05);
    final motion = _style.motion;

    if (_style.lock case final lock?) {
      final slide = 1 - _cancelProgress;
      if (_lockedAt == null) {
        if (slide < lock.hideBelow) {
          _wantsLock = false;
        } else if (slide > lock.showAbove) {
          _wantsLock = true;
        }
      } else {
        _wantsLock = true;
      }
      final step = motion.lockHide <= Duration.zero || _speed.isInstant
          ? 1.0
          : seconds * 1e6 / motion.lockHide.inMicroseconds;
      _lockShown = (_lockShown + (_wantsLock ? step : -step)).clamp(0.0, 1.0);
    }

    final swap = motion.iconSwap.duration;
    final pauseStep = swap <= Duration.zero || _speed.isInstant
        ? 1.0
        : seconds * 1e6 / swap.inMicroseconds;
    _paused = (_paused + (_isPaused ? pauseStep : -pauseStep)).clamp(0.0, 1.0);

    final level = _leaving == null && !_isPaused && !_speed.isInstant
        ? _level
        : 0.0;
    _circleLevel.advance(seconds * 1000, level);
    for (final wave in _waves) {
      wave.advance(seconds, level);
    }
    _settle();
    _refresh();
  }

  /// Ends a leave that is over.
  void _settle() {
    final leftAt = _leftAt;
    if (leftAt == null) return;
    final leftFor = _speed.isInstant ? _farAhead : _now - leftAt;
    final (:row, :all) = _leaveTimes();
    _panel.value = leftFor >= row ? _ownPanel : ChatRecordPanel.recording;
    if (leftFor < all) return;
    _shownAt = null;
    _lockedAt = null;
    _leftAt = null;
    _leaving = null;
    _dust = null;
    _cancelledCircle = null;
    _level = 0;
    _circleLevel.reset();
  }

  /// What the controller has in the slot, without a recording that only
  /// finishes: it has left already.
  ChatRecordPanel get _ownPanel => switch (record.value.panel) {
    ChatRecordPanel.recording => ChatRecordPanel.none,
    final panel => panel,
  };

  ({Duration row, Duration all}) _leaveTimes() {
    final motion = _style.motion;
    Duration last(List<Duration> ends) => ends.reduce((a, b) => a > b ? a : b);
    final row = motion.rowLeave.duration;
    switch (_leaving) {
      case RecordLeaving.sent:
        return (
          row: row,
          all: last([
            row,
            motion.leave,
            motion.buttonBackDelay + motion.buttonBack.duration,
            motion.fieldBackDelay + motion.fieldBack.duration,
          ]),
        );
      case RecordLeaving.cancelled:
        final hasBin = motion.cancel != RecordCancelForm.shrink;
        final free = hasBin ? binTimes.freesRow : row;
        return (
          row: free,
          all: last([
            free + motion.fieldAfterCancel.duration,
            motion.cancelLeave.duration,
            motion.cancelBackDelay + motion.cancelBack.duration,
            if (hasBin) binTimes.endsWith(motion),
          ]),
        );
      case RecordLeaving.kept || null:
        return (row: Duration.zero, all: motion.cancelLeave.duration);
    }
  }

  static const Duration _farAhead = Duration(hours: 1);

  Duration _since(Duration at) => _speed.isInstant ? _farAhead : _now - at;

  void _refresh() {
    _moment = switch (_shownAt) {
      null => RecordMoment.none,
      final shownAt => RecordMoment(
        kind: _kind,
        age: _since(shownAt),
        lockedFor: switch (_lockedAt) {
          null => null,
          final lockedAt => _since(lockedAt),
        },
        cancel: _cancelProgress,
        lift: _liftProgress,
        lockShown: RecordMoment.smooth(0, 1, _lockShown),
        level: _circleLevel.value,
        isOutside: _isOutside,
        paused: _paused,
        rowWidth: _rowWidth,
        clock: _speed.isInstant ? _style.motion.sway ~/ 4 : _now,
        leaving: _leaving,
        leftFor: switch (_leftAt) {
          null => Duration.zero,
          final leftAt => _since(leftAt),
        },
      ),
    };
    _run();
    notifyListeners();
  }

  void _run() {
    // Without motion only the states change anything.
    final moves = _shownAt != null && !_speed.isInstant;
    if (moves && !_ticker.isActive) {
      _ticked = Duration.zero;
      _ticker.start();
    } else if (!moves && _ticker.isActive) {
      _ticker.stop();
    }
  }

  // --- States ----------------------------------------------------------------

  void _onState() {
    if (_$disposed) return;
    final state = record.value;
    if (state.isPressed || state.phase is! RecordPhase$Idle) hideHint();
    switch (state.phase) {
      case RecordPhase$RecordingHeld(:final recording):
        _show(state, recording, isLocked: false);
      case RecordPhase$RecordingLocked(:final recording):
        _show(state, recording, isLocked: true);
      case RecordPhase$Paused(:final recording):
        _show(state, recording, isLocked: true, isPaused: true);
      case RecordPhase$Finishing():
        _leave(RecordLeaving.sent);
      case RecordPhase$Preview() ||
          RecordPhase$DictatingHeld() ||
          RecordPhase$DictatingLocked() ||
          RecordPhase$DictationPaused():
        _leave(RecordLeaving.kept);
      case RecordPhase$Idle():
        _leave(RecordLeaving.cancelled);
      case RecordPhase$Starting() || RecordPhase$Refused():
        // A start may be refused: nothing flashes before it is one.
        break;
    }
    if (_shownAt == null) _panel.value = _ownPanel;
    if (_speed.isInstant) _settle();
    _refresh();
  }

  void _show(
    ChatRecordState state,
    LiveRecording recording, {
    required bool isLocked,
    bool isPaused = false,
  }) {
    if (_shownAt == null || _leaving != null) {
      _shownAt = _now;
      _lockedAt = null;
      _leftAt = null;
      _leaving = null;
      _dust = null;
      _cancelledCircle = null;
      _cancelProgress = 0;
      _liftProgress = 0;
      _lockShown = _style.lock == null ? 0 : 1;
      _wantsLock = true;
      _circleLevel.reset();
      _slideSpeed = 0;
      _slideAt = 0;
      _paused = 0;
      _elapsed = recording.elapsed;
      _rollFrom = time;
      _rolledAt = _now - const Duration(seconds: 1);
      _layOut();
    }
    if (isLocked) {
      if (_lockedAt == null) {
        _lockedAt = _now;
        _cancelProgress = state.progress.cancel.clamp(0.0, 1.0);
        _liftProgress = state.progress.lock.clamp(0.0, 1.0);
      }
      _isOutside = false;
    } else {
      _lockedAt = null;
      _cancelProgress = state.progress.cancel.clamp(0.0, 1.0);
      _liftProgress = state.progress.lock.clamp(0.0, 1.0);
      _isOutside = _cancelProgress >= 1;
      _followSlide();
    }
    _kind = recording.kind;
    _level = recording.level;
    _isPaused = isPaused;
    if (_speed.isInstant) _paused = isPaused ? 1 : 0;
    _panel.value = ChatRecordPanel.recording;

    final before = time;
    _elapsed = recording.elapsed;
    final after = time;
    if (before == after) return;
    final isLastDigitOnly =
        before.length == after.length &&
        before.substring(0, before.length - 1) ==
            after.substring(0, after.length - 1);
    if (!isLastDigitOnly) {
      _rollFrom = before;
      _rolledAt = _now;
    }
  }

  void _followSlide() {
    final way = math.min(
      _style.circle.slideShare * _rowWidth,
      _style.circle.slideLimit,
    );
    if (!way.isFinite) return;
    final at = -way * _cancelProgress;
    final passed = (_now - _slideTime).inMicroseconds / 1000;
    if (passed <= 0) return;
    if (passed > 120) {
      _slideSpeed = 0;
    } else {
      final speed = (at - _slideAt) * 1000 / passed;
      _slideSpeed += (speed - _slideSpeed) * (1 - math.exp(-passed / 20));
    }
    _slideAt = at;
    _slideTime = _now;
  }

  void _leave(RecordLeaving how) {
    if (_shownAt == null) return;
    if (_leaving != null) {
      // Sent, and it came back untaken or was dropped: what is left goes on.
      return;
    }
    _refresh();
    final circle = RecordCircleFrame.at(_moment, _style);
    if (how == RecordLeaving.cancelled) {
      _cancelledDot = RecordRowFrame.at(_moment, _style).dotRadius;
      if (_style.motion.cancel == RecordCancelForm.dust &&
          !_speed.isInstant &&
          circle.radius > 0) {
        _cancelledCircle = circle;
        _layOut();
        _dust = RecordDust.of(
          centre: circle.centre,
          radius: circle.radius,
          waveRadius: _waves.fold(
            0,
            (far, wave) => math.max(
              far,
              wave.spec.maxRadius * wave.scale * circle.waveScale,
            ),
          ),
          bin:
              (_dotPlace ?? Offset(circle.centre.dx - 200, 0)) -
              const Offset(0, RecordBinFrame.mouth),
          speed:
              _lockedAt == null &&
                  _now - _slideTime < const Duration(milliseconds: 80)
              ? _slideSpeed
              : 0,
          random: _random,
        );
      }
    }
    _leaving = how;
    _leftAt = _now;
    _level = 0;
    _settle();
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    record
      ..removeListener(_onState)
      ..removeRequestListener(_onRequest);
    _hintTimer?.cancel();
    _kindHint.dispose();
    _ticker.dispose();
    _panel.dispose();
    super.dispose();
  }
}
