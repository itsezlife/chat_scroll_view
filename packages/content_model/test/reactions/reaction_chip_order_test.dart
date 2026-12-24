import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

import 'support.dart';

/// The order chips are drawn in: chat kind × what was drawn last.
void main() {
  final rows =
      <
        (
          String,
          List<ChatKind>,
          List<ReactionCount>,
          List<Reaction>,
          List<Reaction>,
        )
      >[
        (
          "the user's first, by chosen order, then the place last drawn",
          [ChatKind.direct],
          [
            count(like, 1),
            count(heart, 1, 2),
            count(fire, 1),
            count(cat, 1, 1),
          ],
          [fire, like, heart, cat],
          [cat, heart, fire, like],
        ),
        (
          'a higher count does not lead',
          [ChatKind.direct],
          [count(like, 1), count(heart, 2)],
          [like, heart],
          [like, heart],
        ),
        (
          'count descending, whatever was drawn or chosen',
          [ChatKind.group, ChatKind.channel],
          [count(like, 1, 0), count(heart, 5), count(fire, 3)],
          [like, heart, fire],
          [heart, fire, like],
        ),
        (
          'a tie keeps the place last drawn',
          [ChatKind.group, ChatKind.channel],
          [count(like, 2), count(heart, 2), count(fire, 2)],
          [fire, like, heart],
          [fire, like, heart],
        ),
        (
          'in a tie one never drawn goes after the drawn ones',
          [ChatKind.group, ChatKind.channel],
          [count(party, 1), count(like, 1), count(heart, 1)],
          [heart, like],
          [heart, like, party],
        ),
        (
          'one never drawn goes last',
          [ChatKind.direct],
          [count(party, 1), count(like, 1)],
          [like],
          [like, party],
        ),
        (
          "nothing drawn yet: the server's order in a tie",
          ChatKind.values,
          [count(fire, 1), count(like, 1), count(heart, 1)],
          const [],
          [fire, like, heart],
        ),
      ];

  for (final (name, kinds, counts, lastDrawn, expected) in rows) {
    for (final kind in kinds) {
      test('${kind.name}: $name', () {
        final order = ReactionChipOrder.of(
          picture(counts),
          kind: kind,
          lastDrawn: lastDrawn,
        );
        expect([for (final entry in order) entry.reaction], expected);
        expect(order, unorderedEquals(counts));
      });
    }
  }
}
