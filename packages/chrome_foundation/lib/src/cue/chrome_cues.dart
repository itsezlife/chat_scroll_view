import 'package:chrome_foundation/src/cue/chrome_cue.dart';
import 'package:chrome_foundation/src/cue/chrome_cue_sink.dart';
import 'package:chrome_foundation/src/cue/chrome_cue_table.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';
import 'package:flutter/foundation.dart';

/// The **cue door**: the one point the chat's short feedback goes through.
///
/// Code names a moment and nothing else:
///
/// ```dart
/// ChromeCues.play(ChromeMoment.rowHeld);
/// ```
///
/// The door looks it up in its [table], applies the row's guards to the
/// sound and gives what is left to its [sink]. It holds no switch: a host
/// that has one gates the sink.
///
/// The app has one door, reached from places with no build context. A host
/// binds its own once, as it starts, and before the first frame:
///
/// ```dart
/// ChromeCues.bind(ChromeCues(
///   sink: hostSink,
///   isRecording: () => arbiter.isRecording,
/// ));
/// ```
final class ChromeCues {
  /// A door. With no [table] it takes the preset of the platform it runs on;
  /// with no [isRecording] nothing ever records. [now] is a clock that never
  /// goes back, for tests.
  ChromeCues({
    ChromeCueTable? table,
    this.sink = const ChromeCueSink.system(),
    ValueGetter<bool>? isRecording,
    ValueGetter<Duration>? now,
  }) : _$table = table,
       _$isRecording = isRecording ?? _never,
       _$now = now ?? _elapsed;

  static ChromeCues _$bound = ChromeCues();

  /// The app's door.
  static ChromeCues get bound => _$bound;

  /// Makes [cues] the app's door.
  // Named as what it does, beside [unbind]; a setter would read as state.
  // ignore: use_setters_to_change_properties
  static void bind(ChromeCues cues) => _$bound = cues;

  /// Gives the app the default door back.
  static void unbind() => _$bound = ChromeCues();

  /// Plays [moment] through the app's door.
  /// See [raise].
  static void play(
    ChromeMoment moment, {
    bool sound = true,
    bool haptic = true,
  }) => _$bound.raise(moment, sound: sound, haptic: haptic);

  /// Where what a moment plays goes.
  final ChromeCueSink sink;

  final ChromeCueTable? _$table;
  final ValueGetter<bool> _$isRecording;
  final ValueGetter<Duration> _$now;
  final Map<ChromeMoment, Duration> _$heard = {};

  /// What each moment plays.
  ChromeCueTable get table =>
      _$table ?? ChromeCueTable.forPlatform(defaultTargetPlatform);

  /// Plays [moment] through this door. A sink that throws is reported and
  /// goes no further: a missing sound never breaks a gesture.
  ///
  /// Without [sound] or [haptic] that half of the row is left out: for a
  /// moment whose settings have already said which of the two is wanted, as a
  /// notice's have.
  ///
  /// [sample] is a file to play in place of the slot's, at [volume] of the
  /// row's; [pattern] the vibration to feel in place of the kind's. Neither
  /// gives a row a sound or a haptic it does not have.
  void raise(
    ChromeMoment moment, {
    bool sound = true,
    bool haptic = true,
    Uri? sample,
    double volume = 1,
    ChromeHapticPattern? pattern,
  }) {
    var cue = table[moment];
    if (!haptic) cue = cue.copyWith(haptic: () => null);
    if (!sound || !_sounds(moment, cue)) cue = cue.copyWith(sound: () => null);
    if (cue.isNone) return;
    cue = cue.copyWith(
      volume: (cue.volume * volume).clamp(0, 1),
      sample: cue.sound == null || sample == null ? null : () => sample,
      pattern: cue.haptic == null || pattern == null ? null : () => pattern,
    );
    try {
      sink.play(moment, cue);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'chrome_foundation',
          context: ErrorDescription('while playing the cue of ${moment.name}'),
        ),
      );
    }
  }

  bool _sounds(ChromeMoment moment, ChromeCue cue) {
    if (cue.sound == null) return false;
    if (!cue.soundsWhileRecording && _$isRecording()) return false;
    if (cue.soundGap == Duration.zero) return true;
    final now = _$now();
    if (_$heard[moment] case final last? when now - last < cue.soundGap) {
      return false;
    }
    _$heard[moment] = now;
    return true;
  }

  static bool _never() => false;

  static final Stopwatch _$clock = Stopwatch()..start();
  static Duration _elapsed() => _$clock.elapsed;
}
