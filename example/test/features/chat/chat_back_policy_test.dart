/// The chat's back, by what is open and where the back came from: one
/// layer closes per back, the innermost first, and only then the chat
/// leaves.
library;

import 'package:chat_scroll_view_example/src/features/chat/utils/chat_back_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const none = ChatBackState();
  const keyboard = ChatBackState(keyboardOpen: true);
  const search = ChatBackState(searchOpen: true);
  const searchTyping = ChatBackState(searchOpen: true, keyboardOpen: true);
  const selection = ChatBackState(selection: true);
  const selectionInSearch = ChatBackState(selection: true, searchOpen: true);
  const menu = ChatBackState(optionsMenuOpen: true);
  const menuInSearch = ChatBackState(optionsMenuOpen: true, searchOpen: true);
  const textSelection = ChatBackState(textSelection: true, selection: true);
  const panel = ChatBackState(panelOpen: true);
  const panelInSearch = ChatBackState(panelOpen: true, searchOpen: true);
  const messageMenu = ChatBackState(messageMenuOpen: true, selection: true);

  // state × trigger → step.
  const table = <(String, ChatBackState, ChatBackStep, ChatBackStep)>[
    // name, state, system back, header back
    ('nothing open', none, ChatBackStep.leave, ChatBackStep.leave),
    (
      'keyboard up (composer)',
      keyboard,
      ChatBackStep.closeKeyboard,
      ChatBackStep.leave,
    ),
    ('search', search, ChatBackStep.endSearch, ChatBackStep.endSearch),
    (
      'search with its keyboard up',
      searchTyping,
      ChatBackStep.closeKeyboard,
      ChatBackStep.endSearch,
    ),
    (
      'selection',
      selection,
      ChatBackStep.clearSelection,
      ChatBackStep.clearSelection,
    ),
    (
      'selection over the search',
      selectionInSearch,
      ChatBackStep.clearSelection,
      ChatBackStep.clearSelection,
    ),
    (
      'options menu',
      menu,
      ChatBackStep.closeOptionsMenu,
      ChatBackStep.closeOptionsMenu,
    ),
    (
      'options menu over the search',
      menuInSearch,
      ChatBackStep.closeOptionsMenu,
      ChatBackStep.closeOptionsMenu,
    ),
    (
      'text selection in a selected message',
      textSelection,
      ChatBackStep.clearTextSelection,
      ChatBackStep.clearSelection,
    ),
    ('panel', panel, ChatBackStep.closePanel, ChatBackStep.leave),
    (
      'panel in the search',
      panelInSearch,
      ChatBackStep.closePanel,
      ChatBackStep.endSearch,
    ),
    (
      'message menu',
      messageMenu,
      ChatBackStep.messageMenu,
      ChatBackStep.clearSelection,
    ),
  ];

  for (final (name, state, system, header) in table) {
    test('$name: system back ${system.name}, header back ${header.name}', () {
      expect(ChatBackPolicy.resolve(state, ChatBackTrigger.system), system);
      expect(ChatBackPolicy.resolve(state, ChatBackTrigger.header), header);
    });
  }

  test('in the search, backs close the keyboard, then the search, then the '
      'chat', () {
    final steps = <ChatBackStep>[];
    var state = searchTyping;
    while (true) {
      final step = ChatBackPolicy.resolve(state, ChatBackTrigger.system);
      steps.add(step);
      if (step == ChatBackStep.leave) break;
      state = switch (step) {
        ChatBackStep.closeKeyboard => const ChatBackState(searchOpen: true),
        ChatBackStep.endSearch => none,
        _ => throw StateError('unexpected $step'),
      };
    }
    expect(steps, [
      ChatBackStep.closeKeyboard,
      ChatBackStep.endSearch,
      ChatBackStep.leave,
    ]);
  });

  test('a selection over the search ends first, then the search', () {
    expect(
      ChatBackPolicy.resolve(selectionInSearch, ChatBackTrigger.system),
      ChatBackStep.clearSelection,
    );
    expect(
      ChatBackPolicy.resolve(search, ChatBackTrigger.system),
      ChatBackStep.endSearch,
    );
  });
}
