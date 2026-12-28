import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

import 'support.dart';

/// The user's pending choice laid over the server's picture: one row per
/// branch.
void main() {
  // The pending choice is made at minute 30.
  final rows = <(String, MessageReactions?, List<Reaction>?, MessageReactions)>[
    (
      'no server picture, nothing pending: nothing',
      null,
      null,
      MessageReactions.none,
    ),
    (
      'nothing pending: the picture as it is',
      picture([count(like, 2, 0)], recent: [by(me, like)]),
      null,
      picture([count(like, 2, 0)], recent: [by(me, like)]),
    ),
    (
      'pending, present, not the user\'s: one more, chosen after the '
          'server\'s',
      picture([count(like, 2), count(heart, 1, 4)], canSeeList: true),
      [heart, like],
      picture(
        [count(like, 3, 5), count(heart, 1, 4)],
        recent: [by(me, heart, minute: 30), by(me, like, minute: 30)],
        canSeeList: true,
      ),
    ),
    (
      'pending, already the user\'s: the count unchanged, the reactor '
          'fresh',
      picture(
        [count(like, 2, 0)],
        recent: [by(me, like, minute: 1, unread: true), by(ann, like)],
      ),
      [like],
      picture(
        [count(like, 2, 0)],
        recent: [by(ann, like), by(me, like, minute: 30)],
      ),
    ),
    (
      'pending, absent: appended with one',
      picture([count(like, 2)]),
      [heart],
      picture(
        [count(like, 2), count(heart, 1, 0)],
        recent: [by(me, heart, minute: 30)],
      ),
    ),
    (
      'no server picture, two pending: both, in the order chosen',
      null,
      [heart, like],
      picture(
        [count(heart, 1, 0), count(like, 1, 1)],
        recent: [by(me, heart, minute: 30), by(me, like, minute: 30)],
      ),
    ),
    (
      'the user\'s, not pending, others\' too: one less, not chosen',
      picture([count(like, 3, 0)], recent: [by(ann, like), by(me, like)]),
      const [],
      picture([count(like, 2)], recent: [by(ann, like)]),
    ),
    (
      'the user\'s alone, not pending: gone',
      picture([count(like, 1, 0)], recent: [by(me, like)]),
      const [],
      MessageReactions.none,
    ),
    (
      'one replaced by another',
      picture([count(like, 1, 0), count(heart, 4)]),
      [heart],
      picture([count(heart, 5, 1)], recent: [by(me, heart, minute: 30)]),
    ),
    (
      'recent reactors: the oldest makes room',
      picture(
        [count(like, 3)],
        recent: [by(ann, like), by(bob, like), by(const UserId(4), like)],
      ),
      [like],
      picture(
        [count(like, 4, 0)],
        recent: [
          by(bob, like),
          by(const UserId(4), like),
          by(me, like, minute: 30),
        ],
      ),
    ),
  ];

  for (final (name, server, pending, expected) in rows) {
    test(name, () {
      expect(
        EffectiveReactions.of(server, pending, me: me, chosenAt: at(30)),
        expected,
      );
    });
  }

  test('another picture under the same pending choice: laid over the new '
      'one', () {
    MessageReactions over(MessageReactions server) =>
        EffectiveReactions.of(server, const [heart], me: me, chosenAt: at(30));

    expect(over(picture([count(heart, 1)])).counts, [count(heart, 2, 0)]);
    expect(over(picture([count(heart, 7)])).counts, [count(heart, 8, 0)]);
  });

  test('the pending choice gone: the server\'s picture shows through', () {
    final server = picture([count(heart, 1)]);
    expect(
      EffectiveReactions.of(server, const [like], me: me, chosenAt: at(30)),
      isNot(server),
    );
    expect(
      EffectiveReactions.of(server, null, me: me, chosenAt: at(30)),
      server,
    );
  });
}
