import 'package:chat_ui/src/record/chat_record_focus.dart';

/// A text field with an on-screen keyboard, that writes down what it is told.
final class FakeChatRecordInput implements ChatRecordInput {
  @override
  bool hasFocus = false;

  @override
  bool isKeyboardUp = false;

  @override
  bool dropsText = false;

  /// How often [showKeyboard] was called.
  int shown = 0;

  @override
  void takeFocus({required bool raisesKeyboard}) {
    hasFocus = true;
    if (raisesKeyboard) isKeyboardUp = true;
  }

  @override
  void releaseFocus() {
    hasFocus = false;
    isKeyboardUp = false;
  }

  @override
  void showKeyboard() {
    shown++;
    isKeyboardUp = true;
  }
}
