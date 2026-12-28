import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const like = Reaction.emoji('👍');
  const boost = DenialReason.unlockable('boost');
  const denied = ReactionCapabilities(
    canReact: Capability.denied(DenialReason.restricted()),
    customReactions: Capability.denied(boost),
  );

  test('the default allows everything, within the default limits', () {
    const reactions = ReactionCapabilities();

    expect(reactions.reactionsMode, const ReactionsMode.all());
    expect(reactions.ownReactionsMax, 1);
    expect(reactions.distinctReactionsMax, 11);
    expect(reactions.limits, const ReactionLimits());
    expect(reactions.customReactions.isAllowed, isTrue);
    expect(reactions.canReact.isAllowed, isTrue);
  });

  test('the limits are the ones the tap policy takes', () {
    expect(
      const ReactionCapabilities(
        ownReactionsMax: 3,
        distinctReactionsMax: 5,
      ).limits,
      const ReactionLimits(own: 3, distinct: 5),
    );
  });

  test('differs from its default when a field does', () {
    for (final other in [
      ReactionCapabilities(reactionsMode: ReactionsMode.list(const [like])),
      const ReactionCapabilities(reactionsMode: ReactionsMode.none()),
      const ReactionCapabilities(ownReactionsMax: 2),
      const ReactionCapabilities(distinctReactionsMax: 2),
      const ReactionCapabilities(customReactions: Capability.denied(boost)),
      const ReactionCapabilities(canReact: Capability.denied(boost)),
    ]) {
      expect(other, isNot(const ReactionCapabilities()));
      expect(other.copyWith(), other);
      expect(other.copyWith().hashCode, other.hashCode);
    }
  });

  group('reasonFor', () {
    // Rows: the denial, the group, and the reason the host hears.
    final table = <(ReactionDenial, ReactionCapabilities, DenialReason)>[
      (
        ReactionDenial.off,
        const ReactionCapabilities(reactionsMode: ReactionsMode.none()),
        const DenialReason.reaction(ReactionDenial.off),
      ),
      (
        ReactionDenial.notInChatList,
        ReactionCapabilities(reactionsMode: ReactionsMode.list(const [like])),
        const DenialReason.reaction(ReactionDenial.notInChatList),
      ),
      (ReactionDenial.customUnavailable, denied, boost),
      // The server refused what the value still allowed.
      (
        ReactionDenial.customUnavailable,
        const ReactionCapabilities(),
        const DenialReason.reaction(ReactionDenial.customUnavailable),
      ),
      (
        ReactionDenial.distinctLimit,
        const ReactionCapabilities(),
        const DenialReason.reaction(ReactionDenial.distinctLimit),
      ),
      (ReactionDenial.notAllowed, denied, const DenialReason.restricted()),
      (
        ReactionDenial.notAllowed,
        const ReactionCapabilities(),
        const DenialReason.reaction(ReactionDenial.notAllowed),
      ),
    ];

    for (final (denial, reactions, reason) in table) {
      test('${denial.name} → $reason', () {
        expect(reactions.reasonFor(denial), reason);
      });
    }

    test('every denial has a row', () {
      expect({
        for (final (denial, _, _) in table) denial,
      }, ReactionDenial.values.toSet());
    });
  });
}
