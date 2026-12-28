import 'dart:math' as math;
import 'dart:ui' show Path;

import 'package:flutter/foundation.dart';
import 'package:message_media/src/playback/media_playback_level.dart';

/// One corner of a blob's outline: where it is around the centre, and how
/// long its curve's handles are on both sides.
@immutable
final class MediaBlobNode {
  /// A corner at [degrees], [radius] from the centre.
  const MediaBlobNode({
    required this.degrees,
    required this.radius,
    required this.before,
    required this.after,
  });

  /// Its angle, clockwise from the top.
  final double degrees;

  /// Its distance from the centre.
  final double radius;

  /// The handle towards the corner before it.
  final double before;

  /// The handle towards the corner after it.
  final double after;
}

/// One blob behind the control at one moment.
@immutable
final class MediaBlobShape {
  /// A blob through [nodes], [scale]d around its centre and drawn at
  /// [opacity].
  const MediaBlobShape(this.nodes, {required this.scale, this.opacity = 1});

  /// Its corners, clockwise.
  final List<MediaBlobNode> nodes;

  /// How much it is scaled.
  final double scale;

  /// How opaque it is.
  final double opacity;

  /// Its outline around the origin.
  Path get path {
    final path = Path();
    for (final (index, node) in nodes.indexed) {
      final next = nodes[(index + 1) % nodes.length];
      final (x, y) = _placed(node, 0);
      if (index == 0) path.moveTo(x, y);
      final (outX, outY) = _placed(node, node.after);
      final (inX, inY) = _placed(next, -next.before);
      final (endX, endY) = _placed(next, 0);
      path.cubicTo(outX, outY, inX, inY, endX, endY);
    }
    return path..close();
  }

  (double, double) _placed(MediaBlobNode node, double along) {
    final angle = node.degrees * math.pi / 180;
    final sin = math.sin(angle);
    final cos = math.cos(angle);
    return (
      (along * cos + node.radius * sin) * scale,
      (along * sin - node.radius * cos) * scale,
    );
  }
}

/// The blobs moving behind a play control, by the look that made them
/// (`MediaLevelLook.start`).
///
/// It takes the level as it comes ([listen]) and time as it passes
/// ([advance]), and gives the shapes to draw. It knows no widget and no
/// clock, so the same run of levels gives the same shapes for one [random].
abstract interface class MediaLevelBlobs {
  /// The item plays or not, at [level].
  void listen(MediaPlaybackLevel level, {required bool playing});

  /// [time] passed.
  void advance(Duration time);

  /// Whether nothing moves and nothing shows.
  bool get isStill;

  /// What to draw, the furthest back first; empty for nothing.
  List<MediaBlobShape> get shapes;
}

/// How the level behind a play control looks, sized for a control 44 wide.
@immutable
sealed class MediaLevelLook {
  const MediaLevelLook._();

  /// Two six-cornered blobs turning slowly, each corner reaching out with a
  /// band of the spectrum.
  const factory MediaLevelLook.spectrum({
    double radius,
    double reach,
    double mostRadius,
    double idleReach,
    double wave,
    double breath,
    double turn,
    Duration settle,
    Duration restless,
    Duration enter,
    double opacity,
  }) = MediaLevelLook$Spectrum;

  /// Blobs whose corners wander between two radii, faster and larger with
  /// the loudness.
  const factory MediaLevelLook.wandering({
    int corners,
    double leastRadius,
    double mostRadius,
    double leastScale,
    double leastSpeed,
    double mostSpeed,
    double idle,
    Duration settle,
    double opacity,
  }) = MediaLevelLook$Wandering;

  /// Blobs that change their shape at an even pace and grow with the
  /// loudness.
  const factory MediaLevelLook.swelling({
    int corners,
    double size,
    int blobs,
    double nested,
    double pace,
    double full,
    double growth,
    double follow,
    double opacity,
  }) = MediaLevelLook$Swelling;

  /// The motion of this look from stillness, its chances from [random].
  MediaLevelBlobs start({math.Random? random});
}

// The share of the radius a curve's handle takes for a circle of [corners].
double _handle(int corners) => 4 / 3 * math.tan(math.pi / (2 * corners));

/// [MediaLevelLook.spectrum].
final class MediaLevelLook$Spectrum extends MediaLevelLook {
  /// See [MediaLevelLook.spectrum].
  const MediaLevelLook$Spectrum({
    this.radius = 22,
    this.reach = 4,
    this.mostRadius = 26,
    this.idleReach = 6 * 0.33,
    this.wave = 12 * 0.36,
    this.breath = 0.04,
    this.turn = 0.6,
    this.settle = const Duration(milliseconds: 120),
    this.restless = const Duration(milliseconds: 64),
    this.enter = const Duration(milliseconds: 120),
    this.opacity = 61 / 255,
  }) : super._();

  /// The corners a blob has.
  static const int corners = 6;

  /// The blobs' radius in silence.
  final double radius;

  /// What a loud sound adds to it.
  final double reach;

  /// The most it gets to.
  final double mostRadius;

  /// What playing alone adds to it.
  final double idleReach;

  /// How far a full band moves its corner.
  final double wave;

  /// How much the blobs breathe, as a share of their size.
  final double breath;

  /// How many degrees they turn in a sixtieth of a second.
  final double turn;

  /// How long a band takes to its new strength.
  final Duration settle;

  /// How often the corners start for another place while nothing is heard, on
  /// the way to the last one, so silence moves too; zero leaves them.
  final Duration restless;

  /// How long the blobs take to come and to go.
  final Duration enter;

  /// How opaque each blob is.
  final double opacity;

  @override
  MediaLevelBlobs start({math.Random? random}) =>
      _SpectrumBlobs(this, random ?? math.Random());

  List<Object?> get _values => [
    radius,
    reach,
    mostRadius,
    idleReach,
    wave,
    breath,
    turn,
    settle,
    restless,
    enter,
    opacity,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaLevelLook$Spectrum && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}

final class _SpectrumBlobs implements MediaLevelBlobs {
  _SpectrumBlobs(this.look, this.random);

  final MediaLevelLook$Spectrum look;
  final math.Random random;

  // The six bands, the loudness, and how far the blobs came in.
  static const int _loudness = 6;
  static const int _entered = 7;
  static const double _frame = 16;
  static const double _loud = 0.4;
  static const double _veryLoud = 0.52;
  static const int _streak = 6;

  final List<double> _now = List.filled(8, 0);
  final List<double> _to = List.filled(8, 0);
  final List<double> _speed = List.filled(8, 0);
  final List<double> _lasts = List.filled(_streak, 0);
  int _lastAt = 0;
  int _lastCount = 0;
  double _breath = 0;
  bool _breathesIn = false;
  double _degrees = 0;

  // How long ago silence moved the corners last; null while there is none.
  double? _silentFor;

  @override
  void listen(MediaPlaybackLevel level, {required bool playing}) {
    final loudness = playing ? level.loudness : 0.0;
    final silent = playing && loudness == 0;
    if (loudness > _loud) {
      _lasts[_lastAt] = loudness;
      _lastAt = (_lastAt + 1) % _streak;
      _lastCount++;
    } else {
      _lastCount = 0;
    }
    final settle = look.settle.inMicroseconds / 1000;
    var duration = silent ? settle * 2 : settle;
    if (_lastCount > _streak) {
      final mean = _lasts.reduce((a, b) => a + b) / _streak;
      if (mean > _veryLoud) duration -= settle * (mean - _loud);
    }
    for (var index = 0; index < _loudness; index++) {
      _aim(index, playing && !silent ? level.band(index) : 0, duration);
    }
    _silentFor = null;
    if (silent) _stir(duration);
    _aim(_loudness, loudness, settle + 80);
    _aim(_entered, playing ? 1 : 0, look.enter.inMicroseconds / 1000);
  }

  // Silence has no bands: the corners go anywhere, half as far as a full one.
  void _stir(double duration) {
    _silentFor = 0;
    for (var index = 0; index < _loudness; index++) {
      _aim(index, (random.nextInt(999) - 499) / 1000, duration);
    }
  }

  void _aim(int index, double to, double duration) {
    _to[index] = to;
    _speed[index] = duration <= 0
        ? double.maxFinite * (to - _now[index]).sign
        : (to - _now[index]) / duration;
    if (duration <= 0) _now[index] = to;
  }

  @override
  void advance(Duration time) {
    final elapsed = time.inMicroseconds / 1000;
    final restless = look.restless.inMicroseconds / 1000;
    if (_silentFor case final silentFor? when restless > 0) {
      _silentFor = silentFor + elapsed;
      // The player tells silence once, not over and over.
      if (silentFor + elapsed >= restless) {
        _stir(look.settle.inMicroseconds / 1000 * 2);
      }
    }
    for (var index = 0; index < _now.length; index++) {
      if (_now[index] == _to[index]) continue;
      final next = _now[index] + _speed[index] * elapsed;
      final passed = _speed[index] > 0
          ? next >= _to[index]
          : next <= _to[index];
      _now[index] = passed ? _to[index] : next;
    }
    final frames = elapsed / _frame;
    _breath += (_breathesIn ? 0.02 : -0.02) * frames;
    if (_breath > 1) {
      _breath = 1;
      _breathesIn = false;
    } else if (_breath < 0) {
      _breath = 0;
      _breathesIn = true;
    }
    _degrees = (_degrees + look.turn * frames) % 360;
  }

  @override
  bool get isStill =>
      _now[_entered] == 0 && _to[_entered] == 0 && listEquals(_now, _to);

  @override
  List<MediaBlobShape> get shapes {
    final swell = _now[_loudness] * _now[0];
    if (_now[_entered] == 0 && swell == 0) return const [];
    final radius = math.min(
      look.radius + look.reach * swell + look.idleReach * _now[_entered],
      look.mostRadius,
    );
    return [
      _blob(0, radius, _degrees, 1 + look.breath * _breath),
      _blob(3, radius, _degrees + 60, 1 + look.breath * (1 - _breath)),
    ];
  }

  MediaBlobShape _blob(int band, double radius, double turned, double scale) {
    final handle = _handle(MediaLevelLook$Spectrum.corners);
    return MediaBlobShape(
      [
        for (var corner = 0; corner < MediaLevelLook$Spectrum.corners; corner++)
          () {
            final out = corner.isEven
                ? _now[band + corner ~/ 2] * look.wave
                : 0.0;
            return MediaBlobNode(
              degrees: turned + 60 * corner,
              radius: radius + out,
              before: handle * (radius - out),
              after: handle * (radius + out),
            );
          }(),
      ],
      scale: scale,
      opacity: look.opacity,
    );
  }
}

/// [MediaLevelLook.wandering].
final class MediaLevelLook$Wandering extends MediaLevelLook {
  /// See [MediaLevelLook.wandering].
  const MediaLevelLook$Wandering({
    this.corners = 6,
    this.leastRadius = 25,
    this.mostRadius = 28,
    this.leastScale = 0.88,
    this.leastSpeed = 0.8,
    this.mostSpeed = 2.5,
    this.idle = 0.45,
    this.settle = const Duration(milliseconds: 265),
    this.opacity = 0.25,
  }) : super._();

  /// The corners the blob has.
  final int corners;

  /// The nearest a corner comes.
  final double leastRadius;

  /// The furthest it goes.
  final double mostRadius;

  /// The blob's scale in silence.
  final double leastScale;

  /// How fast corners wander in silence.
  final double leastSpeed;

  /// What the loudest sound adds to that.
  final double mostSpeed;

  /// The least level while the item plays.
  final double idle;

  /// How long the level takes to its new value.
  final Duration settle;

  /// How opaque the blob is.
  final double opacity;

  @override
  MediaLevelBlobs start({math.Random? random}) =>
      _WanderingBlobs(this, random ?? math.Random());

  List<Object?> get _values => [
    corners,
    leastRadius,
    mostRadius,
    leastScale,
    leastSpeed,
    mostSpeed,
    idle,
    settle,
    opacity,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaLevelLook$Wandering && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}

final class _Corner {
  double progress = 0;
  double speed = 0;
  double radius = 0;
  double nextRadius = 0;
  double degrees = 0;
  double nextDegrees = 0;

  double get radiusNow => radius + (nextRadius - radius) * progress;
  double get degreesNow => degrees + (nextDegrees - degrees) * progress;
}

final class _WanderingBlobs implements MediaLevelBlobs {
  _WanderingBlobs(this.look, this.random)
    : _corners = List.generate(look.corners, (_) => _Corner()) {
    for (var index = 0; index < _corners.length; index++) {
      _corners[index].speed = _speedOf();
      _goOn(index);
      _goOn(index);
    }
  }

  final MediaLevelLook$Wandering look;
  final math.Random random;
  final List<_Corner> _corners;

  static const double _frame = 1000 / 60;

  double _level = 0;
  double _to = 0;
  double _speed = 0;
  bool _playing = false;

  double _speedOf() => 0.017 + 0.003 * random.nextInt(100) / 100;

  void _goOn(int index) {
    final corner = _corners[index];
    final angle = 360 / look.corners;
    corner
      ..degrees = corner.nextDegrees
      ..radius = corner.nextRadius
      ..nextDegrees =
          angle * index + (random.nextInt(199) - 99) / 100 * angle * 0.05
      ..nextRadius =
          look.leastRadius +
          random.nextInt(100) / 100 * (look.mostRadius - look.leastRadius);
  }

  @override
  void listen(MediaPlaybackLevel level, {required bool playing}) {
    _playing = playing;
    _to = playing
        ? look.idle + (1 - look.idle) * level.loudness.clamp(0.0, 1.0)
        : 0;
    final settle = look.settle.inMicroseconds / 1000;
    _speed = settle <= 0 ? 0 : (_to - _level) / settle;
    if (settle <= 0) _level = _to;
  }

  @override
  void advance(Duration time) {
    // A gap between two frames counts as one, so a return from the
    // background does not run the corners round.
    final passed = time.inMicroseconds / 1000;
    final elapsed = passed > 20 ? _frame : passed;
    if (_level != _to) {
      final next = _level + _speed * elapsed;
      _level = (_speed > 0 ? next >= _to : next <= _to) ? _to : next;
    }
    for (final (index, corner) in _corners.indexed) {
      corner.progress +=
          (look.leastSpeed + _level * look.mostSpeed) *
          corner.speed *
          (elapsed / _frame);
      if (corner.progress >= 1) {
        corner
          ..progress = 0
          ..speed = _speedOf();
        _goOn(index);
      }
    }
  }

  @override
  bool get isStill => !_playing && _level == 0;

  @override
  List<MediaBlobShape> get shapes {
    if (isStill) return const [];
    final handle = _handle(look.corners);
    double between(int a, int b) =>
        handle *
        (_corners[a % look.corners].radiusNow +
            _corners[b % look.corners].radiusNow) /
        2;
    return [
      MediaBlobShape(
        [
          for (final (index, corner) in _corners.indexed)
            MediaBlobNode(
              degrees: corner.degreesNow,
              radius: corner.radiusNow,
              before: between(index + look.corners - 1, index),
              after: between(index, index + 1),
            ),
        ],
        scale: look.leastScale + (1 - look.leastScale) * _level,
        opacity: look.opacity,
      ),
    ];
  }
}

/// [MediaLevelLook.swelling].
final class MediaLevelLook$Swelling extends MediaLevelLook {
  /// See [MediaLevelLook.swelling].
  const MediaLevelLook$Swelling({
    this.corners = 8,
    this.size = 52,
    this.blobs = 2,
    this.nested = 0.1,
    this.pace = 3,
    this.full = 0.3,
    this.growth = 0.5,
    this.follow = 0.1,
    this.opacity = 0.35,
  }) : super._();

  /// The corners each blob has.
  final int corners;

  /// The width of the outer blob in silence, corners at their furthest.
  final double size;

  /// How many blobs lie in each other.
  final int blobs;

  /// How much smaller each is than the one around it, as a share of [size].
  final double nested;

  /// How many shapes they go through in a second.
  final double pace;

  /// The loudness that counts as the loudest.
  final double full;

  /// How much the loudest sound adds to their size.
  final double growth;

  /// How much of the way to the loudness the size goes in a sixtieth of a
  /// second.
  final double follow;

  /// How opaque each blob is.
  final double opacity;

  @override
  MediaLevelBlobs start({math.Random? random}) =>
      _SwellingBlobs(this, random ?? math.Random());

  List<Object?> get _values => [
    corners,
    size,
    blobs,
    nested,
    pace,
    full,
    growth,
    follow,
    opacity,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaLevelLook$Swelling && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}

final class _SwellingBlobs implements MediaLevelBlobs {
  _SwellingBlobs(this.look, this.random)
    : _shapes = List.generate(look.blobs, (_) => _points(look, random)),
      _nexts = List.generate(look.blobs, (_) => _points(look, random));

  final MediaLevelLook$Swelling look;
  final math.Random random;
  List<List<double>> _shapes;
  List<List<double>> _nexts;
  double _phase = 0;
  double _level = 0;
  double _to = 0;
  bool _playing = false;

  // The loudness at which the size is at its most, on the followed level.
  static const double _reach = 18 / 5;

  static List<double> _points(
    MediaLevelLook$Swelling look,
    math.Random random,
  ) => List.generate(look.corners, (_) => random.nextDouble());

  @override
  void listen(MediaPlaybackLevel level, {required bool playing}) {
    _playing = playing;
    _to = playing ? (level.loudness / look.full).clamp(0.0, 1.0) : 0;
  }

  @override
  void advance(Duration time) {
    final seconds = time.inMicroseconds / Duration.microsecondsPerSecond;
    final kept = math.pow(1 - look.follow, seconds * 60);
    _level = _to + (_level - _to) * kept;
    if ((_level - _to).abs() < 0.001) _level = _to;
    _phase += look.pace * seconds;
    if (_phase >= 1) {
      _phase %= 1;
      _shapes = _nexts;
      _nexts = List.generate(look.blobs, (_) => _points(look, random));
    }
  }

  @override
  bool get isStill => !_playing;

  @override
  List<MediaBlobShape> get shapes {
    if (isStill) return const [];
    final scale = 1 + math.min(_level * _reach, 1) * look.growth;
    final angle = 2 * math.pi / look.corners;
    final smooth = 4 / 3 * math.tan(angle / 4) / math.sin(angle / 2) / 2;
    return [
      for (var blob = 0; blob < look.blobs; blob++)
        () {
          final size = look.size * (1 - look.nested * blob);
          final radii = [
            for (var corner = 0; corner < look.corners; corner++)
              size *
                  (0.45 +
                      0.05 *
                          (_shapes[blob][corner] +
                              (_nexts[blob][corner] - _shapes[blob][corner]) *
                                  _phase)),
          ];
          double apart(int a, int b) {
            final from = radii[a % look.corners];
            final to = radii[b % look.corners];
            return math.sqrt(
              from * from + to * to - 2 * from * to * math.cos(angle),
            );
          }

          return MediaBlobShape(
            [
              for (var corner = 0; corner < look.corners; corner++)
                MediaBlobNode(
                  degrees: 360 / look.corners * corner,
                  radius: radii[corner],
                  before: smooth * apart(corner + look.corners - 1, corner),
                  after: smooth * apart(corner, corner + 1),
                ),
            ],
            scale: scale,
            opacity: look.opacity,
          );
        }(),
    ];
  }
}
