import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Curve;
import 'package:mpx_core/mpx_core.dart' show RecordKind;

/// How a recording left the control.
enum RecordLeaving {
  /// It is being sent.
  sent,

  /// It was thrown away.
  cancelled,

  /// It had hardly begun: the control goes the way it came.
  takenBack,

  /// It goes on as something else: the preview.
  kept,
}

/// The record control at one instant: how long ago each thing began and how
/// far the finger is. Every frame of the skin is a pure function of this and
/// a [ChatRecordStyle].
@immutable
final class RecordMoment {
  /// Creates a moment.
  const RecordMoment({
    this.isShown = true,
    this.kind = RecordKind.voice,
    this.age = Duration.zero,
    this.lockedFor,
    this.cancel = 0,
    this.lift = 0,
    this.lockShown = 1,
    this.level = 0,
    this.isOutside = false,
    this.paused = 0,
    this.isResumed = false,
    this.isFlying = false,
    this.goesIn,
    this.rowWidth = double.infinity,
    this.clock = Duration.zero,
    this.leaving,
    this.leftFor = Duration.zero,
  });

  /// Nothing is recorded and nothing leaves.
  static const RecordMoment none = RecordMoment(isShown: false, lockShown: 0);

  /// Whether there is anything to draw.
  final bool isShown;

  /// What is recorded.
  final RecordKind kind;

  /// Since the control came.
  final Duration age;

  /// Since the recording was locked; null while it is held.
  final Duration? lockedFor;

  /// How far the slide to cancel is, or was where the press ended, 0 to 1.
  final double cancel;

  /// How far the slide up is, or was where the lock closed, 0 to 1.
  final double lift;

  /// How much of the lock is there: a slide to cancel hides it, 0 to 1.
  final double lockShown;

  /// How loud it is, eased, 0 to 1.
  final double level;

  /// Whether letting go now would cancel.
  final bool isOutside;

  /// How far the control has come to show a recording that stands still.
  final double paused;

  /// Whether the recording went on from its preview: the pill over the button
  /// is there already.
  final bool isResumed;

  /// Whether the circle of a sent recording goes into its row: it is drawn by
  /// the flight then, and the rest leaves faster.
  final bool isFlying;

  /// In what time a sent one's circle goes, from the start on: its row is there
  /// and nothing flies. Null for the look's own way.
  final Duration? goesIn;

  /// How wide the row is that the button slides over.
  final double rowWidth;

  /// What the endless motions run by.
  final Duration clock;

  /// How the recording left; null while it is there.
  final RecordLeaving? leaving;

  /// Since it left.
  final Duration leftFor;

  /// How long the control was on its way in: one that is taken back stops
  /// coming.
  Duration get cameFor => switch (leaving) {
    RecordLeaving.takenBack when age > leftFor => age - leftFor,
    RecordLeaving.takenBack => Duration.zero,
    _ => age,
  };

  /// How far the control was taken back, 0 to 1.
  double takenBackIn(RecordMotion motion) => leaving == RecordLeaving.takenBack
      ? progressOf(motion.takeBack, leftFor)
      : 0;

  /// Whether the recording goes on by itself.
  bool get isLocked => lockedFor != null;

  /// How much of the way to the cancel is left: 1 at rest, 0 where the slide
  /// cancels. A locked recording goes back to 1.
  double slideIn(RecordMotion motion) => switch (lockedFor) {
    null => 1 - cancel,
    final locked => 1 - cancel * (1 - progressOf(motion.slideBack, locked)),
  };

  /// How far the words have become the cancel action.
  double toCancelIn(RecordMotion motion) => switch (lockedFor) {
    null => 0,
    final locked => progressOf(motion.toCancel, locked),
  };

  /// How far [spec] is, [time] after it began, on its curve.
  static double progressOf(MotionSpec spec, Duration time) =>
      _on(spec.curve, shareOf(spec.duration, time));

  /// Which share of [duration] has passed in [time], 0 to 1.
  static double shareOf(Duration duration, Duration time) {
    if (time <= Duration.zero && duration > Duration.zero) return 0;
    if (time >= duration) return 1;
    return time.inMicroseconds / duration.inMicroseconds;
  }

  /// A smooth step from 0 at [from] to 1 at [to].
  static double smooth(double from, double to, double x) {
    final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static double _on(Curve curve, double t) => switch (t) {
    <= 0 => 0,
    >= 1 => 1,
    _ => curve.transform(t),
  };
}

/// The recorded take that waits, at one instant.
@immutable
final class RecordPreviewMoment {
  /// Creates a moment.
  const RecordPreviewMoment({
    this.isShown = true,
    this.kind = RecordKind.voice,
    this.age = Duration.zero,
    this.wasRecorded = false,
    this.canRecordOn = false,
    this.leaving,
    this.leftFor = Duration.zero,
  });

  /// No take waits and none leaves.
  static const RecordPreviewMoment none = RecordPreviewMoment(isShown: false);

  /// Whether there is one.
  final bool isShown;

  /// What was recorded.
  final RecordKind kind;

  /// Since it came.
  final Duration age;

  /// Whether it was recorded just now, and not kept from before.
  final bool wasRecorded;

  /// Whether the recording can go on after it.
  final bool canRecordOn;

  /// How it left; null while it waits.
  final RecordLeaving? leaving;

  /// Since it left.
  final Duration leftFor;

  /// Whether it is there to be touched.
  bool get isWaiting => isShown && leaving == null;
}
