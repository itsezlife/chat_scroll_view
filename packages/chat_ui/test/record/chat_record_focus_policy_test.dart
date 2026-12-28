/// What each platform does with the text field's focus and the keyboard while
/// a chat is recorded in, and after each way it ends.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const touch = RecordInputClass.touch;
  const mouse = RecordInputClass.mouse;
  const stays = ChatRecordFocusAfter.stays;
  const takes = ChatRecordFocusAfter.takes;
  const table = {
    // While recording; after an ending; after a refused start; typed text;
    // with assistive technology; the keyboard after the system's question.
    (SoundPlatform.android, touch): (
      ChatRecordFocusHold.keeps,
      takes,
      stays,
      false,
      false,
      true,
    ),
    (SoundPlatform.android, mouse): (
      ChatRecordFocusHold.keeps,
      takes,
      stays,
      false,
      false,
      true,
    ),
    (SoundPlatform.ios, touch): (
      ChatRecordFocusHold.keeps,
      stays,
      stays,
      false,
      true,
      false,
    ),
    (SoundPlatform.ios, mouse): (
      ChatRecordFocusHold.keeps,
      stays,
      stays,
      false,
      true,
      false,
    ),
    (SoundPlatform.desktop, touch): (
      ChatRecordFocusHold.whileStarting,
      takes,
      stays,
      false,
      true,
      false,
    ),
    (SoundPlatform.desktop, mouse): (
      ChatRecordFocusHold.whileStarting,
      takes,
      stays,
      false,
      true,
      false,
    ),
    (SoundPlatform.web, touch): (
      ChatRecordFocusHold.never,
      stays,
      stays,
      false,
      true,
      false,
    ),
    (SoundPlatform.web, mouse): (
      ChatRecordFocusHold.never,
      takes,
      takes,
      false,
      true,
      false,
    ),
  };

  for (final MapEntry(
        key: (platform, input),
        value: (hold, after, refused, takesText, assistive, showsAgain),
      )
      in table.entries) {
    for (final width in RecordWidthClass.values) {
      test('${platform.name}, ${input.name}, ${width.name}', () {
        final rules = ChatRecordPolicy.of(
          platform,
        ).focus.rulesFor(input, width);
        expect(rules.hold, hold);
        for (final ending in ChatRecordEnding.values) {
          expect(
            rules.afterEnding(ending),
            ending == ChatRecordEnding.refused ? refused : after,
            reason: ending.name,
          );
        }
        expect(rules.takesText, takesText);
        expect(rules.movesWithAssistiveTechnology, assistive);
        expect(rules.showsKeyboardAfterAccess, showsAgain);
        expect(rules.raisesKeyboard, isFalse);
      });
    }
  }

  test('a host replaces any value, for any window', () {
    const own = ChatRecordFocusRules(
      hold: ChatRecordFocusHold.never,
      after: {ChatRecordEnding.sent: ChatRecordFocusAfter.returns},
      takesText: true,
      raisesKeyboard: true,
      movesWithAssistiveTechnology: false,
      showsKeyboardAfterAccess: true,
    );
    final policy = ChatRecordPolicy.web.copyWith(
      focus: ChatRecordFocusPolicy.web.copyWith(narrowTouch: own),
    );
    expect(policy, isNot(ChatRecordPolicy.web));
    expect(policy.focus.rulesFor(touch, RecordWidthClass.narrow), own);
    expect(
      policy.focus.rulesFor(touch, RecordWidthClass.wide),
      ChatRecordPolicy.web.focus.rulesFor(touch, RecordWidthClass.wide),
    );
    expect(own.afterEnding(ChatRecordEnding.sent), isNot(stays));
    expect(own.afterEnding(ChatRecordEnding.cancelled), stays);
    expect(own.copyWith(), own);
    expect(own.copyWith(hold: ChatRecordFocusHold.keeps), isNot(own));
    expect(own.copyWith(after: const {}), isNot(own));
    expect(own.copyWith(takesText: false), isNot(own));
    expect(own.copyWith(raisesKeyboard: false), isNot(own));
    expect(own.copyWith(movesWithAssistiveTechnology: true), isNot(own));
    expect(own.copyWith(showsKeyboardAfterAccess: false), isNot(own));
    expect(
      const ChatRecordFocusPolicy.all(
        own,
      ).rulesFor(mouse, RecordWidthClass.wide),
      own,
    );
  });
}
