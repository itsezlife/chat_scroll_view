/// The least time between two sounds of one moment, per preset of the cue
/// table. A sound inside it is dropped, so a burst is not a rattle.
abstract final class ChromeCueTiming {
  /// Between two "sent" sounds on Android: 100 ms.
  static const Duration sentGap = Duration(milliseconds: 100);

  /// Between two "sent" sounds in a browser: 300 ms.
  static const Duration sentGapWeb = Duration(milliseconds: 300);

  /// Between two "received" sounds of the open chat: 500 ms.
  static const Duration receivedGap = Duration(milliseconds: 500);
}
