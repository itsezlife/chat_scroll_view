import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:flutter/foundation.dart';

/// What a view-once surface asks of the device; the host fills it.
///
/// A host without one gives [ViewOnceDevice$None]: then the sound is never
/// known to be off, no recording and no screenshot is noticed, and nothing is
/// kept out of screenshots.
///
/// Fake: `FakeViewOnceDevice` in `testing.dart`, whose
/// `ViewOnceDeviceContract` a host's own is held to.
abstract interface class ViewOnceDevice {
  /// How loud the device plays media, 0 to 1; null when it does not tell.
  Future<double?> readVolume();

  /// Shows the user the device's volume, after an item was refused because
  /// the sound is off.
  void showVolume();

  /// Whether the screen is being recorded or shown elsewhere.
  bool get isScreenRecorded;

  /// Calls [listener] after each screenshot, and as a recording of the screen
  /// begins: both have taken what is shown.
  void addScreenshotListener(VoidCallback listener);

  /// Stops calling [listener].
  void removeScreenshotListener(VoidCallback listener);

  /// A surface opened: [isHidden] keeps the app's window out of screenshots
  /// and recordings, [staysAwake] keeps the screen on.
  ///
  /// What [isHidden] can be on each platform, for the host that fills it:
  ///
  /// - Android: `FLAG_SECURE` on the activity's window. The system refuses the
  ///   screenshot and a recording is black.
  /// - macOS: `NSWindow.sharingType = .none`; Windows:
  ///   `SetWindowDisplayAffinity`, `WDA_EXCLUDEFROMCAPTURE`, or `WDA_MONITOR`
  ///   before Windows 10 2004. The window is left out or black; whether every
  ///   capture tool minds it is the system's.
  /// - iOS: no public call. A recording is seen ([isScreenRecorded]), a
  ///   screenshot only once taken ([addScreenshotListener]).
  /// - Linux and the web: nothing.
  ///
  /// None of them stops a camera pointed at the screen.
  void guard({required bool isHidden, required bool staysAwake});

  /// The surface has left: what [guard] asked for is over. Without a guard it
  /// does nothing.
  void release();
}

/// A device that tells and does nothing.
final class ViewOnceDevice$None implements ViewOnceDevice {
  /// The device.
  const ViewOnceDevice$None();

  @override
  Future<double?> readVolume() async => null;

  @override
  void showVolume() {}

  @override
  bool get isScreenRecorded => false;

  @override
  void addScreenshotListener(VoidCallback listener) {}

  @override
  void removeScreenshotListener(VoidCallback listener) {}

  @override
  void guard({required bool isHidden, required bool staysAwake}) {}

  @override
  void release() {}
}

/// How many times the user saw that an item plays once, for each kind of item
/// and each side. The host keeps it over restarts.
///
/// In memory: [ViewOnceHintStore$Memory]; contract: `ViewOnceHintStoreContract`
/// in `testing.dart`.
abstract interface class ViewOnceHintStore {
  /// How many times it was shown.
  int timesOf({required ViewOnceKind kind, required bool isIncoming});

  /// It is shown once more.
  void shown({required ViewOnceKind kind, required bool isIncoming});
}

/// A store that forgets with the app.
final class ViewOnceHintStore$Memory implements ViewOnceHintStore {
  final Map<(ViewOnceKind, bool), int> _times = {};

  @override
  int timesOf({required ViewOnceKind kind, required bool isIncoming}) =>
      _times[(kind, isIncoming)] ?? 0;

  @override
  void shown({required ViewOnceKind kind, required bool isIncoming}) => _times
      .update((kind, isIncoming), (times) => times + 1, ifAbsent: () => 1);
}
