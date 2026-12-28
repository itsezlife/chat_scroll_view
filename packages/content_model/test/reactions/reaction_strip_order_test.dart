import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

import 'support.dart';

/// What the strip offers: one row per state of the chat.
void main() {
  const set = [like, heart, fire, party];
  List<Reaction> many(int n) => [
    for (var i = 0; i < n; i++) Reaction.custom(ContentKey.document('d$i')),
  ];
  const limits = ReactionLimits(distinct: 2);
  final atLimit = picture([count(cat, 1), count(fire, 3, 0)]);

  final rows =
      <
        ({
          String name,
          List<Reaction> recents,
          ReactionsMode mode,
          MessageReactions effective,
          bool canReact,
          bool custom,
          List<Reaction> reactions,
          bool expands,
          bool flatGrid,
        })
      >[
        (
          name: "distinct limit reached: the message's own, no expand",
          recents: const [party],
          mode: const ReactionsMode.all(),
          effective: atLimit,
          canReact: true,
          custom: false,
          reactions: const [cat, fire],
          expands: false,
          flatGrid: false,
        ),
        (
          name: 'distinct limit reached in a chat with a list',
          recents: const [],
          mode: ReactionsMode.list(many(20)),
          effective: atLimit,
          canReact: true,
          custom: true,
          reactions: const [cat, fire],
          expands: false,
          flatGrid: false,
        ),
        (
          name:
              'a list: in its order, custom ones kept without the '
              'capability, recents left out',
          recents: const [fire],
          mode: ReactionsMode.list(const [heart, cat, like]),
          effective: MessageReactions.none,
          canReact: true,
          custom: false,
          reactions: const [heart, cat, like],
          expands: false,
          flatGrid: false,
        ),
        (
          name: 'a list of 16: no expand',
          recents: const [],
          mode: ReactionsMode.list(many(16)),
          effective: MessageReactions.none,
          canReact: true,
          custom: true,
          reactions: many(16),
          expands: false,
          flatGrid: false,
        ),
        (
          name: 'a list of 17: expands to a flat grid',
          recents: const [],
          mode: ReactionsMode.list(many(17)),
          effective: MessageReactions.none,
          canReact: true,
          custom: true,
          reactions: many(17),
          expands: true,
          flatGrid: true,
        ),
        (
          name: 'all: recents, then the set, each once',
          recents: const [cat, fire],
          mode: const ReactionsMode.all(),
          effective: MessageReactions.none,
          canReact: true,
          custom: true,
          reactions: const [cat, fire, like, heart, party],
          expands: true,
          flatGrid: false,
        ),
        (
          name: 'all, without the custom capability: custom ones dropped',
          recents: const [cat, fire],
          mode: const ReactionsMode.all(),
          effective: MessageReactions.none,
          canReact: true,
          custom: false,
          reactions: const [fire, like, heart, party],
          expands: true,
          flatGrid: false,
        ),
        (
          name: 'all: a recent emoji the set no longer has is dropped',
          recents: const [Reaction.emoji('🦖'), fire],
          mode: const ReactionsMode.all(),
          effective: MessageReactions.none,
          canReact: true,
          custom: true,
          reactions: const [fire, like, heart, party],
          expands: true,
          flatGrid: false,
        ),
        (
          name: 'off: no strip, at the distinct limit too',
          recents: const [fire],
          mode: const ReactionsMode.none(),
          effective: atLimit,
          canReact: true,
          custom: true,
          reactions: const [],
          expands: false,
          flatGrid: false,
        ),
        (
          name: 'the user may not react: no strip',
          recents: const [fire],
          mode: const ReactionsMode.all(),
          effective: MessageReactions.none,
          canReact: false,
          custom: true,
          reactions: const [],
          expands: false,
          flatGrid: false,
        ),
      ];

  for (final row in rows) {
    test(row.name, () {
      final (:reactions, :expands, :flatGrid) = ReactionStripOrder.of(
        recents: row.recents,
        setOrder: set,
        mode: row.mode,
        effective: row.effective,
        limits: limits,
        canReact: row.canReact,
        customAvailable: row.custom,
      );
      expect(reactions, row.reactions);
      expect(expands, row.expands);
      expect(flatGrid, row.flatGrid);
    });
  }

  test('a list compares by value and names each reaction once', () {
    expect(
      ReactionsMode.list(const [like, heart, like]),
      ReactionsMode.list(const [like, heart]),
    );
    expect(
      ReactionsMode.list(const [like, heart]),
      isNot(ReactionsMode.list(const [heart, like])),
    );
  });
}
