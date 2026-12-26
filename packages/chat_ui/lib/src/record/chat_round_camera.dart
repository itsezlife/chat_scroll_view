import 'package:flutter/foundation.dart';

/// What the camera of a round video can do now.
@immutable
final class ChatRoundCameraValue {
  /// Creates a value; without arguments the camera can do nothing more than
  /// record.
  const ChatRoundCameraValue({
    this.canSwitch = false,
    this.hasFlash = false,
    this.isFlashOn = false,
    this.lightsScreen = false,
  });

  /// Whether there is another camera to change to.
  final bool canSwitch;

  /// Whether there is a light: the camera's own, or the screen.
  final bool hasFlash;

  /// Whether the light is on.
  final bool isFlashOn;

  /// Whether the light is the screen, as a front camera's is: the skin makes
  /// it bright while [isFlashOn]. How bright the display itself is, is the
  /// host's.
  final bool lightsScreen;

  @override
  bool operator ==(Object other) =>
      other is ChatRoundCameraValue &&
      other.canSwitch == canSwitch &&
      other.hasFlash == hasFlash &&
      other.isFlashOn == isFlashOn &&
      other.lightsScreen == lightsScreen;

  @override
  int get hashCode => Object.hash(canSwitch, hasFlash, isFlashOn, lightsScreen);

  @override
  String toString() =>
      'ChatRoundCameraValue(switches: $canSwitch, flash: $hasFlash, '
      'on: $isFlashOn, screen: $lightsScreen)';
}

/// The camera under a round video, as far as its buttons need it.
///
/// The record session's contract gives the camera's picture and no way to
/// change the camera, so the host gives this: it owns the recorder. Without
/// one the picture has no buttons.
abstract interface class ChatRoundCamera {
  /// What the camera can do and does.
  ValueListenable<ChatRoundCameraValue> get value;

  /// Changes to the other camera; completes once it records. Not called again
  /// before that. One that fails leaves the camera as it was.
  Future<void> switchCamera();

  /// Turns the light on or off; completes once it is. Not called again before
  /// that.
  Future<void> setFlash({required bool on});
}
