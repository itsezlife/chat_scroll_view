import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_reactions.dart';

void main() {
  const thumb = Reaction.emoji('👍');
  const heart = Reaction.emoji('❤️');
  const moving = ContentKey.document('thumb');

  ContentKey? pack(ContentKey emoji) => emoji == thumb.key ? moving : null;

  ReactionSetContract.run(
    () => ReactionSetHarness(
      set: TestReactions.bundled,
      outside: const Reaction.emoji('🧦'),
      custom: const Reaction.custom(ContentKey.document('custom')),
    ),
  );

  test('has the reactions that are available now, in their order', () {
    final available = ValueNotifier(AvailableReactions.none);
    addTearDown(available.dispose);
    final set = AppReactionSet(available: available, animated: pack);
    expect(set.order, isEmpty);
    expect(set.contains(thumb), isFalse);
    expect(set.contentOf(thumb, ReactionRole.still), isNull);

    available.value = AvailableReactions(const [heart, thumb]);
    expect(set.order, [heart, thumb]);
    expect(set.contains(thumb), isTrue);
    expect(set.contentOf(thumb, ReactionRole.still), moving);
  });

  test('is one artwork at rest and in motion where the pack has it, the '
      'glyph alone where it has none', () {
    final set = AppReactionSet(
      available: ValueNotifier(AvailableReactions(const [heart, thumb])),
      animated: pack,
    );
    for (final role in [
      ReactionRole.appear,
      ReactionRole.idle,
      ReactionRole.activate,
    ]) {
      expect(set.contentOf(thumb, role), moving);
      expect(set.contentOf(heart, role), isNull);
    }
    expect(set.contentOf(thumb, ReactionRole.still), moving);
    expect(set.contentOf(heart, ReactionRole.still), heart.key);
    expect(set.contentOf(thumb, ReactionRole.around), isNull);
  });

  test('none has no emoji, and draws a custom one all the same', () {
    const set = AppReactionSet.none();
    const custom = Reaction.custom(ContentKey.document('custom'));
    expect(set.order, isEmpty);
    expect(set.contentOf(thumb, ReactionRole.still), isNull);
    expect(set.contentOf(custom, ReactionRole.still), custom.key);
  });
}
