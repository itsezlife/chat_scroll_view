import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

// The composer's own button rests at the origin of every frame here; x grows
// towards the end of the row and y down. Where a layout runs from right to
// left the painters mirror x.

double _mix(double a, double b, double t) => a + (b - a) * t;

Duration _after(Duration time, Duration delay) =>
    time > delay ? time - delay : Duration.zero;

/// Where the circle, its glyph and its waves are.
@immutable
final class RecordCircleFrame {
  /// A frame with every value given.
  const RecordCircleFrame({
    required this.centre,
    required this.radius,
    required this.alpha,
    required this.waveScale,
    required this.toSend,
    required this.sendScale,
    required this.isOutside,
  });

  /// The frame of [style] at [moment].
  factory RecordCircleFrame.at(RecordMoment moment, ChatRecordStyle style) {
    final spec = style.circle;
    final motion = style.motion;
    final came = scaleIn(moment, style);
    final slide = spec.warnsOutside ? 1.0 : moment.slideIn(motion);
    final slideScale = _mix(spec.slideScale, 1, slide);
    final (:grown, :gone, :fade) = _leave(moment, style);

    var radius =
        (spec.radius + spec.levelGrowth * moment.level) * came * slideScale;
    radius = (radius + spec.leaveGrowth * grown) * (1 - gone);

    final way = math.min(spec.slideShare * moment.rowWidth, spec.slideLimit);
    final lift = switch (moment.lockedFor) {
      null => moment.lift,
      final locked =>
        moment.lift *
            (1 -
                RecordMoment.progressOf(
                  motion.settle,
                  _after(locked, motion.settleDelay),
                )),
    };

    final wavesIn = motion.wavesEnter.curve.transform(
      0.5 + RecordMoment.shareOf(motion.wavesEnter.duration, moment.age) / 2,
    );
    final hasWaves =
        slide > 0 &&
        gone < 0.4 &&
        moment.leaving != RecordLeaving.cancelled &&
        moment.leaving != RecordLeaving.takenBack &&
        moment.paused < 1;

    final toSend = switch (moment.lockedFor) {
      null => 0.0,
      final locked => RecordMoment.progressOf(motion.iconSwap, locked),
    };
    final large =
        ((radius - spec.sendIconRest) /
                math.max(1, spec.radius - spec.sendIconRest))
            .clamp(0.0, 1.0);

    return RecordCircleFrame(
      centre: Offset(
        way.isFinite
            ? -way * (1 - slide) * (spec.shrinksShift ? slideScale : 1)
            : 0,
        -spec.lift * lift,
      ),
      radius: math.max(0, radius),
      alpha: fade,
      waveScale: hasWaves
          ? came * math.min(1, slide / 0.7) * wavesIn * (1 - grown)
          : 0,
      toSend: toSend,
      sendScale: 1 + spec.sendIconGrowth * large,
      isOutside: spec.warnsOutside && moment.isOutside && !moment.isLocked,
    );
  }

  /// How large the control is on its way in, 1 once it is there.
  static double scaleIn(RecordMoment moment, ChatRecordStyle style) {
    final spec = style.circle;
    final x = _mix(
      spec.enterScale,
      1,
      RecordMoment.progressOf(style.motion.enter, moment.cameFor) *
          (1 - moment.takenBackIn(style.motion)),
    );
    if (spec.bump == 0) return x;
    return switch (x) {
      <= 0.5 => x / 0.5,
      <= 0.75 => 1 - (x - 0.5) / 0.25 * spec.bump,
      _ => 1 - spec.bump + (x - 0.75) / 0.25 * spec.bump,
    };
  }

  static ({double grown, double gone, double fade}) _leave(
    RecordMoment moment,
    ChatRecordStyle style,
  ) {
    final motion = style.motion;
    switch (moment.leaving) {
      case null:
        return (grown: 0, gone: 0, fade: 1);
      case RecordLeaving.sent:
        final split = style.circle.leaveSplit;
        final t = RecordMoment.shareOf(motion.leave, moment.leftFor);
        // Without a circle to wait for the lock goes from the start on.
        final goesIn = moment.isFlying
            ? style.flight?.path.duration ?? motion.leave
            : moment.goesIn;
        final late = goesIn != null
            ? RecordMoment.shareOf(goesIn, moment.leftFor)
            : split >= 1
            ? 0.0
            : ((t - split) / (1 - split)).clamp(0.0, 1.0);
        return (
          grown: split <= 0
              ? 1
              : Curves.easeInOut.transform(math.min(1, t / split)),
          gone: Curves.easeInOut.transform(late),
          fade: 1 - late,
        );
      case RecordLeaving.cancelled when motion.cancel == RecordCancelForm.dust:
        // The grains take its place at once.
        return (grown: 0, gone: 1, fade: 0);
      case RecordLeaving.takenBack:
        // It shrinks as it grew; one that never was nothing fades too.
        final back = moment.takenBackIn(motion);
        return (
          grown: 0,
          gone: 0,
          fade: style.circle.enterScale > 0 ? 1 - back : 1,
        );
      case RecordLeaving.cancelled || RecordLeaving.kept:
        final t = RecordMoment.progressOf(motion.cancelLeave, moment.leftFor);
        return (grown: 0, gone: t, fade: 1 - t);
    }
  }

  /// The middle of the circle.
  final Offset centre;

  /// The radius of the circle.
  final double radius;

  /// The opacity of the circle and its glyph.
  final double alpha;

  /// The scale of the waves before their own; 0 for none.
  final double waveScale;

  /// How far the glyph of the kind has become the send glyph.
  final double toSend;

  /// The scale of the send glyph.
  final double sendScale;

  /// Whether the circle warns that letting go cancels.
  final bool isOutside;
}

/// The lock: its pill, the glyph as it closes and turns into the pause, and
/// the arrow under it.
@immutable
final class RecordLockFrame {
  /// A frame with every value given.
  const RecordLockFrame({
    required this.pill,
    required this.scale,
    required this.origin,
    required this.alpha,
    required this.body,
    required this.bodyDrop,
    required this.turn,
    required this.morph,
    required this.keyhole,
    required this.gap,
    required this.outerRadius,
    required this.innerRadius,
    required this.shackleTop,
    required this.shackleAlpha,
    required this.shackleTurn,
    required this.shackleRight,
    required this.shackleLeft,
    required this.chevronAlpha,
    required this.chevronY,
    required this.paused,
    required this.isPause,
  });

  /// The frame of [spec], a lock of [style], at [moment].
  factory RecordLockFrame.at(
    RecordMoment moment,
    ChatRecordStyle style,
    RecordLockSpec spec,
  ) {
    final motion = style.motion;
    final arrived = moment.isResumed
        ? 1.0
        : RecordMoment.progressOf(motion.enter, moment.cameFor) *
              (1 - moment.takenBackIn(motion));
    final came = moment.isResumed
        ? 1.0
        : RecordCircleFrame.scaleIn(moment, style);
    final (:grown, :gone, :fade) = RecordCircleFrame._leave(moment, style);
    final isSent = moment.leaving == RecordLeaving.sent;

    // How far the finger holds the lock up: once it is shut, it goes down.
    final double up;
    final double length;
    final double snap;
    final double top;
    switch (moment.lockedFor) {
      case null:
        up = spec.liftAt(moment.lift);
        snap = 0;
        top = _mix(spec.heldTop, spec.liftedTop, up);
        length = _mix(spec.heldLength, spec.lockedLength, up);
      case final locked:
        snap = RecordMoment.progressOf(motion.snap, locked);
        up = spec.liftAt(
          moment.lift *
              (1 -
                  RecordMoment.progressOf(
                    motion.settle,
                    _after(locked, motion.settleDelay),
                  )),
        );
        top = _mix(spec.lockedTop, spec.liftedTop, up);
        length = spec.lockedLength;
    }
    final down = 1 - up;
    final isShut = moment.isLocked;
    final toPause = isShut ? down : 0.0;

    // Down behind the composer: on the way in and out, and under a slide.
    final sunk = isSent ? gone : 1 - arrived;
    final drop = math.min(
      spec.drop,
      spec.drop * sunk +
          (isSent ? spec.leaveDrop * grown * (1 - sunk) : 0) +
          spec.drop * (1 - moment.lockShown),
    );
    final pillTop = -top + spec.enterDrop * (1 - came) + drop;
    final pill = Rect.fromLTWH(-spec.width / 2, pillTop, spec.width, length);

    final g = spec.glyphScale;
    final bodyTop =
        pill.center.dy -
        spec.glyphDrop -
        (isShut ? 0 : spec.heldGlyphRise * down);
    final wide = 2 * (1 - toPause);
    final body = Rect.fromLTRB(
      -(6 + wide) * g,
      bodyTop - wide * g,
      (6 + wide) * g,
      bodyTop + (12 + wide) * g,
    );
    final turn =
        spec.tilt * up * (1 - snap) -
        spec.snapTilt * snap * (1 - math.min(down / 0.4, 1));

    final morph = Curves.easeInOut.transform(toPause.clamp(0.0, 1.0));
    final split = Curves.easeOut.transform(
      ((morph - 0.3) / 0.7).clamp(0.0, 1.0),
    );
    final hint = isShut || moment.leaving != null
        ? 0.0
        : ((down - 0.55) / 0.45).clamp(0.0, 1.0) * arrived.clamp(0.0, 1.0);
    final sway = swayAt(moment.clock, motion.sway);
    final raised = spec.shackleSway * hint * RecordMoment.smooth(-1, 1, sway);

    return RecordLockFrame(
      pill: pill,
      scale: math.max(0, arrived * (isSent ? 1 - gone : 1) * moment.lockShown),
      origin: Offset(0, bodyTop),
      alpha: isSent ? 1 : _cancelFade(moment, style),
      body: body,
      bodyDrop: 2 * up * g,
      turn: turn,
      morph: morph,
      keyhole: 2 * g * (1 - (morph / 0.4).clamp(0.0, 1.0)),
      gap: 1.66 * g * split,
      outerRadius: _mix(3, 1.5, morph) * g,
      innerRadius: 1.5 * g * split,
      shackleTop:
          body.top +
          (-6 - _mix(2, 1.5, down) + 11 * morph + 2 * snap - raised) * g,
      shackleAlpha: 1 - ((morph - 0.15) / 0.7).clamp(0.0, 1.0),
      shackleTurn: math.max(0, turn),
      shackleRight: (6 + 4 * (1 - morph) + raised) * g,
      shackleLeft: (4 + 4 * snap * up) * g,
      chevronAlpha: spec.chevron.isEmpty ? 0 : hint,
      chevronY: pill.bottom - spec.chevronInset - spec.chevronSway * sway,
      paused: toPause * moment.paused,
      isPause: isShut && toPause > 0.5 && moment.leaving == null,
    );
  }

  static double _cancelFade(RecordMoment moment, ChatRecordStyle style) =>
      switch (moment.leaving) {
        null => 1,
        RecordLeaving.takenBack => 1 - moment.takenBackIn(style.motion),
        RecordLeaving.kept =>
          1 - RecordMoment.progressOf(style.preview.pillLeave, moment.leftFor),
        _ =>
          1 - RecordMoment.progressOf(style.motion.cancelLeave, moment.leftFor),
      };

  /// The sway the arrows share at [clock]: from -1 to 1 and back in one
  /// [period], at an even speed.
  static double swayAt(Duration clock, Duration period) {
    if (period <= Duration.zero) return 0;
    final t =
        clock.inMicroseconds % period.inMicroseconds / period.inMicroseconds;
    return t < 0.5 ? -1 + 4 * t : 3 - 4 * t;
  }

  /// The pill behind the lock.
  final Rect pill;

  /// The scale of all of it around [origin].
  final double scale;

  /// See [scale].
  final Offset origin;

  /// The opacity of all of it.
  final double alpha;

  /// The body of the lock, which splits into the bars of the pause.
  final Rect body;

  /// How much lower the whole glyph stands.
  final double bodyDrop;

  /// How far the glyph leans, in degrees.
  final double turn;

  /// How far the lock has become the pause.
  final double morph;

  /// The radius of the keyhole.
  final double keyhole;

  /// Half the gap between the bars.
  final double gap;

  /// The radius of the body's outer corners.
  final double outerRadius;

  /// The radius of the corners at the gap.
  final double innerRadius;

  /// The top of the shackle's box.
  final double shackleTop;

  /// The opacity of the shackle.
  final double shackleAlpha;

  /// How much more the shackle leans, in degrees.
  final double shackleTurn;

  /// Where the right leg ends, from [shackleTop].
  final double shackleRight;

  /// Where the left leg ends, from [shackleTop].
  final double shackleLeft;

  /// The opacity of the arrow.
  final double chevronAlpha;

  /// The height of the arrow's point.
  final double chevronY;

  /// How far the pause has become the glyph of what goes on after a tap.
  final double paused;

  /// Whether a tap on the pill pauses.
  final bool isPause;
}

/// The dot, the time and the whole of the row.
@immutable
final class RecordRowFrame {
  /// A frame with every value given.
  const RecordRowFrame({
    required this.dotRadius,
    required this.dotAlpha,
    required this.glowRadius,
    required this.glowAlpha,
    required this.shift,
    required this.alpha,
    required this.timeScale,
  });

  /// The frame of [style] at [moment].
  factory RecordRowFrame.at(RecordMoment moment, ChatRecordStyle style) {
    final row = style.row;
    final motion = style.motion;
    final came = RecordMoment.progressOf(motion.rowEnter, moment.cameFor);
    final left = switch (moment.leaving) {
      null => 0.0,
      RecordLeaving.takenBack => motion.takesRowBack(moment.leftFor).row,
      RecordLeaving.kept => RecordMoment.progressOf(
        style.preview.binEnter,
        moment.leftFor,
      ),
      RecordLeaving.sent || RecordLeaving.cancelled => RecordMoment.progressOf(
        motion.rowLeave,
        moment.leftFor,
      ),
    };
    final becomesBin =
        moment.leaving == RecordLeaving.cancelled &&
        motion.cancel != RecordCancelForm.shrink;
    final breath = moment.paused > 0 || row.dotPeriod <= Duration.zero
        ? 1.0
        : 0.5 +
              0.5 *
                  math.cos(
                    2 *
                        math.pi *
                        moment.age.inMicroseconds /
                        row.dotPeriod.inMicroseconds,
                  );
    // Sent, the dot goes only as the button in its place comes back.
    final dotLeft = switch (moment.leaving) {
      RecordLeaving.sent => RecordMoment.progressOf(
        motion.buttonBack,
        _after(moment.leftFor, motion.buttonBackDelay),
      ),
      RecordLeaving.takenBack => moment.takenBackIn(motion),
      RecordLeaving.cancelled || RecordLeaving.kept || null => left,
    };
    final scale = becomesBin ? 0.0 : came * (1 - dotLeft);
    final radius = row.dotRadius * _mix(row.dotLowScale, 1, breath) * scale;
    final way = switch (moment.leaving) {
      RecordLeaving.sent => motion.rowSendShift,
      RecordLeaving.cancelled => motion.rowCancelShift,
      RecordLeaving.takenBack || RecordLeaving.kept || null => 0.0,
    };
    return RecordRowFrame(
      dotRadius: radius,
      dotAlpha: _mix(row.dotLowAlpha, 1, breath),
      glowRadius: radius * _mix(1.35, 1.75, breath),
      glowAlpha: row.dotGlow * breath,
      shift: motion.rowEnterShift * (1 - came) + way * left,
      alpha: (came * (1 - left)).clamp(0.0, 1.0),
      timeScale: moment.leaving == RecordLeaving.cancelled
          ? _mix(1, 0.94, left)
          : 1,
    );
  }

  /// The radius of the dot.
  final double dotRadius;

  /// The opacity of the dot.
  final double dotAlpha;

  /// The radius of the glow around it.
  final double glowRadius;

  /// The opacity of the glow.
  final double glowAlpha;

  /// How far the time and the words are from their place.
  final double shift;

  /// The opacity of the time and the words.
  final double alpha;

  /// The scale of the time.
  final double timeScale;
}

/// The words that tell to slide and the cancel action they become, in a room
/// that starts at 0.
@immutable
final class RecordHintFrame {
  /// A frame with every value given.
  const RecordHintFrame({
    required this.hintX,
    required this.hintY,
    required this.hintAlpha,
    required this.hintScale,
    required this.cancelX,
    required this.cancelY,
    required this.cancelAlpha,
    required this.cancelScale,
  });

  /// The frame of [style] at [moment] in a [room] this wide, for words
  /// [hintWidth] wide and an action [cancelWidth] wide. [wordAt] is where the
  /// action's word starts in the words, null where they lack it. The words of
  /// a [compact] window stand still.
  factory RecordHintFrame.at(
    RecordMoment moment,
    ChatRecordStyle style, {
    required double room,
    required double hintWidth,
    required double cancelWidth,
    double? wordAt,
    bool compact = false,
  }) {
    final row = style.row;
    final motion = style.motion;
    // Words that tell where to let go stay to be read there.
    final slide = row.form == RecordRowForm.release
        ? 1.0
        : moment.slideIn(motion);
    final to = moment.toCancelIn(motion);
    final sways = !compact && to == 0 && slide > 0.8;
    final sway = sways
        ? -row.hintSway * RecordLockFrame.swayAt(moment.clock, motion.sway)
        : 0.0;
    final hint = (room - hintWidth) / 2 + row.hintGap + sway * slide;
    final rest = (room - cancelWidth) / 2;
    final word = row.hintKeepsWord ? wordAt : null;
    final cancel = word == null ? rest : _mix(hint + word, rest, to);
    return RecordHintFrame(
      hintX:
          (word == null ? hint : cancel - word) -
          room * row.hintSlideShare * (1 - slide),
      hintY: word == null ? row.swapShift * to : 0,
      hintAlpha: ((1 - to) * slide).clamp(0.0, 1.0),
      hintScale: _mix(1, row.swapScale, to),
      cancelX: cancel,
      cancelY: word == null ? -row.swapShift * (1 - to) : 0,
      cancelAlpha: to.clamp(0.0, 1.0),
      cancelScale: _mix(row.swapScale, 1, to),
    );
  }

  /// Where the words start.
  final double hintX;

  /// How far below the middle the words are.
  final double hintY;

  /// The opacity of the words and their arrow.
  final double hintAlpha;

  /// The scale of the words.
  final double hintScale;

  /// Where the action starts.
  final double cancelX;

  /// How far below the middle the action is.
  final double cancelY;

  /// The opacity of the action.
  final double cancelAlpha;

  /// The scale of the action.
  final double cancelScale;
}

/// When the bin of a cancelled recording shuts and when it goes.
@immutable
final class RecordBinTimes {
  /// Creates the times, all since the cancel.
  const RecordBinTimes({
    this.shuts = const Duration(milliseconds: 300),
    this.isShut = const Duration(milliseconds: 450),
  });

  /// The lid starts to close.
  final Duration shuts;

  /// The lid is closed.
  final Duration isShut;

  Duration get _close => isShut - shuts < const Duration(milliseconds: 60)
      ? const Duration(milliseconds: 60)
      : isShut - shuts;

  /// The composer's own button starts to take the bin's place: before the lid
  /// is quite closed, so that it is one motion.
  Duration get swaps => shuts + _close * 0.7;

  /// The composer may have its row back: just before the lid closes.
  Duration get freesRow {
    final early = shuts - const Duration(milliseconds: 120);
    const least = Duration(milliseconds: 300);
    return early > least ? early : least;
  }

  /// Nothing of the bin is left.
  Duration endsWith(RecordMotion motion) => swaps + motion.binSwap;
}

/// The bin a cancelled recording goes into, around the dot's centre.
@immutable
final class RecordBinFrame {
  /// A frame with every value given.
  const RecordBinFrame({
    required this.dotRadius,
    required this.dotY,
    required this.dotAlpha,
    required this.dotDrain,
    required this.alpha,
    required this.scale,
    required this.lid,
    required this.lean,
    required this.outScale,
    required this.outTurn,
  });

  /// The frame of [style] [time] after the cancel, from a dot of
  /// [dotRadius], or from the bin itself where it [isThere] already.
  factory RecordBinFrame.at(
    Duration time,
    ChatRecordStyle style,
    RecordBinTimes times, {
    required double dotRadius,
    bool isThere = false,
  }) {
    final motion = style.motion;
    final t = isThere ? 1.0 : RecordMoment.shareOf(motion.binMorph, time);
    final e = Curves.easeOut.transform(t);
    final open = Curves.easeOut.transform(
      isThere
          ? RecordMoment.shareOf(const Duration(milliseconds: 160), time)
          : RecordMoment.shareOf(
              const Duration(milliseconds: 170),
              _after(time, const Duration(milliseconds: 60)),
            ),
    );
    final close = RecordMoment.shareOf(times._close, _after(time, times.shuts));
    final lean = open * (1 - (close / 0.8).clamp(0.0, 1.0));
    final swap = RecordMoment.shareOf(
      motion.binSwap,
      _after(time, times.swaps),
    );
    final turn = Curves.easeIn.transform((swap / 0.6).clamp(0.0, 1.0));
    final stays = 1 - RecordMoment.smooth(0.05, 0.55, swap);
    return RecordBinFrame(
      dotRadius: _mix(dotRadius, 1.5, e),
      dotY: 2 * e,
      dotAlpha: (1 - RecordMoment.smooth(0.25, 0.85, t)) * stays,
      dotDrain: math.min(1, t * 1.8),
      alpha: RecordMoment.smooth(0.05, 0.6, t) * stays,
      scale: _mix(0.45, 1, outBack(t)),
      lid: open * (1 - close),
      lean: motion.binTilt * lean * lean * (3 - 2 * lean),
      outScale: _mix(1, 0.55, turn),
      outTurn: motion.binTurn * turn,
    );
  }

  /// Past 1 by a little and back.
  static double outBack(double t) {
    final u = t.clamp(0.0, 1.0) - 1;
    return 1 + 2.1 * u * u * u + 1.1 * u * u;
  }

  /// How far above the bin's centre its mouth is.
  static const double mouth = 3;

  /// How far below its centre it leans about.
  static const double foot = 12;

  /// Where the mouth is from its place while the bin leans [degrees].
  static Offset mouthShift(double degrees) {
    final angle = degrees * math.pi / 180;
    const arm = foot + mouth;
    return Offset(arm * math.sin(angle), arm * (1 - math.cos(angle)));
  }

  /// The radius of what is left of the dot.
  final double dotRadius;

  /// How far below the centre it is.
  final double dotY;

  /// Its opacity.
  final double dotAlpha;

  /// How far its colour has become the bin's.
  final double dotDrain;

  /// The opacity of the bin.
  final double alpha;

  /// The scale of the bin as it grows out of the dot.
  final double scale;

  /// How far the lid is open.
  final double lid;

  /// How far the bin leans, in degrees.
  final double lean;

  /// The scale it goes with.
  final double outScale;

  /// How far it has turned as it goes, in degrees.
  final double outTurn;
}

/// One of the composer's own buttons while the control is there: hidden, and
/// coming back.
@immutable
final class RecordButtonFrame {
  /// A frame with every value given.
  const RecordButtonFrame({this.alpha = 1, this.scale = 1, this.turn = 0});

  /// The record button itself, which the circle stands in for.
  factory RecordButtonFrame.record(RecordMoment moment, ChatRecordStyle style) {
    if (!moment.isShown || !style.hasCircle) return const RecordButtonFrame();
    final motion = style.motion;
    switch (moment.leaving) {
      case null:
        return RecordButtonFrame(
          alpha: 1 - RecordMoment.progressOf(motion.rowEnter, moment.age),
        );
      case RecordLeaving.cancelled:
        final t = RecordMoment.progressOf(
          motion.cancelBack,
          _after(moment.leftFor, motion.cancelBackDelay),
        );
        return RecordButtonFrame(
          alpha: t,
          scale: _mix(motion.buttonBackScale, 1, t),
        );
      case RecordLeaving.takenBack:
        final came = RecordMoment.progressOf(motion.rowEnter, moment.cameFor);
        return RecordButtonFrame(
          alpha: _mix(1 - came, 1, moment.takenBackIn(motion)),
        );
      case RecordLeaving.sent || RecordLeaving.kept:
        return RecordButtonFrame(
          alpha: RecordMoment.progressOf(
            motion.buttonBack,
            _after(moment.leftFor, motion.buttonBackDelay),
          ),
        );
    }
  }

  /// The button at the row's start, whose place the dot takes: it turns in
  /// as the bin turns out.
  factory RecordButtonFrame.leading(
    RecordMoment moment,
    ChatRecordStyle style,
    RecordBinTimes times,
  ) {
    if (!moment.isShown) return const RecordButtonFrame();
    final motion = style.motion;
    if (moment.leaving == RecordLeaving.cancelled &&
        motion.cancel != RecordCancelForm.shrink) {
      final t = RecordMoment.shareOf(
        motion.binSwap,
        _after(moment.leftFor, times.swaps),
      );
      final k = ((t - 0.1) / 0.9).clamp(0.0, 1.0);
      return RecordButtonFrame(
        alpha: RecordMoment.smooth(0.12, 0.6, t),
        scale: _mix(0.55, 1, RecordBinFrame.outBack(k)),
        turn: -motion.binTurn * (1 - RecordMotion.quint.transform(k)),
      );
    }
    if (moment.leaving == null) {
      return RecordButtonFrame(
        alpha: 1 - RecordMoment.progressOf(motion.rowEnter, moment.age),
      );
    }
    if (moment.leaving == RecordLeaving.takenBack) {
      return RecordButtonFrame(
        alpha: motion.takesRowBack(moment.leftFor).field,
        scale: moment.takenBackIn(motion),
      );
    }
    final back = RecordMoment.progressOf(
      motion.buttonBack,
      _after(moment.leftFor, motion.buttonBackDelay),
    );
    return RecordButtonFrame(
      alpha: back,
      scale: moment.leaving == RecordLeaving.sent
          ? _mix(motion.leadingBackScale, 1, back)
          : 1,
    );
  }

  /// The composer's text, there again from when the row has gone.
  ///
  /// [freesRow] is when it goes, of a cancelled one; null for the stock time.
  factory RecordButtonFrame.field(
    RecordMoment moment,
    ChatRecordStyle style,
    RecordBinTimes times, {
    Duration? freesRow,
  }) {
    final motion = style.motion;
    return RecordButtonFrame(
      alpha: switch (moment.leaving) {
        RecordLeaving.cancelled => RecordMoment.progressOf(
          motion.fieldAfterCancel,
          _after(
            moment.leftFor,
            freesRow ??
                (motion.cancel == RecordCancelForm.shrink
                    ? motion.rowLeave.duration
                    : times.freesRow),
          ),
        ),
        RecordLeaving.sent => RecordMoment.progressOf(
          motion.fieldBack,
          _after(moment.leftFor, motion.fieldBackDelay),
        ),
        RecordLeaving.takenBack => motion.takesRowBack(moment.leftFor).field,
        RecordLeaving.kept || null => 1,
      },
    );
  }

  /// A degree of [turn] as an angle.
  static const double radians = math.pi / 180;

  /// Its opacity.
  final double alpha;

  /// Its scale.
  final double scale;

  /// How far it is turned, in degrees.
  final double turn;
}
