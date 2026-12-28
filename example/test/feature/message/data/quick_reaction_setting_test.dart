/// The quick reaction the user chose, against the reactions there are.
///
/// **Seam:** [QuickReactionSetting] over a key-value store.
library;

import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_quick_reaction.dart';

void main() {
  const heart = Reaction.emoji('❤️');
  const thumb = Reaction.emoji('👍');
  const custom = Reaction.custom(ContentKey.document('cat'));
  final both = AvailableReactions(const [thumb, heart]);
  final thumbs = AvailableReactions(const [thumb]);

  for (final (what, chosen, available, expected) in [
    ('nothing chosen', null, both, null),
    ('one there is', heart, both, heart),
    ('one that left the set', heart, thumbs, null),
    ('no set to check it by', heart, AvailableReactions.none, heart),
    ('a custom one, never of the set', custom, thumbs, custom),
  ]) {
    test('$what counts as ${expected ?? 'no choice'}', () async {
      final setting = await TestQuickReaction.load(FakeKeyValueStore());
      if (chosen != null) await setting.reaction.set(chosen);
      expect(setting.chosenOf(available), expected);
    });
  }

  test('a choice that left the set stays kept, and counts again once the '
      'reaction is back', () async {
    final store = FakeKeyValueStore();
    final setting = await TestQuickReaction.load(store);
    await setting.reaction.set(heart);
    expect(setting.chosenOf(thumbs), isNull);

    final next = await TestQuickReaction.load(store);
    expect(next.reaction.value.value, heart);
    expect(next.chosenOf(both), heart);
  });
}
