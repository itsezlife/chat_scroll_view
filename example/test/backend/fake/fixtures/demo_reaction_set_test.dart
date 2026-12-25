import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_reaction_set.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ReactionSetContract.run(
    () => const ReactionSetHarness(
      set: DemoReactionSet(),
      outside: Reaction.emoji('🧦'),
      custom: Reaction.custom(ContentKey.document('custom')),
    ),
  );

  test('every emoji of the set has a still, and the first ones move', () {
    const set = DemoReactionSet();
    expect(set.order.length, greaterThan(60));
    expect(set.order.toSet().length, set.order.length);
    for (final reaction in set.order) {
      final still = set.contentOf(reaction, ReactionRole.still);
      final played = set.contentOf(reaction, ReactionRole.activate);
      expect(still, played ?? reaction.key, reason: 'one artwork');
      for (final role in [ReactionRole.appear, ReactionRole.idle]) {
        expect(set.contentOf(reaction, role), played);
      }
    }
    expect(
      set.contentOf(const Reaction.emoji('👍'), ReactionRole.appear),
      isNotNull,
    );
  });
}
