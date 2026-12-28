import 'package:chat_ui/src/view_once/view_once_seams.dart';
import 'package:flutter/foundation.dart';

/// A [ViewOnceDevice] a test sets; held to `ViewOnceDeviceContract`.
final class FakeViewOnceDevice implements ViewOnceDevice {
  /// The volume it tells.
  double? volume = 1;

  @override
  bool isScreenRecorded = false;

  /// How many times the volume was shown.
  int volumeShown = 0;

  /// What the open surface asked for, or null without one.
  ({bool isHidden, bool staysAwake})? guarded;

  final List<VoidCallback> _listeners = [];

  /// Whether someone hears of screenshots.
  bool get isHeard => _listeners.isNotEmpty;

  /// The user takes a screenshot.
  void takeScreenshot() => _tell();

  /// A recording of the screen begins.
  void startRecording() {
    isScreenRecorded = true;
    _tell();
  }

  /// The recording ends.
  void stopRecording() => isScreenRecorded = false;

  void _tell() {
    for (final listener in [..._listeners]) {
      listener();
    }
  }

  @override
  Future<double?> readVolume() async => volume;

  @override
  void showVolume() => volumeShown++;

  @override
  void addScreenshotListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeScreenshotListener(VoidCallback listener) =>
      _listeners.remove(listener);

  @override
  void guard({required bool isHidden, required bool staysAwake}) =>
      guarded = (isHidden: isHidden, staysAwake: staysAwake);

  @override
  void release() => guarded = null;
}
