import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The system's predictive back swipe (Android 14 and later), as the engine
/// sends it: a swipe from the left edge at [y], pulled to [progress].
abstract final class PredictiveBack {
  /// Starts the swipe and pulls it to [progress]; the page shows the pull.
  static Future<void> pull(
    WidgetTester tester, {
    double progress = .5,
    double y = 300,
  }) async {
    await _send(tester, 'startBackGesture', _event(0, y));
    await _send(tester, 'updateBackGestureProgress', _event(progress, y));
    await tester.pump();
  }

  /// Lets go of a pulled swipe: the back happens.
  static Future<void> commit(WidgetTester tester) =>
      _send(tester, 'commitBackGesture');

  /// Pulls and lets go: one whole back swipe.
  static Future<void> swipe(WidgetTester tester) async {
    await pull(tester);
    await commit(tester);
  }

  static Map<String, Object?> _event(double progress, double y) => {
    'touchOffset': <double>[5, y],
    'progress': progress,
    'swipeEdge': 0,
  };

  static Future<void> _send(
    WidgetTester tester,
    String method, [
    Map<String, Object?>? arguments,
  ]) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
}
