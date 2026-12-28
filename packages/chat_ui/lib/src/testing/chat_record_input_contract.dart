import 'dart:async';

import 'package:chat_ui/src/record/chat_record_focus.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a [ChatRecordInputContract] run needs: the field and its keyboard.
final class ChatRecordInputHarness {
  /// A harness over [input], a field without the focus.
  const ChatRecordInputHarness({required this.input, this.settle, this.close});

  /// The field under test.
  final ChatRecordInput input;

  /// Lets the focus change, and the keyboard come and go as it was asked.
  final Future<void> Function()? settle;

  /// Releases the field after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ChatRecordInput] must have, as a test suite to run
/// against an implementation.
abstract final class ChatRecordInputContract {
  /// Runs the [ChatRecordInput] contract against the harnesses [create]
  /// returns; [create] is called once per test, inside it.
  static void run(
    FutureOr<ChatRecordInputHarness> Function(WidgetTester tester) create,
  ) {
    group('ChatRecordInput contract', () {
      void check(
        String name,
        Future<void> Function(
          ChatRecordInput input,
          Future<void> Function() settle,
        )
        body,
      ) => testWidgets(name, (tester) async {
        final h = await create(tester);
        await body(h.input, h.settle ?? () async {});
        await h.close?.call();
      });

      check('the focus with the keyboard, and both gone', (
        input,
        settle,
      ) async {
        expect(input.hasFocus, isFalse);
        expect(input.isKeyboardUp, isFalse);
        input.takeFocus(raisesKeyboard: true);
        await settle();
        expect(input.hasFocus, isTrue);
        expect(input.isKeyboardUp, isTrue);
        input.releaseFocus();
        await settle();
        expect(input.hasFocus, isFalse);
        expect(input.isKeyboardUp, isFalse);
      });

      check('the focus alone, and the keyboard for it later', (
        input,
        settle,
      ) async {
        input.takeFocus(raisesKeyboard: false);
        await settle();
        expect(input.hasFocus, isTrue);
        expect(input.isKeyboardUp, isFalse);
        input.showKeyboard();
        await settle();
        expect(input.hasFocus, isTrue);
        expect(input.isKeyboardUp, isTrue);
      });

      check('it drops text from when it is told to until it is not', (
        input,
        settle,
      ) async {
        expect(input.dropsText, isFalse);
        input.dropsText = true;
        expect(input.dropsText, isTrue);
        input.dropsText = false;
        expect(input.dropsText, isFalse);
      });

      check('letting go without the focus changes nothing', (
        input,
        settle,
      ) async {
        input.releaseFocus();
        await settle();
        expect(input.hasFocus, isFalse);
        expect(input.isKeyboardUp, isFalse);
      });
    });
  }
}
