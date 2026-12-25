import 'package:chat_ui/src/back/chat_back_ladder.dart';
import 'package:chat_ui/src/back/chat_back_policy.dart';
import 'package:chat_ui/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // What is open × where the backs come from → the layers closed until the
  // chat leaves, one per back.
  const table = <(String, ChatBackState, ChatBackTrigger, List<ChatBackStep>)>[
    ('nothing', ChatBackState(), ChatBackTrigger.system, [ChatBackStep.leave]),
    ('nothing', ChatBackState(), ChatBackTrigger.header, [ChatBackStep.leave]),
    (
      'everything but a menu',
      ChatBackState(
        keyboardOpen: true,
        textSelection: true,
        selection: true,
        panelOpen: true,
        searchOpen: true,
      ),
      ChatBackTrigger.system,
      [
        ChatBackStep.closeKeyboard,
        ChatBackStep.clearTextSelection,
        ChatBackStep.clearSelection,
        ChatBackStep.closePanel,
        ChatBackStep.endSearch,
        ChatBackStep.leave,
      ],
    ),
    (
      'everything but a menu',
      ChatBackState(
        keyboardOpen: true,
        textSelection: true,
        selection: true,
        panelOpen: true,
        searchOpen: true,
      ),
      ChatBackTrigger.header,
      [ChatBackStep.clearSelection, ChatBackStep.endSearch, ChatBackStep.leave],
    ),
  ];
  for (final (name, state, trigger, steps) in table) {
    test('$name open, ${trigger.name} backs: '
        '${steps.map((step) => step.name).join(', ')}', () {
      final surfaces = ChatBackSurfaces$Fake(state: state);
      final ladder = ChatBackLadder(surfaces);
      final left = [for (final _ in steps) ladder.run(trigger)];
      expect(surfaces.log, steps);
      expect(left, [for (final step in steps) step == ChatBackStep.leave]);
    });
  }

  test('an open menu takes the back itself: nothing is closed', () {
    for (final (state, trigger) in [
      (const ChatBackState(optionsMenuOpen: true), ChatBackTrigger.system),
      (const ChatBackState(optionsMenuOpen: true), ChatBackTrigger.header),
      (const ChatBackState(messageMenuOpen: true), ChatBackTrigger.system),
    ]) {
      final surfaces = ChatBackSurfaces$Fake(state: state);
      expect(ChatBackLadder(surfaces).run(trigger), isFalse);
      expect(surfaces.log, isEmpty);
    }
  });

  test('a chat with nothing to go back to says it stayed', () {
    final surfaces = ChatBackSurfaces$Fake(canLeave: false);
    expect(ChatBackLadder(surfaces).run(ChatBackTrigger.system), isFalse);
    expect(surfaces.log, [ChatBackStep.leave]);
  });
}
