import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mobile = ChatDoublePressPolicy.mobile();
  const desktop = ChatDoublePressPolicy.desktop();

  group('a press may be one of two', () {
    // (what, possible, selecting, consumed, on text) → phone, desktop
    for (final (what, possible, selecting, consumed, onText, phone, pointer)
        in const [
          ('beside the text', true, false, false, false, true, true),
          ('on the text', true, false, false, true, true, false),
          ('on a link or a chip', true, false, true, false, false, false),
          ('on a link in the text', true, false, true, true, false, false),
          ('while selecting', true, true, false, false, false, false),
          ('where the host has none', false, false, false, false, false, false),
        ]) {
      test('$what: phone $phone, desktop $pointer', () {
        for (final (policy, expected) in [
          (mobile, phone),
          (desktop, pointer),
        ]) {
          expect(
            policy.takes(
              possible: possible,
              selecting: selecting,
              consumed: consumed,
              onText: onText,
            ),
            expected,
            reason: '$policy',
          );
        }
      });
    }
  });

  test('a phone waits 220 ms for the second press, a desktop never', () {
    expect(mobile.window, const Duration(milliseconds: 220));
    expect(mobile.delaysSinglePress, isTrue);
    expect(desktop.delaysSinglePress, isFalse);
  });

  test('the family follows the selection policy', () {
    expect(
      ChatDoublePressPolicy.of(const ChatSelectionPolicy.mobile()),
      isA<ChatDoublePressPolicy$Mobile>(),
    );
    expect(
      ChatDoublePressPolicy.of(const ChatSelectionPolicy.desktop()),
      isA<ChatDoublePressPolicy$Desktop>(),
    );
  });
}
