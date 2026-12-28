/// R-62...R-66: what raising the phone starts in a chat, per platform.
///
/// **Seam:** `ChatRaisePolicy.actionOf`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

const _rest = ChatRaiseFacts();

/// What is started with something to hear, and with nothing.
typedef _Starts = (ChatRaiseAction, ChatRaiseAction);

const _Starts _none = (ChatRaiseAction.none, ChatRaiseAction.none);
const _Starts _all = (ChatRaiseAction.play, ChatRaiseAction.record);
const _Starts _onlyPlays = (ChatRaiseAction.play, ChatRaiseAction.none);
const _Starts _goesOn = (ChatRaiseAction.resume, ChatRaiseAction.resume);

void main() {
  _Starts startsOf(ChatRaisePolicy policy, ChatRaiseFacts facts) => (
    policy.actionOf(facts, hasUnheard: () => true),
    policy.actionOf(facts, hasUnheard: () => false),
  );

  for (final (name, facts, android, ios) in [
    ('at rest', _rest, _all, _all),
    ('a menu is open', _rest.copyWith(isCovered: true), _none, _none),
    (
      'something in the player',
      _rest.copyWith(isPlayerBusy: true),
      _none,
      _none,
    ),
    (
      'a recording goes on',
      _rest.copyWith(take: ChatRaiseTake.recording),
      _none,
      _none,
    ),
    (
      'a take made by hand waits',
      _rest.copyWith(take: ChatRaiseTake.byHand),
      _none,
      _onlyPlays,
    ),
    (
      'a take a raise began waits',
      _rest.copyWith(take: ChatRaiseTake.raised),
      _goesOn,
      _onlyPlays,
    ),
    (
      'the same, where no voice may be sent any more',
      _rest.copyWith(take: ChatRaiseTake.raised, mayRecord: false),
      _none,
      _onlyPlays,
    ),
    ('text in the input', _rest.copyWith(hasText: true), _none, _all),
    ('a message is edited', _rest.copyWith(isEditing: true), _none, _none),
    (
      'a panel is open',
      _rest.copyWith(panel: ChatRaisePanel.open),
      _all,
      _none,
    ),
    (
      'a panel is expanded',
      _rest.copyWith(panel: ChatRaisePanel.expanded),
      _none,
      _none,
    ),
    (
      'the chat is searched',
      _rest.copyWith(isSearching: true),
      _none,
      _onlyPlays,
    ),
    ('no right to record', _rest.copyWith(mayRecord: false), _none, _onlyPlays),
  ]) {
    test('$name: Android', () {
      expect(startsOf(ChatRaisePolicy.$Android, facts), android);
    });
    test('$name: iOS', () {
      expect(startsOf(ChatRaisePolicy.$IOS, facts), ios);
    });
    test('$name: off', () {
      expect(startsOf(ChatRaisePolicy.off, facts), _none);
    });
  }

  test('the preset of a platform; none without an ear', () {
    expect(
      {for (final it in SoundPlatform.values) it: ChatRaisePolicy.of(it)},
      {
        SoundPlatform.android: ChatRaisePolicy.$Android,
        SoundPlatform.ios: ChatRaisePolicy.$IOS,
        SoundPlatform.desktop: ChatRaisePolicy.off,
        SoundPlatform.web: ChatRaisePolicy.off,
      },
    );
  });

  test('a host changes each rule', () {
    final policy = ChatRaisePolicy.$Android.copyWith(needsEmptyInput: false);
    expect(startsOf(policy, _rest.copyWith(hasText: true)), _all);
    expect(policy, isNot(ChatRaisePolicy.$Android));
    expect(policy.copyWith(needsEmptyInput: true), ChatRaisePolicy.$Android);
  });

  test('what waits to be heard is not looked for in vain', () {
    ChatRaisePolicy.$Android.actionOf(
      _rest.copyWith(isEditing: true),
      hasUnheard: () => fail('nothing would play'),
    );
  });
}
