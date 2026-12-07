import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_speed.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset;

/// The state machine of a morph glyph: which state it shows, the morph
/// between states over time, and the spinner's clock. Headless: it holds no
/// ticker and no widget. Whoever drives it calls [advance] with the time
/// that passed (`AnimatedChromeGlyph` does, from a ticker that runs only
/// while [isActive]) and paints [value] with the glyph.
///
/// - [go] asks for a state. A family's delay into a state
///   (`ChromeMorphGlyph.delayInto`) holds the request first; a spinning
///   state is left when its spinner has come round
///   (`ChromeMorphGlyph.departureAt`). A request for the state already
///   being reached, or for the one shown while a request waits, cancels the
///   wait.
/// - A request mid-morph does not snap: the frame on screen becomes the
///   next morph's origin, and the glyph moves on from it to the new state.
/// - Under an instant [speed] every request lands at once and a spinner
///   stands still at the family's still pose.
class ChromeMorphGlyphController<S extends Enum> extends ChangeNotifier
    implements ValueListenable<ChromeMorphGlyphPose<S>> {
  /// A machine showing [state] of [glyph], settled.
  ChromeMorphGlyphController({
    required ChromeMorphGlyph<S> glyph,
    required S state,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
  }) : _glyph = glyph,
       _from = state,
       _to = state,
       _speed = speed {
    if (glyph.spins(state)) _spin = Duration.zero;
  }

  ChromeMorphGlyph<S> _glyph;
  ChromeMotionSpeed _speed;

  S _from;
  S _to;
  List<List<Offset>>? _origin;
  Duration _elapsed = Duration.zero;
  Duration _duration = Duration.zero;
  Duration? _spin;

  // A request not yet begun: held by the family's delay ([_$wait]) or by a
  // spinner coming round ([_$departAt]).
  S? _$pending;
  Duration _$wait = Duration.zero;
  Duration? _$departAt;

  /// The family and its look. A new one applies from the next frame; a
  /// morph under way keeps the duration it started with.
  ChromeMorphGlyph<S> get glyph => _glyph;
  set glyph(ChromeMorphGlyph<S> value) {
    if (identical(value, _glyph)) return;
    _glyph = value;
    notifyListeners();
  }

  /// How fast morphs run. Turning instant lands any morph or request at
  /// once.
  ChromeMotionSpeed get speed => _speed;
  set speed(ChromeMotionSpeed value) {
    if (value == _speed) return;
    _speed = value;
    if (value.isInstant) {
      _land(state);
    } else if (_glyph.spins(_to)) {
      // A still spinner starts turning.
      _spin ??= Duration.zero;
    }
    notifyListeners();
  }

  /// The state the glyph shows or is heading for, a waiting request
  /// included.
  S get state => _$pending ?? _to;

  /// Whether anything still moves: a morph, a waiting request or a
  /// spinner. A driver ticks [advance] only while it is.
  bool get isActive =>
      !_speed.isInstant && (_moving || _$pending != null || _spin != null);

  bool get _moving => _from != _to || _origin != null;

  @override
  ChromeMorphGlyphPose<S> get value {
    final spin = switch (_spin) {
      _ when _speed.isInstant => _glyph.spins(_to) ? _glyph.stillSpin : null,
      final spin => spin,
    };
    if (!_moving) return ChromeMorphGlyphPose(_to, spin: spin);
    return ChromeMorphGlyphPose.between(
      _from,
      _to,
      _eased,
      spin: spin,
      origin: _origin,
    );
  }

  double get _eased {
    if (_duration <= Duration.zero) return 1;
    final t = _elapsed.inMicroseconds / _duration.inMicroseconds;
    return _glyph.motion.curve.transform(t.clamp(0.0, 1.0));
  }

  /// Asks for [state], morphing to it (see the class doc).
  void go(S state) {
    if (state == this.state) return;
    if (_$pending != null && state == _to) {
      _clearPending();
      notifyListeners();
      return;
    }
    _clearPending();
    final delay = _speed.isInstant ? Duration.zero : _glyph.delayInto(state);
    if (delay > Duration.zero) {
      _$pending = state;
      _$wait = delay;
      notifyListeners();
      return;
    }
    _depart(state);
    notifyListeners();
  }

  /// Shows [state] at once, dropping any morph or request.
  void jump(S state) {
    _land(state);
    notifyListeners();
  }

  /// Moves the machine on by [delta] of time.
  void advance(Duration delta) {
    if (!isActive) return;
    if (_spin case final spin?) _spin = spin + delta;
    var begun = false;
    if (_$pending case final pending?) {
      if (_$departAt case final at?) {
        if ((_spin ?? at) >= at) {
          _clearPending();
          _begin(pending);
          begun = true;
        }
      } else {
        _$wait -= delta;
        if (_$wait <= Duration.zero) {
          _clearPending();
          _depart(pending);
          begun = true;
        }
      }
    }
    if (_moving && !begun) {
      _elapsed += delta;
      if (_elapsed >= _duration) _settle();
    }
    _syncSpin();
    notifyListeners();
  }

  // Leaves the settled spinning state when its spinner allows, else holds
  // the request until it does.
  void _depart(S state) {
    if (!_moving && !_speed.isInstant && _glyph.spins(_to)) {
      if (_spin case final spin?) {
        final at = _glyph.departureAt(_to, state, spin);
        if (at > spin) {
          _$pending = state;
          _$departAt = at;
          return;
        }
      }
    }
    _begin(state);
  }

  void _begin(S state) {
    if (_speed.isInstant) {
      _land(state);
      return;
    }
    if (_moving) {
      // Mid-morph: on from the frame on screen, not from either state.
      _origin = _glyph.strokesOf(value);
      _duration = _speed.scale(_glyph.motion.duration);
      _from = state;
    } else {
      _origin = null;
      _duration = _speed.scale(_glyph.durationOf(_to, state));
      _from = _to;
    }
    _to = state;
    _elapsed = Duration.zero;
    if (_duration <= Duration.zero) _settle();
    _syncSpin();
  }

  void _settle() {
    _from = _to;
    _origin = null;
    _elapsed = Duration.zero;
  }

  void _land(S state) {
    _clearPending();
    _from = _to = state;
    _origin = null;
    _elapsed = Duration.zero;
    _spin = _glyph.spins(state) ? Duration.zero : null;
  }

  // The spinner's clock starts once the morph into a spinning state is far
  // enough in, and stops once a state that does not spin is reached.
  void _syncSpin() {
    if (_spin == null) {
      if (_glyph.spins(_to) && _eased >= _glyph.spinLead) {
        _spin = Duration.zero;
      }
    } else if (!_moving && !_glyph.spins(_to)) {
      _spin = null;
    }
  }

  void _clearPending() {
    _$pending = null;
    _$wait = Duration.zero;
    _$departAt = null;
  }
}
