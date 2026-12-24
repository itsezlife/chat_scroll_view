import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

import 'support.dart';

typedef _Row = ({
  String name,
  MessageReactions effective,
  Set<ReactionTrigger> triggers,
  Reaction reaction,
  ReactionLimits limits,
  ReactionsMode mode,
  bool canReact,
  bool customAvailable,
  ReactionTapResult result,
});

_Row _row(
  String name,
  MessageReactions effective,
  Set<ReactionTrigger> triggers,
  Reaction reaction,
  ReactionTapResult result, {
  ReactionLimits limits = const ReactionLimits(),
  ReactionsMode mode = const ReactionsMode.all(),
  bool canReact = true,
  bool customAvailable = true,
}) => (
  name: name,
  effective: effective,
  triggers: triggers,
  reaction: reaction,
  limits: limits,
  mode: mode,
  canReact: canReact,
  customAvailable: customAvailable,
  result: result,
);

/// The tap policy: state × trigger, one row per line of its table, run for
/// each trigger the line names.
void main() {
  const every = {
    ReactionTrigger.chip,
    ReactionTrigger.pick,
    ReactionTrigger.quick,
  };
  const chip = {ReactionTrigger.chip};
  const choose = {ReactionTrigger.pick, ReactionTrigger.quick};
  const three = ReactionLimits(own: 3);
  const off = ReactionTapResult.denied(ReactionDenial.off);
  const notAllowed = ReactionTapResult.denied(ReactionDenial.notAllowed);
  const notInList = ReactionTapResult.denied(ReactionDenial.notInChatList);
  const noCustom = ReactionTapResult.denied(ReactionDenial.customUnavailable);
  const nothing = ReactionTapResult.set([]);

  final rows = <_Row>[
    _row(
      "T1 the user's: taken off",
      picture([count(like, 2, 0)]),
      every,
      like,
      nothing,
    ),
    _row(
      "T1 one of the user's several: the others stay, in order",
      picture([count(like, 1, 2), count(heart, 1, 1), count(fire, 1, 0)]),
      every,
      heart,
      const ReactionTapResult.set([fire, like]),
      limits: three,
    ),
    _row(
      "T1 the user's at the distinct limit: taken off",
      picture([count(like, 1, 0), count(heart, 1)]),
      every,
      like,
      nothing,
      limits: const ReactionLimits(distinct: 2),
    ),
    _row(
      'T2 under the own limit: appended',
      picture([count(like, 2), count(heart, 1, 0)]),
      every,
      like,
      const ReactionTapResult.set([heart, like]),
      limits: three,
    ),
    _row(
      'T2 on a message without reactions',
      MessageReactions.none,
      choose,
      like,
      const ReactionTapResult.set([like]),
    ),
    _row(
      'T3 at the own limit of one: replaced',
      picture([count(like, 2), count(heart, 1, 0)]),
      every,
      like,
      const ReactionTapResult.set([like]),
    ),
    _row(
      'T3 at the own limit of three: the oldest goes',
      picture([
        count(party, 4),
        count(like, 1, 7),
        count(heart, 1, 3),
        count(fire, 1, 5),
      ]),
      every,
      party,
      const ReactionTapResult.set([fire, like, party]),
      limits: three,
    ),
    _row(
      'T3 past an own limit lowered since: down to the limit',
      picture([
        count(party, 4),
        count(like, 1, 0),
        count(heart, 1, 1),
        count(fire, 1, 2),
      ]),
      every,
      party,
      const ReactionTapResult.set([fire, party]),
      limits: const ReactionLimits(own: 2),
    ),
    _row(
      'T4 new at the distinct limit: unchanged, no own one lost',
      picture([count(like, 1, 0), count(heart, 1)]),
      choose,
      fire,
      const ReactionTapResult.unchanged(),
      limits: const ReactionLimits(distinct: 2),
    ),
    _row(
      'T4 on the message at the distinct limit: allowed',
      picture([count(like, 1, 0), count(heart, 1)]),
      every,
      heart,
      const ReactionTapResult.set([heart]),
      limits: const ReactionLimits(distinct: 2),
    ),
    _row(
      'T5 reactions off',
      picture([count(like, 2)]),
      every,
      like,
      off,
      mode: const ReactionsMode.none(),
    ),
    _row(
      'T5 the user may not react',
      picture([count(like, 2)]),
      every,
      like,
      notAllowed,
      canReact: false,
    ),
    _row(
      'T6 not in the chat\'s list, not on the message',
      picture([count(like, 2)]),
      choose,
      heart,
      notInList,
      mode: ReactionsMode.list(const [like]),
    ),
    _row(
      'T6 before T4: denied, not unchanged',
      picture([count(like, 2)]),
      choose,
      heart,
      notInList,
      mode: ReactionsMode.list(const [like]),
      limits: const ReactionLimits(distinct: 1),
    ),
    _row(
      'T6 not in the list but on the message: allowed',
      picture([count(heart, 2)]),
      every,
      heart,
      const ReactionTapResult.set([heart]),
      mode: ReactionsMode.list(const [like]),
    ),
    _row(
      'T7 custom without the capability',
      picture([count(like, 2)]),
      choose,
      cat,
      noCustom,
      customAvailable: false,
    ),
    _row(
      'T7 custom without the capability, in the chat\'s list: allowed',
      picture([count(like, 2)]),
      choose,
      cat,
      const ReactionTapResult.set([cat]),
      mode: ReactionsMode.list(const [cat]),
      customAvailable: false,
    ),
    _row(
      'T7 custom with the capability: allowed',
      picture([count(like, 2)]),
      choose,
      cat,
      const ReactionTapResult.set([cat]),
    ),
    _row(
      'T8 custom without the capability, on the message: allowed',
      picture([count(cat, 2)]),
      every,
      cat,
      const ReactionTapResult.set([cat]),
      customAvailable: false,
    ),
    _row(
      "T9 the user's taken off while reactions are off",
      picture([count(like, 2, 0)]),
      every,
      like,
      nothing,
      mode: const ReactionsMode.none(),
    ),
    _row(
      "T9 the user's taken off when they may not react",
      picture([count(like, 2, 0)]),
      every,
      like,
      nothing,
      canReact: false,
    ),
    _row(
      'a chip no longer on the message: unchanged',
      picture([count(like, 2)]),
      chip,
      heart,
      const ReactionTapResult.unchanged(),
    ),
  ];

  for (final row in rows) {
    for (final trigger in row.triggers) {
      test('${row.name} | ${trigger.name}', () {
        expect(
          ReactionTap.of(
            effective: row.effective,
            trigger: trigger,
            reaction: row.reaction,
            limits: row.limits,
            mode: row.mode,
            canReact: row.canReact,
            customAvailable: row.customAvailable,
          ),
          row.result,
        );
      });
    }
  }

  test('the default limits', () {
    expect(const ReactionLimits().own, 1);
    expect(const ReactionLimits().distinct, 11);
  });
}
