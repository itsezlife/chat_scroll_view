import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

double _mix(double a, double b, double t) => a + (b - a) * t;

Duration _after(Duration time, Duration delay) =>
    time > delay ? time - delay : Duration.zero;

/// Where the picture of a round video rests on a screen.
@immutable
final class RecordRoundPlace {
  /// Creates a place.
  const RecordRoundPlace({
    required this.box,
    required this.covered,
    required this.picture,
  });

  /// The place [spec] gives it in [box], whose lowest [covered] the composer
  /// has.
  factory RecordRoundPlace.of(
    RecordRoundSpec spec,
    Size box, {
    double covered = 0,
  }) {
    final height = math.max(0, box.height - covered - spec.bottom).toDouble();
    final shorter = math.min(box.width, height);
    final isLow = height <= box.width * spec.lowRatio;
    final side = math.min(
      isLow ? shorter * spec.lowShare : shorter - 2 * spec.margin,
      spec.largest,
    );
    final radius = math.max(0, side).toDouble() / 2;
    return RecordRoundPlace(
      box: box,
      covered: covered,
      picture: Rect.fromCircle(
        center: Offset(
          box.width / 2,
          math.max(height * spec.middle, spec.top + radius),
        ),
        radius: radius,
      ),
    );
  }

  /// All there is.
  final Size box;

  /// How much of it at the bottom is the composer's.
  final double covered;

  /// The circle.
  final Rect picture;

  /// Where the buttons of [camera] are: the one that changes it and the one
  /// of its light.
  ({Rect first, Rect last}) cameraButtons(
    RecordCameraSpec camera,
    TextDirection direction,
  ) {
    final top = box.height - covered - camera.bottom - camera.size;
    Rect button(int index) {
      final along = camera.start + index * (camera.size + camera.gap);
      return Rect.fromLTWH(
        switch (direction) {
          TextDirection.ltr => along,
          TextDirection.rtl => box.width - along - camera.size,
        },
        top,
        camera.size,
        camera.size,
      );
    }

    return (first: button(0), last: button(1));
  }

  @override
  bool operator ==(Object other) =>
      other is RecordRoundPlace &&
      other.box == box &&
      other.covered == covered &&
      other.picture == picture;

  @override
  int get hashCode => Object.hash(box, covered, picture);

  @override
  String toString() => 'RecordRoundPlace($picture in $box)';
}

/// The picture of a round video at one instant: how long ago each thing
/// began. A [RecordRoundFrame] is a pure function of this, a
/// [RecordRoundSpec] and a [RecordRoundPlace].
@immutable
final class RecordRoundMoment {
  /// Creates a moment.
  const RecordRoundMoment({
    this.isShown = true,
    this.age = Duration.zero,
    this.elapsed = Duration.zero,
    this.longest,
    this.seenFor,
    this.flippedFor,
    this.clock = Duration.zero,
    this.light = 0,
    this.isFinished = false,
    this.leaving,
    this.leftFor = Duration.zero,
    this.waitedFor = Duration.zero,
    this.landingFor,
    this.target,
    this.flies = true,
    this.isMirrored = false,
  });

  /// Nothing is recorded and nothing leaves.
  static const RecordRoundMoment none = RecordRoundMoment(isShown: false);

  /// Whether there is anything to draw.
  final bool isShown;

  /// Since it came.
  final Duration age;

  /// How long it is recorded.
  final Duration elapsed;

  /// How long it may be, which fills the ring; null for any length.
  final Duration? longest;

  /// Since the camera's picture can be seen; null while it cannot.
  final Duration? seenFor;

  /// Since the camera was changed; null when it was not.
  final Duration? flippedFor;

  /// What the light over the cover runs by.
  final Duration clock;

  /// How bright the screen is as the light of a front camera, 0 to 1.
  final double light;

  /// Whether the recording is over and the take is shown.
  final bool isFinished;

  /// How it left; null while it is there.
  final RecordLeaving? leaving;

  /// Since it left.
  final Duration leftFor;

  /// Since it was taken over by whoever sends it, and a row is waited for.
  final Duration waitedFor;

  /// Since the row it flies into was there; null while there is none.
  final Duration? landingFor;

  /// Where the picture of that row is.
  final Rect? target;

  /// Whether one that is sent flies into its row; otherwise it leaves as any
  /// other.
  final bool flies;

  /// Whether the row of the composer runs from right to left.
  final bool isMirrored;

  /// How long it was on its way in: it stops coming once it goes. One that is
  /// sent comes all the way and waits for its row.
  Duration get cameFor => switch (leaving) {
    null || RecordLeaving.sent => age,
    RecordLeaving.cancelled ||
    RecordLeaving.takenBack ||
    RecordLeaving.kept => _after(age, leftFor),
  };
}

/// Where the picture is and how much of each of its parts is there.
@immutable
final class RecordRoundFrame {
  /// A frame with every value given.
  const RecordRoundFrame({
    required this.picture,
    required this.alpha,
    required this.veil,
    required this.ring,
    required this.sweep,
    required this.buttons,
    required this.turn,
    required this.cover,
    required this.sheen,
    required this.flight,
    required this.arrival,
    required this.light,
    required this.scale,
    required this.isOver,
  });

  /// The frame of [spec] at [moment], at rest in [place].
  factory RecordRoundFrame.at(
    RecordRoundMoment moment,
    RecordRoundSpec spec,
    RecordRoundPlace place,
  ) {
    final motion = spec.motion;
    final came = RecordMoment.progressOf(motion.enter, moment.cameFor);
    final rest = place.picture;

    var alpha = motion.enterFades ? came : 1.0;
    var scale = _mix(motion.enterScale, 1, came);
    var shift = Offset(0, place.box.height * motion.enterShift * (1 - came));
    var buttons = came;
    var ring = 1.0;
    var flight = 0.0;
    var arrival = 0.0;
    var isOver = false;
    Rect? flown;

    void goes(double gone) {
      final aside = motion.leaveAside;
      final goesAside =
          moment.leaving == RecordLeaving.cancelled &&
          aside != null &&
          moment.elapsed > motion.asideAfter;
      final x = goesAside ? aside - rest.center.dx : 0.0;
      alpha *= 1 - gone;
      buttons *= 1 - gone;
      scale = _mix(scale, motion.leaveScale, gone);
      shift = Offset(
        (moment.isMirrored ? -x : x) * gone,
        _mix(shift.dy, place.box.height * motion.leaveShift, gone),
      );
      isOver = gone >= 1;
    }

    final fly = motion.flight;
    final target = moment.target;
    final landing = moment.landingFor;
    switch (moment.leaving) {
      case null:
        break;
      case RecordLeaving.sent when fly != null && moment.flies:
        if (landing != null && target != null) {
          final share = RecordMoment.shareOf(fly.duration, landing);
          flight = fly.verticalCurve.transform(share);
          final from = _scaled(rest, scale).shift(shift);
          // The size goes with the way up: with two curves the box is no
          // square on its way.
          final way = fly.rectAt(from, target, share);
          flown = Rect.fromLTWH(way.left, way.top, way.height, way.height);
          alpha = _mix(alpha, 1, flight);
          ring = 1 - flight;
          buttons *= 1 - flight;
          arrival = RecordMoment.shareOf(motion.arrival, landing);
          final faded = RecordMoment.progressOf(
            motion.landed,
            _after(landing, fly.duration),
          );
          alpha *= 1 - faded;
          isOver = faded >= 1;
        } else {
          final gone = RecordMoment.progressOf(
            motion.giveUp,
            _after(moment.waitedFor, motion.rowWait),
          );
          alpha *= 1 - gone;
          buttons *= 1 - gone;
          scale *= _mix(1, motion.giveUpScale, gone);
          isOver = gone >= 1;
        }
      case RecordLeaving.sent ||
          RecordLeaving.cancelled ||
          RecordLeaving.takenBack ||
          RecordLeaving.kept:
        goes(RecordMoment.progressOf(motion.leave, moment.leftFor));
    }

    final unveiled = moment.leaving == null
        ? 0.0
        : RecordMoment.progressOf(motion.unveil, moment.leftFor);
    final cover = switch (moment.seenFor) {
      null => 1.0,
      final seen => 1 - RecordMoment.progressOf(motion.uncover, seen),
    };
    return RecordRoundFrame(
      picture: flown ?? _scaled(rest, scale).shift(shift),
      alpha: alpha,
      veil: spec.isVeiled
          ? RecordMoment.progressOf(motion.veil, moment.cameFor) *
                (1 - unveiled)
          : 0,
      ring: ring,
      sweep: switch (moment.longest) {
        final longest? => RecordMoment.shareOf(longest, moment.elapsed),
        null => 0,
      },
      buttons: buttons,
      turn: _turn(moment, motion.flip),
      cover: cover,
      sheen: cover > 0 ? _sheen(moment, spec, rest.width) : null,
      flight: flight,
      arrival: arrival,
      light: moment.leaving == null
          ? moment.light
          : moment.light *
                (1 - RecordMoment.progressOf(motion.leave, moment.leftFor)),
      scale: rest.width <= 0
          ? 0
          : (flown?.width ?? rest.width * scale) / rest.width,
      isOver: isOver && (!spec.isVeiled || unveiled >= 1),
    );
  }

  static Rect _scaled(Rect rect, double scale) => Rect.fromCenter(
    center: rect.center,
    width: rect.width * scale,
    height: rect.height * scale,
  );

  // Half around, and at the edge over to the other side: the picture is never
  // seen from behind.
  static double _turn(RecordRoundMoment moment, MotionSpec? flip) {
    final since = moment.flippedFor;
    if (flip == null || since == null) return 0;
    final t = RecordMoment.progressOf(flip, since);
    return (t < 0.5 ? t : t - 1) * 180;
  }

  static double? _sheen(
    RecordRoundMoment moment,
    RecordRoundSpec spec,
    double width,
  ) {
    final run = spec.motion.sheen;
    final whole = run + spec.motion.sheenRest;
    if (spec.sheenWidth <= 0 ||
        run <= Duration.zero ||
        moment.elapsed > Duration.zero ||
        moment.isFinished) {
      return null;
    }
    final at = Duration(
      microseconds: moment.clock.inMicroseconds % whole.inMicroseconds,
    );
    if (at >= run) return null;
    return (width + 2 * spec.sheenWidth) * RecordMoment.shareOf(run, at) -
        spec.sheenWidth;
  }

  /// The circle.
  final Rect picture;

  /// The opacity of the circle and its ring.
  final double alpha;

  /// How dark the chat is behind it.
  final double veil;

  /// How much of the ring is there.
  final double ring;

  /// How far the ring is filled, clockwise from the top.
  final double sweep;

  /// The opacity of the buttons of the camera.
  final double buttons;

  /// How far the picture is turned around its upright middle, in degrees.
  final double turn;

  /// How much of the cover is there.
  final double cover;

  /// Where the light over the cover begins, from the left of a circle at
  /// rest; null while there is none.
  final double? sheen;

  /// How far it has flown into its row.
  final double flight;

  /// How much of the row's own picture is over it.
  final double arrival;

  /// How bright the screen is as a light.
  final double light;

  /// How large the circle is, 1 at rest.
  final double scale;

  /// Whether what left is gone.
  final bool isOver;

  /// The radius of the ring.
  double ringRadius(RecordRoundSpec spec) =>
      picture.width / 2 + spec.ringOffset * scale;
}
