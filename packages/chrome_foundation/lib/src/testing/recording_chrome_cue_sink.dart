import 'package:chrome_foundation/src/cue/chrome_cue.dart';
import 'package:chrome_foundation/src/cue/chrome_cue_sink.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';

/// A cue sink that plays nothing and remembers what it was given, in order.
/// Bind it with `ChromeCues.bind(ChromeCues(sink: sink))` and undo that with
/// `ChromeCues.unbind` in the test's tear down.
final class RecordingChromeCueSink implements ChromeCueSink {
  /// Every moment that had something to play, with what it had.
  final List<(ChromeMoment, ChromeCue)> played = [];

  /// The moments of [played].
  List<ChromeMoment> get moments => [for (final (moment, _) in played) moment];

  /// The haptics of [played].
  List<ChromeHapticKind> get haptics => [
    for (final (_, cue) in played) ?cue.haptic,
  ];

  /// The sounds of [played].
  List<ChromeSoundSlot> get sounds => [
    for (final (_, cue) in played) ?cue.sound,
  ];

  @override
  void play(ChromeMoment moment, ChromeCue cue) => played.add((moment, cue));
}
