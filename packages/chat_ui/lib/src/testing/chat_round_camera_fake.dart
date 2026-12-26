import 'dart:async';

import 'package:chat_ui/src/record/chat_round_camera.dart';
import 'package:flutter/foundation.dart';

/// A [ChatRoundCamera] without a camera: it writes down what it was asked.
///
/// It has two cameras and a light, until [set] says otherwise.
final class ChatRoundCamera$Fake implements ChatRoundCamera {
  /// Creates a camera.
  ChatRoundCamera$Fake([
    ChatRoundCameraValue value = const ChatRoundCameraValue(
      canSwitch: true,
      hasFlash: true,
    ),
  ]) : _value = ValueNotifier(value);

  final ValueNotifier<ChatRoundCameraValue> _value;
  Completer<void>? _switching;
  Completer<void>? _flashing;

  /// How often it was asked to change.
  int switches = 0;

  /// What the light was told to be.
  final List<bool> flashes = [];

  /// Whether a change waits for [finishSwitch].
  bool holdsSwitch = false;

  /// Whether a change fails.
  bool failsSwitch = false;

  /// Whether the light waits for [finishFlash].
  bool holdsFlash = false;

  @override
  ValueListenable<ChatRoundCameraValue> get value => _value;

  /// Says what the camera can do.
  void set({
    bool? canSwitch,
    bool? hasFlash,
    bool? isFlashOn,
    bool? lightsScreen,
  }) => _value.value = ChatRoundCameraValue(
    canSwitch: canSwitch ?? _value.value.canSwitch,
    hasFlash: hasFlash ?? _value.value.hasFlash,
    isFlashOn: isFlashOn ?? _value.value.isFlashOn,
    lightsScreen: lightsScreen ?? _value.value.lightsScreen,
  );

  @override
  Future<void> switchCamera() async {
    switches++;
    if (holdsSwitch) await (_switching = Completer<void>()).future;
    if (failsSwitch) throw StateError('no other camera');
  }

  /// Ends a change held by [holdsSwitch].
  void finishSwitch() => _switching?.complete();

  @override
  Future<void> setFlash({required bool on}) async {
    flashes.add(on);
    if (holdsFlash) await (_flashing = Completer<void>()).future;
    set(isFlashOn: on);
  }

  /// Ends a wait of [holdsFlash].
  void finishFlash() => _flashing?.complete();

  /// Lets go of its listeners.
  void dispose() => _value.dispose();
}
