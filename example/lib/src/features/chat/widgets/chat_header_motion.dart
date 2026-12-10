import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How the chat's header moves between its modes: the chat, the search and
/// the message selection.
///
/// The header keeps its three pills (back, middle, end) in every mode; what
/// changes is what they hold and how wide the middle and the end ones are.
abstract final class ChatHeaderMotion {
  /// The search coming in or going: the title fades out to 0.95 of its
  /// size, the middle pill widens to the whole bar and the end pill narrows
  /// to nothing as it fades. 320 ms, ease out quint.
  static const MotionSpec search = MotionSpec(
    Duration(milliseconds: 320),
    Curves.easeOutQuint,
  );

  /// The search field fading in over the middle pill as the end pill's
  /// buttons fade away, and back. 150 ms, accelerating then decelerating.
  static const MotionSpec searchField = MotionSpec(
    Duration(milliseconds: 150),
    AccelerateDecelerateCurve.instance,
  );

  /// The selection mode coming in or going: the count and its actions fade
  /// in as the title and the chat's buttons fade out (to 0.95 of the
  /// title's size). 200 ms, accelerating then decelerating.
  static const MotionSpec selection = MotionSpec(
    Duration(milliseconds: 200),
    AccelerateDecelerateCurve.instance,
  );

  /// The back arrow turning into the selection's X, and back. 300 ms,
  /// decelerating.
  static const MotionSpec backMorph = MotionSpec(
    Duration(milliseconds: 300),
    Curves.decelerate,
  );

  /// The selection's actions growing from a tenth of their height as the
  /// mode comes in, all together. 250 ms, accelerating then decelerating.
  static const MotionSpec actionsRise = MotionSpec(
    Duration(milliseconds: 250),
    AccelerateDecelerateCurve.instance,
  );

  /// The height the actions rise from, as a fraction of theirs.
  static const double actionsRiseFrom = 0.1;

  /// The end pill's width following its buttons: on a mode change, and
  /// when an action comes or goes. 320 ms, ease out quint.
  static const MotionSpec endPillWidth = MotionSpec(
    Duration(milliseconds: 320),
    Curves.easeOutQuint,
  );

  /// An action that comes or goes with the selection: it fades, and the
  /// others move over, each part 380 ms on ease out quint.
  static const MotionSpec actionChange = MotionSpec(
    Duration(milliseconds: 380),
    Curves.easeOutQuint,
  );

  /// How long a part of an action's change waits: a new action fades in
  /// once the others have moved aside for this long, and the others close
  /// up over a leaving one once it has faded for this long.
  static const Duration actionChangeDelay = Duration(milliseconds: 300);

  /// The title's size at the end of its fade.
  static const double titleFadeScale = 0.95;

  /// The count's words rolling: a changed run of words slides down 0.3 of
  /// the font size as it fades out, the new one slides down from as far
  /// above as it fades in, all parts together. 320 ms, ease out quint.
  static const ChromeRollingMotion countRoll = ChromeRollingMotion.standard;

  /// The width the count's words are laid out at; past the room the header
  /// gives them they fade out.
  static const double countLayoutWidth = 300;

  /// The search field's clear button coming or going: it fades and grows,
  /// turning from 45 degrees. 180 ms, decelerating.
  static const MotionSpec clearButton = MotionSpec(
    Duration(milliseconds: 180),
    Curves.decelerate,
  );

  /// The search panel taking the composer's place, and back: a cross-fade.
  /// 240 ms, decelerating.
  static const MotionSpec searchPanel = MotionSpec(
    Duration(milliseconds: 240),
    Curves.decelerate,
  );

  /// The search panel's line ("3 of 12") rolling as its words change: 0.25
  /// of the font size, 280 ms, ease out quint, the parts rolling in a wave
  /// one font size wide from the line's start.
  static const ChromeRollingMotion searchCountRoll = ChromeRollingMotion(
    MotionSpec(Duration(milliseconds: 280), Curves.easeOutQuint),
    distance: 0.25,
    wave: 1,
  );
}

/// The end of an action's change, 0 to 1 over its whole span
/// ([ChatHeaderMotion.actionChangeDelay] plus
/// [ChatHeaderMotion.actionChange]): how visible the action is and how much
/// room it takes.
@immutable
final class ChatHeaderActionChange {
  const ChatHeaderActionChange._({required this.opacity, required this.room});

  /// An action that is coming, [t] into its change: the others move aside
  /// first, then it fades in.
  factory ChatHeaderActionChange.coming(double t) {
    final (first, second) = _parts(t);
    return ChatHeaderActionChange._(opacity: second, room: first);
  }

  /// An action that is going, [t] into its change: it fades out first, then
  /// the others close up over it.
  factory ChatHeaderActionChange.going(double t) {
    final (first, second) = _parts(t);
    return ChatHeaderActionChange._(opacity: 1 - first, room: 1 - second);
  }

  /// The whole span of a change.
  static Duration get span =>
      ChatHeaderMotion.actionChangeDelay +
      ChatHeaderMotion.actionChange.duration;

  /// How visible the action is.
  final double opacity;

  /// The fraction of its width the action takes in the row.
  final double room;

  // The first part runs from the start, the second after the delay; each
  // eased over the change's own length.
  static (double, double) _parts(double t) {
    final spanMs = span.inMicroseconds / 1000;
    final ms = t.clamp(0.0, 1.0) * spanMs;
    final length = ChatHeaderMotion.actionChange.duration.inMicroseconds / 1000;
    final delay = ChatHeaderMotion.actionChangeDelay.inMicroseconds / 1000;
    final curve = ChatHeaderMotion.actionChange.curve;
    double part(double from) =>
        curve.transform(((ms - from) / length).clamp(0.0, 1.0));
    return (part(0), part(delay));
  }
}
