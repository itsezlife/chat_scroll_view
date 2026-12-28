import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaSendFlightPolicy;

/// Where a sent recording is on its way into its row.
enum RecordFlight {
  /// Nothing is on its way: every row shows itself.
  none,

  /// The recording was sent and its row is waited for. The row leaves out
  /// what flies, and calls [RecordFlyer.land] once it has its place.
  waiting,

  /// It flies; the row still leaves its own out.
  flying,

  /// It is over the row, which shows itself now; the flown one fades off it.
  landed,
}

/// What a sent recording flies from: the circle of a voice message
/// (`ChatRecordSkin`) or the picture of a round video
/// (`ChatRecordRoundSkin`).
///
/// The host asks [startFlight] as it hands the take on, and gives the answer
/// to its outgoing message as the send origin; the row that finds an origin
/// is the one that calls [land]. `ChatRecordLanding` does it for a row.
abstract interface class RecordFlyer implements Listenable {
  /// Where it is.
  ValueListenable<RecordFlight> get flight;

  /// The recording is being sent, and a row will come for it: where in the
  /// window it is let go. Null where nothing flies: the look has no flight,
  /// there is no motion, or the recording was sent from its preview.
  Rect? startFlight();

  /// The row of the recording that was sent is there: [target] tells where
  /// its control or its picture is, in the window, as often as it is asked.
  ///
  /// The first row counts; without a flight that waits nothing happens. Where
  /// the row is too far to fly to ([flies]) the recording leaves by itself, at
  /// once. [color] is what the flying circle turns into.
  void land(Rect? Function() target, {bool flies = true, Color? color});

  /// Where the row's own control flies along, in the window, and how much of
  /// it there is; null where the row shows nothing until it has landed.
  ({Rect rect, double shown})? get arriving;
}

/// How the circle of a sent voice message flies into its row.
@immutable
final class RecordFlightSpec {
  /// Creates a spec.
  const RecordFlightSpec({
    this.path = const MediaSendFlightPolicy(
      duration: Duration(milliseconds: 220),
      horizontalCurve: Cubic(0.23, 1, 0.32, 1),
      verticalCurve: Cubic(0.25, 0.1, 0.25, 1),
    ),
    this.wait = const Duration(milliseconds: 200),
    this.wavesGone = 0.6,
    this.unflown = const Duration(milliseconds: 220),
  });

  /// Android.
  static const RecordFlightSpec android = RecordFlightSpec();

  /// iOS: the way every sent item takes there.
  static const RecordFlightSpec ios = RecordFlightSpec(
    path: MediaSendFlightPolicy.ios(),
    unflown: null,
  );

  /// Its time, and the curves along the row and up. The size goes with the way
  /// up. The same as an attached picture's.
  final MediaSendFlightPolicy path;

  /// How long the control waits for a row; without one it leaves by itself.
  final Duration wait;

  /// When the waves are gone, as a share.
  final double wavesGone;

  /// In what time the circle goes where its row is there but too far to fly to;
  /// null as it goes without a flight at all.
  final Duration? unflown;

  /// A copy with the given values replaced.
  RecordFlightSpec copyWith({
    MediaSendFlightPolicy? path,
    Duration? wait,
    double? wavesGone,
    Duration? unflown,
  }) => RecordFlightSpec(
    path: path ?? this.path,
    wait: wait ?? this.wait,
    wavesGone: wavesGone ?? this.wavesGone,
    unflown: unflown ?? this.unflown,
  );

  @override
  bool operator ==(Object other) =>
      other is RecordFlightSpec &&
      other.path == path &&
      other.wait == wait &&
      other.wavesGone == wavesGone &&
      other.unflown == unflown;

  @override
  int get hashCode => Object.hash(path, wait, wavesGone, unflown);
}

/// The circle at one instant of its flight.
@immutable
final class RecordFlightFrame {
  /// A frame with every value given.
  const RecordFlightFrame({
    required this.centre,
    required this.radius,
    required this.arrived,
    required this.waves,
    required this.glyph,
    required this.isOver,
  });

  /// The frame of [spec], [time] after the row was there, on the way of the
  /// circle [from] to the control [to].
  factory RecordFlightFrame.at(
    Duration time,
    RecordFlightSpec spec, {
    required Rect from,
    required Rect to,
  }) {
    final p = RecordMoment.shareOf(spec.path.duration, time);
    final rect = spec.path.rectAt(from, to, p);
    return RecordFlightFrame(
      centre: rect.center,
      // Up and down only: with two curves the box is no square on its way.
      radius: rect.height / 2,
      arrived: spec.path.verticalCurve.transform(p),
      waves: spec.wavesGone <= 0 ? 0 : (1 - p / spec.wavesGone).clamp(0.0, 1.0),
      glyph: 1 - p,
      isOver: p >= 1,
    );
  }

  /// The middle of the circle.
  final Offset centre;

  /// Its radius.
  final double radius;

  /// How far it has become the row's control: its colour, and the control's
  /// opacity.
  final double arrived;

  /// The scale of the waves around it.
  final double waves;

  /// The opacity of the send glyph, which stays behind.
  final double glyph;

  /// Whether it is there.
  final bool isOver;

  /// The circle's box.
  Rect get rect => Rect.fromCircle(center: centre, radius: radius);
}

/// The place in the row a recording flies to, read again each time it is asked
/// for: the list may have moved it since the frame began.
final class RecordRowTarget {
  Rect? Function()? _read;

  /// The place now; where it was last once the row is gone, and null before one
  /// is there.
  Rect? get rect => _rect = _read?.call() ?? _rect;
  Rect? _rect;

  /// Takes [target]; false when it has no place, and then nothing is kept.
  bool take(Rect? Function() target) {
    final rect = target();
    if (rect == null) return false;
    _read = target;
    _rect = rect;
    return true;
  }

  /// Lets go of the row.
  void clear() {
    _read = null;
    _rect = null;
  }
}
