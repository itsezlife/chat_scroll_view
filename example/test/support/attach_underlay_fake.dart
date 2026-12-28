import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/panel_playback_hold.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_test/flutter_test.dart';

/// The chat's input set as the attach sheet meets it: it answers as told and
/// counts what it was asked.
final class AttachUnderlay$Fake extends Fake implements AttachUnderlay {
  /// An input set with its keyboard down; [onYield] hears its panel come up
  /// in the keyboard's place.
  AttachUnderlay$Fake({this.onYield});

  /// Hears the keyboard give its place to the panel.
  final VoidCallback? onYield;

  @override
  bool keyboardUp = false;

  /// How often the keyboard's place was asked for.
  int yields = 0;

  /// How often the keyboard was given back.
  int returns = 0;

  /// Who owned the keyboard, each time it was said.
  final List<bool> owned = [];

  @override
  bool yieldKeyboardToPanel() {
    yields++;
    // As the chat answers: only a raised keyboard gives its place.
    if (!keyboardUp) return false;
    onYield?.call();
    return true;
  }

  @override
  void handOffToKeyboard() => returns++;

  @override
  set surfaceOwnsKeyboard(bool value) => owned.add(value);

  @override
  ChatPlaybackClaim holdChatPlayback() => ChatPlaybackClaim(() {});
}
