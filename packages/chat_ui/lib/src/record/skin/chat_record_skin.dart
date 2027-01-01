import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:chat_ui/src/record/chat_record_state.dart';
import 'package:chat_ui/src/record/skin/chat_record_forms.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_dust.dart';
import 'package:chat_ui/src/record/skin/record_flight.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_live_wave.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_preview_frames.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_wave.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// A hint beside the buttons over the record button.
enum RecordSideHint {
  /// Slide up to the lock.
  lock,

  /// The pause lets the recording be heard and cut.
  pause,

  /// The recording can be opened only once.
  viewOnce,

  /// It was set to be.
  viewOnceOn,
}

/// The trim line as it is drawn now: its frame, how high its bars are, and
/// where it is in the window.
typedef RecordStripLook = ({
  RecordStripFrame frame,
  List<double> heights,
  Offset origin,
});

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
final class ChatRecordSkin extends ChangeNotifier implements RecordFlyer {
  /// A skin of [record] in [style], [ChatRecordStyle.android] by default, or
  /// in the one of [forms] for the window as it is. The same [random] gives
  /// the same waves and grains.
  ChatRecordSkin({
    required this.record,
    required TickerProvider vsync,
    ChatRecordStyle style = ChatRecordStyle.android,
    ChatRecordForms? forms,
    math.Random? random,
  }) : _forms = forms ?? ChatRecordForms.all(style),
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

  /// The looks to pick from, by [width] and [input].
  ChatRecordForms get forms => _forms;
  ChatRecordForms _forms;
  set forms(ChatRecordForms value) {
    if (_$disposed || value == _forms) return;
    _forms = value;
    _pickStyle();
  }

  /// The look and the motion now. One that is set is the look of every
  /// window.
  ChatRecordStyle get style => _style;
  late ChatRecordStyle _style = _styleNow;
  set style(ChatRecordStyle value) => forms = ChatRecordForms.all(value);

  ChatRecordStyle get _styleNow =>
      _forms.styleFor(input: _input, width: _width);

  void _pickStyle() {
    final value = _styleNow;
    if (value == _style) return;
    final waves = _style.waves;
    _style = value;
    if (!listEquals(waves, value.waves)) _makeWaves();
    if (_bars.spec != _waveSpec) _makeBars();
    _circleLevel = _easeOf(value);
    _layOut();
    // The stock widgets tell the window's classes as they are built.
    _tellSoon();
  }

  // At once, or after the frame that is being built.
  void _tellSoon() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_$disposed) notifyListeners();
      });
      return;
    }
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

  /// How loud each step of the recording was, 0 to 1 against the loudest until
  /// then, the last one last: the bars of [RecordRowForm.bar].
  List<double> get bars => _bars.heights;
  late RecordLiveBars _bars = RecordLiveBars(_waveSpec);

  RecordLiveWaveSpec get _waveSpec =>
      _style.row.bar.wave ?? const RecordLiveWaveSpec();

  void _makeBars() => _bars = RecordLiveBars(_waveSpec)..start(_elapsed);

  // --- The words -------------------------------------------------------------

  /// The words of what is recorded, dictated or waits; null where the session
  /// writes none down.
  ValueListenable<RecordTranscript?> get transcript => _transcript;
  final ValueNotifier<RecordTranscript?> _transcript = ValueNotifier(null);

  final Set<Object> _$wordFields = {};

  /// Whether the words are to be seen: there are some, or a field that had them
  /// is on its way out ([holdWords]).
  bool get showsWords => _transcript.value != null || _$wordFields.isNotEmpty;

  /// [field] shows the words and takes them away in a time of its own: it is
  /// kept until [releaseWords]. One that does not ask goes with the words.
  void holdWords(Object field) {
    if (!_$disposed) _$wordFields.add(field);
  }

  /// Nothing of the words is left in [field].
  void releaseWords(Object field) {
    if (_$wordFields.remove(field) && !_$disposed) _tellSoon();
  }

  /// What a held handle of the trim line would keep, null in it for all; the
  /// trim line tells it, and null once the handle is let go.
  ({RecordTrim? range})? get trimming => _trimming;
  ({RecordTrim? range})? _trimming;
  set trimming(({RecordTrim? range})? value) {
    if (_$disposed || value == _trimming) return;
    _trimming = value;
    _tellTranscript();
  }

  void _tellTranscript() => _transcript.value = RecordTranscript.of(
    record.value.phase,
    policy: record.policy.liveText,
    trimming: _trimming,
    hasSettings: record.onSpeechSettings != null,
  );

  // --- The flight ------------------------------------------------------------

  @override
  ValueListenable<RecordFlight> get flight => _flight;
  final ValueNotifier<RecordFlight> _flight = ValueNotifier(RecordFlight.none);
  final RecordRowTarget _row = RecordRowTarget();
  Duration? _awaitsAt;
  Duration? _landsAt;
  bool _isSending = false;
  Duration? _goesIn;

  /// The circle as it was let go; null while none flies.
  RecordCircleFrame? get flightFrom => _landsAt == null ? null : _flightFrom;
  RecordCircleFrame? _flightFrom;

  /// What it turns into; null for the colour it has.
  Color? get landingColor => _landingColor;
  Color? _landingColor;

  /// The circle on its way into its row, from the middle of the button on the
  /// screen, never mirrored; null without one.
  RecordFlightFrame? get flightFrame {
    final spec = _style.flight;
    final landsAt = _landsAt;
    final from = _flightFrom;
    final to = _row.rect;
    final button = _buttonRect?.call();
    if (spec == null ||
        landsAt == null ||
        from == null ||
        to == null ||
        button == null) {
      return null;
    }
    final frame = RecordFlightFrame.at(
      _since(landsAt),
      spec,
      from: _onScreen(from),
      to: to.shift(-button.center),
    );
    return frame.isOver ? null : frame;
  }

  @override
  ({Rect rect, double shown})? get arriving => switch (flightFrame) {
    final frame? => (
      rect: frame.rect.shift(_buttonRect!()!.center),
      shown: frame.arrived,
    ),
    null => null,
  };

  Rect _onScreen(RecordCircleFrame circle) => Rect.fromCircle(
    center: Offset(
      record.isMirrored ? -circle.centre.dx : circle.centre.dx,
      circle.centre.dy,
    ),
    radius: circle.radius,
  );

  /// See [RecordFlyer.startFlight]. The control stays as it is until its row
  /// is there, for `RecordFlightSpec.wait` at most.
  @override
  Rect? startFlight() {
    final spec = _style.flight;
    final button = _buttonRect?.call();
    if (_$disposed ||
        spec == null ||
        !spec.path.flies ||
        button == null ||
        _speed.isInstant ||
        !_style.hasCircle ||
        _shownAt == null ||
        _waitsAt != null ||
        _awaitsAt != null ||
        _kind != RecordKind.voice) {
      return null;
    }
    switch (_leaving) {
      case null:
        break;
      case RecordLeaving.sent when _landsAt == null && _leftFor < spec.wait:
        // It was let go a moment ago: it stays for its row.
        _leaving = null;
        _leftAt = null;
        _isSending = true;
      case _:
        return null;
    }
    _awaitsAt = _now;
    _refresh();
    return _onScreen(
      RecordCircleFrame.at(_moment, _style),
    ).shift(button.center);
  }

  @override
  void land(Rect? Function() target, {bool flies = true, Color? color}) {
    final spec = _style.flight;
    if (_$disposed ||
        spec == null ||
        _flight.value != RecordFlight.waiting ||
        !_row.take(target)) {
      return;
    }
    _awaitsAt = null;
    final from = RecordCircleFrame.at(_moment, _style);
    if (flies) {
      _landsAt = _now;
      _flightFrom = from;
      _landingColor = color;
    } else {
      _goesIn = spec.unflown;
      _row.clear();
    }
    _leave(RecordLeaving.sent);
    _settle();
    _refresh();
  }

  void _clearFlight() {
    _awaitsAt = null;
    _landsAt = null;
    _isSending = false;
    _goesIn = null;
    _flightFrom = null;
    _landingColor = null;
    _row.clear();
  }

  /// Without a row in time the control goes by itself.
  void _awaitRow() {
    final awaitsAt = _awaitsAt;
    if (awaitsAt == null) return;
    if (_since(awaitsAt) < (_style.flight?.wait ?? Duration.zero)) return;
    _awaitsAt = null;
    if (_isSending) _leave(RecordLeaving.sent);
  }

  void _tellFlight() => _flight.value = _awaitsAt != null
      ? RecordFlight.waiting
      : flightFrame != null
      ? RecordFlight.flying
      : RecordFlight.none;

  // --- The take that waits ---------------------------------------------------

  /// The recorded take now, while it waits and while it leaves.
  RecordPreviewMoment get preview => _preview;
  RecordPreviewMoment _preview = RecordPreviewMoment.none;

  /// The take itself, what is heard of it and how it may be cut. It stays as
  /// it was while the take leaves; null without one.
  RecordPhase$Preview? get waiting => _waiting;
  RecordPhase$Preview? _waiting;

  /// The circle on its way into the send button and the trim line; null
  /// without one.
  RecordDropFrame? get drop {
    final spec = _style.preview.drop;
    final from = _dropFrom;
    final strip = _stripPlace;
    if (spec == null || from == null || strip == null) return null;
    if (_leaving != RecordLeaving.kept || !_preview.isWaiting) return null;
    return RecordDropFrame.at(
      _moment.leftFor,
      spec,
      from: from.centre,
      radius: from.radius,
      strip: strip,
    );
  }

  RecordCircleFrame? _dropFrom;

  /// The row with the button from the middle of the button, in the row's
  /// direction; null while no row is laid out.
  Rect? get controlPlace => _controlPlace;
  Rect? _controlPlace;

  /// Where the trim line is from the middle of the button, in the row's
  /// direction; null while no row is laid out.
  Rect? get stripPlace => _stripPlace;
  Rect? _stripPlace;

  /// Where the bin beside it is.
  Offset? get binPlace => _binPlace;
  Offset? _binPlace;

  /// When the row of a take that leaves is the composer's again.
  Duration get previewFreesRow => _previewTimes().row;

  /// What the pill over the button is drawn by: the recording's moment, or
  /// one that stands still while a take waits that can go on.
  RecordMoment get lockMoment {
    final preview = _preview;
    return preview.isShown && preview.canRecordOn ? _still : _moment;
  }

  /// What the button for once is drawn by, over the place of that pill: it is
  /// there too while a take waits that cannot go on.
  RecordMoment get onceMoment => _preview.isShown ? _still : _moment;

  RecordMoment get _still => RecordMoment(
    kind: _preview.kind,
    age: _farAhead,
    lockedFor: _farAhead,
    paused: _paused,
    isResumed: true,
    leaving: _preview.leaving == null ? null : RecordLeaving.kept,
    leftFor: _preview.leftFor,
  );

  /// What the composer's own buttons come back by.
  RecordMoment get backMoment {
    final preview = _preview;
    if (preview.leaving == null) return _moment;
    return RecordMoment(
      kind: preview.kind,
      age: _farAhead,
      lockedFor: _farAhead,
      leaving: preview.leaving,
      leftFor: preview.leftFor,
    );
  }

  /// Whether the recording or the take may be opened only once, if the user
  /// wants it to.
  bool get offersOnce => _style.preview.once != null && _offersOnce;
  bool _offersOnce = false;

  /// Whether it will be.
  bool get isOnce => _isOnce;
  bool _isOnce = false;

  /// Since that was switched.
  Duration get onceFor => _since(_onceAt);
  Duration _onceAt = -_farAhead;

  RecordStripLook? Function()? _stripLook;

  /// The trim line tells how it looks, for what is left of it once it is
  /// thrown away; null takes it back.
  // See [placeButton].
  // ignore: use_setters_to_change_properties
  void placeStrip(RecordStripLook? Function()? look) => _stripLook = look;

  // --- The hint --------------------------------------------------------------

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

  /// The hint beside the pill over the button; null while there is none.
  ValueListenable<RecordSideHint?> get sideHint => _sideHint;
  final ValueNotifier<RecordSideHint?> _sideHint = ValueNotifier(null);
  Timer? _sideHintTimer;
  bool _wasLockHinted = false;
  bool _wasOnceHinted = false;

  /// Takes that hint away.
  void hideSideHint() => _setSideHint(null);

  void _setSideHint(RecordSideHint? hint, {bool stays = false}) {
    _sideHintTimer?.cancel();
    _sideHintTimer = null;
    if (_$disposed) return;
    _sideHint.value = hint;
    if (hint == null || stays) return;
    _sideHintTimer = Timer(_style.preview.sideHint.shows, hideSideHint);
  }

  /// The hints that come by themselves.
  void _hint() {
    final spec = _style.preview.sideHint;
    if (_style.lock == null) return;
    final isHeld = _shownAt != null && _leaving == null && _lockedAt == null;
    if (isHeld) {
      final wants =
          _wantsLock &&
          _liftProgress <= spec.lockLift &&
          _moment.age >= spec.lockDelay;
      if (!wants) {
        if (_sideHint.value == RecordSideHint.lock) hideSideHint();
      } else if (!_wasLockHinted) {
        _wasLockHinted = true;
        if (record.takeHint(RecordHint.lock)) {
          _setSideHint(RecordSideHint.lock, stays: true);
        }
      }
      return;
    }
    if (_preview.isWaiting &&
        offersOnce &&
        !_isOnce &&
        !_wasOnceHinted &&
        _preview.age >= _previewSettles) {
      _wasOnceHinted = true;
      if (record.takeHint(RecordHint.viewOnce)) {
        _setSideHint(RecordSideHint.viewOnce);
      }
    }
  }

  void _onRequest(RecordIntent intent) {
    if (_$disposed || intent is! RecordIntent$ShowHint) return;
    final hint = intent.hint;
    // The others are not about the button.
    if (hint != RecordHint.hold && hint != RecordHint.kind) return;
    if (!record.takeHint(hint)) return;
    _kindHint.value = hint;
    _hintTimer?.cancel();
    _hintTimer = Timer(_style.hint.shows, hideHint);
  }

  // --- Places ----------------------------------------------------------------

  Rect? Function()? _buttonRect;
  final List<Rect? Function()> _rows = [];
  RecordWidthClass _width = RecordWidthClass.narrow;

  /// The button tells where it is, in the window; null takes it back.
  // One of a pair with the row's; a setter would hide that it is a source.
  // ignore: use_setters_to_change_properties
  void placeButton(Rect? Function()? rect) => _buttonRect = rect;

  /// The row tells where it is, in the window. Two are there for a moment as
  /// a recording becomes a take that waits: they have the same place.
  void addRow(Rect? Function() rect) => _rows.add(rect);

  /// The row is gone.
  void removeRow(Rect? Function() rect) => _rows.remove(rect);

  /// How wide the window is, for the gesture's rules.
  RecordWidthClass get width => _width;
  set width(RecordWidthClass value) {
    if (_$disposed || value == _width) return;
    _width = value;
    _layOut();
    _pickStyle();
  }

  /// What the user points with, for the look; the stock widgets set it.
  RecordInputClass get input => _input;
  RecordInputClass _input = RecordInputClass.touch;
  set input(RecordInputClass value) {
    if (_$disposed || value == _input) return;
    _input = value;
    _pickStyle();
  }

  /// Reads the places again and tells the controller; the stock widgets call
  /// it after a layout.
  void layOut() {
    if (!_$disposed) _layOut();
  }

  void _layOut() {
    final button = _buttonRect?.call();
    final row = _rows.map((rect) => rect()).nonNulls.lastOrNull;
    final isMirrored = record.isMirrored;
    if (button != null && row != null) {
      _rowWidth = isMirrored
          ? row.right - button.left
          : button.right - row.left;
      final spec = _style.row;
      final start = isMirrored
          ? button.center.dx - row.right
          : row.left - button.center.dx;
      _controlPlace = Rect.fromLTWH(
        start,
        row.top - button.center.dy,
        _rowWidth,
        row.height,
      );
      _dotPlace = Offset(
        // The pill of a bar never turns around.
        isMirrored && spec.form == RecordRowForm.bar
            ? start + row.width - spec.dotCentre
            : start + spec.dotCentre,
        row.center.dy - button.center.dy,
      );
      final trim = _style.preview.trim;
      final y = row.center.dy - button.center.dy;
      _binPlace = Offset(start + trim.buttonSize / 2, y);
      _stripPlace = Rect.fromLTRB(
        start + trim.start,
        y - trim.height / 2,
        start + row.width - trim.end,
        y + trim.height / 2,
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

  /// The cancel action or the bin was tapped. Nothing happens unless a locked
  /// recording or a take is there, so a burst of taps cancels once.
  void cancel() {
    if (_mayTap || _preview.isWaiting) record.tap(RecordButton.cancel);
  }

  /// The pause was tapped: it pauses, or goes on with a recording that is
  /// paused or waits. While the one still becomes the other nothing happens,
  /// so a burst of taps does it once.
  void pause() {
    if (_$disposed) return;
    if (_preview.isWaiting) {
      if (_preview.canRecordOn && _leaving == null) {
        record.tap(RecordButton.pause);
      }
    } else if (_mayTap &&
        !(_moment.isResumed && _moment.age < _style.motion.enter.duration)) {
      record.tap(RecordButton.pause);
    }
  }

  /// The button was tapped that lets the recording be opened only once.
  void toggleOnce() {
    if (!offersOnce || !(_mayTap || _preview.isWaiting)) return;
    record.setViewOnce(viewOnce: !_isOnce);
  }

  bool get _mayTap =>
      !_$disposed &&
      _moment.isLocked &&
      _moment.leaving == null &&
      _awaitsAt == null;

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
  Duration? _breathesAt;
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

  Duration? _waitsAt;
  Duration? _waitLeftAt;
  RecordLeaving? _waitLeaving;
  bool _wasRecorded = false;
  bool _isResumed = false;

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

    final isHeard =
        _style.levelKinds.contains(_kind) &&
        _leaving == null &&
        !_isPaused &&
        !_speed.isInstant;
    final level = isHeard ? _level : 0.0;
    _circleLevel.advance(seconds * 1000, level);
    for (final wave in _waves) {
      wave.advance(seconds, level);
    }
    _awaitRow();
    _settle();
    _refresh();
  }

  /// Ends a leave that is over.
  void _settle() {
    _settlePreview();
    _settleRecording();
    _panel.value = _panelNow;
  }

  ChatRecordPanel get _panelNow {
    if (_waitLeaving != null) {
      return _waitLeft >= _previewTimes().row
          ? ChatRecordPanel.none
          : ChatRecordPanel.preview;
    }
    if (_waitsAt != null) return ChatRecordPanel.preview;
    if (_leftAt != null && _leftFor < _leaveTimes().row) {
      return ChatRecordPanel.recording;
    }
    if (_shownAt != null && _leaving == null) return ChatRecordPanel.recording;
    return switch (record.value.panel) {
      // One that only finishes, or a take that has left.
      ChatRecordPanel.recording ||
      ChatRecordPanel.preview => ChatRecordPanel.none,
      ChatRecordPanel.none => ChatRecordPanel.none,
    };
  }

  Duration get _leftFor => _sinceOr(_leftAt);
  Duration get _waitLeft => _sinceOr(_waitLeftAt);
  Duration _sinceOr(Duration? at) => at == null ? Duration.zero : _since(at);

  /// When everything about a take that came is in its place.
  Duration get _previewSettles {
    final spec = _style.preview;
    final enter = spec.trim.enterDelay + spec.trim.enter.duration;
    final drop = spec.drop?.duration ?? Duration.zero;
    return drop > enter ? drop : enter;
  }

  ({Duration row, Duration all}) _previewTimes() {
    final motion = _style.motion;
    final spec = _style.preview;
    final isVoice = _waiting?.kind == RecordKind.voice;
    final hasDust = _waitLeaving == RecordLeaving.cancelled && _dust != null;
    // The picture of a round video has a leave of its own.
    final row = !isVoice
        ? Duration.zero
        : hasDust
        ? RecordDust.stripGone
        : spec.leave.duration;
    return (
      row: row,
      all: [
        row + motion.fieldAfterCancel.duration,
        spec.pillLeave.duration,
        motion.buttonBackDelay + motion.buttonBack.duration,
        motion.fieldBackDelay + motion.fieldBack.duration,
        if (hasDust) binTimes.endsWith(motion),
      ].reduce((a, b) => a > b ? a : b),
    );
  }

  void _settlePreview() {
    if (_waitLeftAt == null || _waitLeft < _previewTimes().all) return;
    _forgetTake();
    _dust = null;
  }

  void _forgetTake() {
    _waitsAt = null;
    _waitLeftAt = null;
    _waitLeaving = null;
    _waiting = null;
    _wasRecorded = false;
    _preview = RecordPreviewMoment.none;
  }

  void _settleRecording() {
    if (_leftAt == null) return;
    if (_leftFor < _leaveTimes().all) return;
    _shownAt = null;
    _lockedAt = null;
    _leftAt = null;
    _leaving = null;
    if (_waitLeaving == null) _dust = null;
    _cancelledCircle = null;
    _dropFrom = null;
    _isResumed = false;
    _clearFlight();
    _level = 0;
    _circleLevel.reset();
  }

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
            if (_landsAt != null) _style.flight?.path.duration ?? Duration.zero,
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
      case RecordLeaving.takenBack:
        return (row: motion.rowTakenBack, all: motion.takeBack.duration);
      case RecordLeaving.kept || null:
        return (
          row: Duration.zero,
          all: last([
            motion.cancelLeave.duration,
            if (_dropFrom != null) _style.preview.drop?.duration ?? _farAhead,
          ]),
        );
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
        lift: _shownLift,
        lockShown: RecordMoment.smooth(0, 1, _lockShown),
        level: _circleLevel.value,
        isOutside: _isOutside,
        paused: _paused,
        isResumed: _isResumed,
        isFlying: _landsAt != null,
        goesIn: _goesIn,
        rowWidth: _rowWidth,
        clock: _speed.isInstant ? _style.motion.sway ~/ 4 : _now,
        leaving: _leaving,
        leftFor: switch (_leftAt) {
          null => Duration.zero,
          final leftAt => _since(leftAt),
        },
      ),
    };
    _preview = switch ((_waitsAt, _waiting)) {
      (final waitsAt?, final waiting?) => RecordPreviewMoment(
        kind: waiting.kind,
        age: _since(waitsAt),
        wasRecorded: _wasRecorded,
        canRecordOn: waiting.canRecordOn,
        leaving: _waitLeaving,
        leftFor: _waitLeft,
      ),
      _ => RecordPreviewMoment.none,
    };
    _hint();
    _run();
    _tellFlight();
    notifyListeners();
  }

  /// How far up the lock is: it breathes until the pointer has taken it
  /// further than it goes by itself, and again once it was put down.
  double get _shownLift {
    final breathesAt = _breathesAt;
    final spec = _style.lock;
    if (spec == null ||
        breathesAt == null ||
        _lockedAt != null ||
        _leaving != null ||
        _speed.isInstant) {
      return _liftProgress;
    }
    return spec.breathAt(_liftProgress, _now - breathesAt);
  }

  void _breathe() {
    final spec = _style.lock;
    if (spec == null) return;
    if (_liftProgress > spec.breathLift) {
      _breathesAt = null;
    } else if (_liftProgress < _putDown) {
      _breathesAt ??= _now;
    }
  }

  static const double _putDown = 0.01;

  /// Whether anything of a take that waits still moves.
  bool get _previewMoves =>
      _preview.isShown &&
      (_preview.leaving != null ||
          _preview.age < _previewSettles ||
          _paused < 1 ||
          onceFor < _onceSettles);

  Duration get _onceSettles => switch (_style.preview.once) {
    final once? => once.grains > once.morph ? once.grains : once.morph,
    null => Duration.zero,
  };

  void _run() {
    // Without motion only the states change anything.
    final moves = (_shownAt != null || _previewMoves) && !_speed.isInstant;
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
    if (state.phase is! RecordPhase$Preview) _trimming = null;
    _tellTranscript();
    if (state.isPressed || state.phase is! RecordPhase$Idle) hideHint();
    switch (state.phase) {
      case RecordPhase$RecordingHeld(:final recording):
        _show(state, recording, isLocked: false);
      case RecordPhase$RecordingLocked(:final recording):
        _show(state, recording, isLocked: true);
      case RecordPhase$Paused(:final recording):
        _show(state, recording, isLocked: true, isPaused: true);
      case RecordPhase$Finishing(speech: _?) when _waitsAt != null:
        // The take stays until its last words are there: it may be taken back.
        break;
      case RecordPhase$Finishing():
        if (_waitsAt != null) {
          _leavePreview(RecordLeaving.sent);
        } else if (_awaitsAt != null) {
          _isSending = true;
          _level = 0;
        } else {
          _leave(RecordLeaving.sent);
        }
      case final RecordPhase$Preview phase:
        _wait(phase);
      case RecordPhase$DictatingHeld(:final dictation):
        _show(state, _heard(dictation), isLocked: false);
      case RecordPhase$DictatingLocked(:final dictation):
        _show(state, _heard(dictation), isLocked: true);
      case RecordPhase$DictationPaused(:final dictation):
        _show(state, _heard(dictation), isLocked: true, isPaused: true);
      case RecordPhase$Idle() when _awaitsAt != null && _isSending:
        // Handed over; its row is on the way.
        break;
      case RecordPhase$Idle():
        _leave(
          _isTakenBack(state)
              ? RecordLeaving.takenBack
              : RecordLeaving.cancelled,
        );
        _leavePreview(RecordLeaving.cancelled);
      case RecordPhase$Starting(:final ownerKey, :final kind):
        if (!_style.comesAtStart || !state.showsStart) break;
        _show(
          state,
          LiveRecording(ownerKey: ownerKey, kind: kind),
          isLocked: state.isLocked,
        );
      case RecordPhase$Refused():
        break;
    }
    _settle();
    _refresh();
  }

  /// What the control of a recording draws of [dictation].
  static LiveRecording _heard(LiveDictation dictation) => LiveRecording(
    ownerKey: dictation.ownerKey,
    kind: RecordKind.voice,
    elapsed: dictation.elapsed,
    level: dictation.level,
  );

  /// Whether what ended had hardly begun.
  bool _isTakenBack(ChatRecordState state) {
    final motion = _style.motion;
    final shownAt = _shownAt;
    if (!motion.takesBack || shownAt == null || _isResumed) return false;
    return state.wasTooShort || _now - shownAt < motion.takesBackWithin;
  }

  /// [phase] waits: the control goes, and the row of the take comes.
  void _wait(RecordPhase$Preview phase) {
    final isNew = _waitsAt == null || _waitLeaving != null;
    if (isNew) {
      _clearFlight();
      _wasRecorded = _shownAt != null && _leaving == null;
      if (!_wasRecorded) _bars.start(phase.take.duration);
      _dust = null;
      _waitsAt = _now;
      _waitLeftAt = null;
      _waitLeaving = null;
      _wasOnceHinted = false;
      hideSideHint();
      _leave(RecordLeaving.kept);
    }
    _waiting = phase;
    _kind = phase.kind;
    _isPaused = true;
    if (!_wasRecorded || _speed.isInstant) _paused = 1;
    _setOnce(offers: phase.offersViewOnce, isOnce: phase.take.viewOnce);
  }

  void _setOnce({required bool offers, required bool isOnce}) {
    _offersOnce = offers;
    if (isOnce == _isOnce) return;
    _isOnce = isOnce;
    _onceAt = _now;
    if (!offers) return;
    if (isOnce && record.skinPolicy.hints.containsKey(RecordHint.viewOnce)) {
      _setSideHint(RecordSideHint.viewOnceOn);
    } else {
      hideSideHint();
    }
  }

  void _leavePreview(RecordLeaving how) {
    if (_waitsAt == null || _waitLeaving != null) return;
    hideSideHint();
    _layOut();
    final look = _stripLook?.call();
    final button = _buttonRect?.call();
    final bin = _binPlace;
    if (how == RecordLeaving.cancelled &&
        _style.preview.delete == RecordDeleteForm.dust &&
        !_speed.isInstant &&
        look != null &&
        button != null &&
        bin != null) {
      // In the window's own direction: time on the line never turns around.
      _dust = RecordDust.ofStrip(
        frame: look.frame.shift(look.origin - button.center),
        heights: look.heights,
        wave: _style.preview.wave,
        bin: Offset(
          record.isMirrored ? -bin.dx : bin.dx,
          bin.dy - RecordBinFrame.mouth,
        ),
        random: _random,
      );
    }
    _waitLeaving = how;
    _waitLeftAt = _now;
  }

  void _show(
    ChatRecordState state,
    LiveRecording recording, {
    required bool isLocked,
    bool isPaused = false,
  }) {
    if (_shownAt == null || _leaving != null || _isSending) {
      _clearFlight();
      _isResumed =
          _waitsAt != null && _waitLeaving == null && isLocked && !isPaused;
      if (_waitsAt != null) _forgetTake();
      _shownAt = _now;
      _lockedAt = null;
      _dropFrom = null;
      _wasLockHinted = false;
      hideSideHint();
      _leftAt = null;
      _leaving = null;
      _dust = null;
      _cancelledCircle = null;
      _cancelProgress = 0;
      _liftProgress = 0;
      _lockShown = _style.lock == null ? 0 : 1;
      _wantsLock = true;
      _breathesAt = null;
      _circleLevel.reset();
      _slideSpeed = 0;
      _slideAt = 0;
      if (!_isResumed) _paused = 0;
      _elapsed = recording.elapsed;
      if (!_isResumed) _bars.start(_elapsed);
      _rollFrom = time;
      _rolledAt = _now - const Duration(seconds: 1);
      _layOut();
    }
    if (isLocked) {
      if (_isResumed) {
        _lockedAt ??= _now - _farAhead;
      } else if (_lockedAt == null) {
        _lockedAt = _now;
        _cancelProgress = state.progress.cancel.clamp(0.0, 1.0);
        _liftProgress = state.progress.lock.clamp(0.0, 1.0);
        hideSideHint();
        if (_style.lock != null && record.takeHint(RecordHint.pause)) {
          _setSideHint(RecordSideHint.pause);
        }
      }
      _isOutside = false;
    } else {
      _lockedAt = null;
      _cancelProgress = state.progress.cancel.clamp(0.0, 1.0);
      _liftProgress = state.progress.lock.clamp(0.0, 1.0);
      _isOutside = _cancelProgress >= 1;
      _followSlide();
      _breathe();
    }
    _kind = recording.kind;
    _level = recording.level;
    _isPaused = isPaused;
    if (_speed.isInstant) _paused = isPaused ? 1 : 0;
    _setOnce(offers: recording.offersViewOnce, isOnce: recording.viewOnce);

    _bars.add(recording.elapsed, recording.level);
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
    if (how == RecordLeaving.kept &&
        _waitsAt != null &&
        record.value.kind == RecordKind.voice &&
        _style.preview.drop != null &&
        !_speed.isInstant &&
        _style.hasCircle) {
      _layOut();
      _dropFrom = circle;
    }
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
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    record
      ..removeListener(_onState)
      ..removeRequestListener(_onRequest);
    _hintTimer?.cancel();
    _sideHintTimer?.cancel();
    _kindHint.dispose();
    _sideHint.dispose();
    _ticker.dispose();
    _panel.dispose();
    _transcript.dispose();
    _flight.dispose();
    super.dispose();
  }
}
