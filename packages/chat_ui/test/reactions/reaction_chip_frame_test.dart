/// What a phone's chip paints at each moment of a change, by the numbers.
///
/// **Seam:** [ReactionChipFrame] from a [ReactionChipChange]: no widget.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/reactions/reaction_chip_change.dart';
import 'package:chat_ui/src/reactions/reaction_chip_frame.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _thumb = Reaction.emoji('👍');
const _policy = ReactionChipPolicy.mobile();

ReactionChipPerson _user(int id) => ReactionChipPerson.member(UserId(id));

ReactionChipForm _pictures(List<int> users) => ReactionChipForm.pictures(
  reaction: _thumb,
  count: users.length,
  mine: false,
  people: users.map(_user).toList(),
);

ReactionChipForm _count(int count, {bool mine = false}) =>
    ReactionChipForm.count(reaction: _thumb, count: count, mine: mine);

ReactionChipBox _boxOf(ReactionChipForm form) => ReactionChipLayout.of(
  [form],
  policy: _policy,
  maxWidth: double.infinity,
  countWidth: (text) => 8.0 * text.length,
  inBubble: false,
).chips.single;

List<ReactionChipChange> _change(
  ReactionChipForm? from,
  ReactionChipForm? to,
) => ReactionChipChange.next(
  [if (from != null) ReactionChipChange.still(from, _boxOf(from))],
  [?to],
  progress: 1,
  boxOf: _boxOf,
);

ReactionChipFrame _at(
  ReactionChipChange chip,
  double progress, {
  double grown = 1,
}) => ReactionChipFrame.of(
  chip,
  progress: progress,
  metrics: _policy.metrics,
  grown: grown,
);

void main() {
  test('a chip comes in from half its size and clear, and goes out the same '
      'way', () {
    final appears = _change(null, _count(1)).single;
    final leaves = _change(_count(1), null).single;
    for (final (progress, scale, alpha) in [
      (0.0, 0.5, 0.0),
      (0.25, 0.625, 0.25),
      (0.5, 0.75, 0.5),
      (0.75, 0.875, 0.75),
      (1.0, 1.0, 1.0),
    ]) {
      expect(_at(appears, progress).scale, scale);
      expect(_at(appears, progress).alpha, alpha);
      expect(_at(leaves, 1 - progress).scale, scale);
      expect(_at(leaves, 1 - progress).alpha, alpha);
    }
  });

  test('a chip that moves goes straight, one that comes or goes stays', () {
    const from = Rect.fromLTWH(56, 0, 52, 26);
    const to = Rect.fromLTWH(0, 30, 64, 26);
    Rect at(double progress) => ReactionChipFrame.placeAt(from, to, progress);
    expect(at(0), from);
    expect(at(0.25), const Rect.fromLTWH(42, 7.5, 55, 26));
    expect(at(0.5), const Rect.fromLTWH(28, 15, 58, 26));
    expect(at(0.75), const Rect.fromLTWH(14, 22.5, 61, 26));
    expect(at(1), to);
    expect(ReactionChipFrame.placeAt(null, to, 0), to);
    expect(ReactionChipFrame.placeAt(from, null, 0.5), from);
  });

  test('at rest: the picture 8 from the start, the count 30, half a point '
      'over the middle', () {
    final frame = _at(
      ReactionChipChange.still(_count(1), _boxOf(_count(1))),
      1,
    );
    expect(frame.pillIn(48), const Rect.fromLTWH(0, 0, 48, 26));
    expect(frame.radius, 13);
    expect(frame.picture, const Rect.fromLTWH(8, 3, 20, 20));
    expect(frame.count, const Offset(30, -0.5));
    expect(frame.people, isEmpty);
    expect(frame.chosen, 0);
  });

  test('the chosen colours blend with the change', () {
    final chip = _change(_count(1), _count(2, mine: true)).single;
    expect(
      [
        for (final p in [0.0, 0.25, 1.0]) _at(chip, p).chosen,
      ],
      [0, 0.25, 1],
    );
    expect(_at(chip, 0.25).alpha, 1);
  });

  test('people stand 16 apart, the last painted first, each but the last '
      'cutting 11.67 out of those under it', () {
    final form = _pictures([1, 2, 3]);
    final people = _at(ReactionChipChange.still(form, _boxOf(form)), 1).people;
    expect([for (final person in people) person.rect.left], [64, 48, 32]);
    expect([for (final person in people) person.rect.top], [3, 3, 3]);
    expect([for (final person in people) person.cuts.length], [2, 1, 0]);
    final cut = people.first.cuts.last;
    expect(cut.center, const Offset(58, 13));
    expect(cut.radius, closeTo(11.67, 1e-9));
  });

  test('a person comes from nothing where they will be, the others move', () {
    final chip = _change(_pictures([1]), _pictures([2, 1])).single;
    final frame = _at(chip, 0.25);
    final [moved, came] = frame.people;
    expect(moved.person, _user(1));
    expect(moved.rect.left, 36);
    expect(moved.scale, 1);
    expect(moved.alpha, 1);
    expect(came.person, _user(2));
    expect(came.rect.left, 32);
    expect(came.scale, 0.25);
    expect(came.alpha, 0.25);
    // The ring grows with the picture.
    expect(moved.cuts.single.radius, closeTo(11.67 / 4, 1e-9));
  });

  test('a person goes to nothing at their old place, painted over the one '
      'that takes it', () {
    final chip = _change(_pictures([1, 2]), _pictures([3, 2])).single;
    final people = _at(chip, 0.75).people;
    expect(
      [for (final person in people) person.person],
      [_user(2), _user(3), _user(1)],
    );
    expect([for (final person in people) person.scale], [1, 0.75, 0.25]);
    expect([for (final person in people) person.alpha], [1, 0.75, 0.25]);
    expect(people.last.rect.left, 32);
  });

  test('the whole chip clears its people with it, once each', () {
    final chip = _change(null, _pictures([1])).single;
    final frame = _at(chip, 0.5);
    expect(frame.alpha, 0.5);
    expect(frame.people.single.alpha, 0.5);
    expect(frame.people.single.scale, 1);
  });

  test('a pill that grows with a flight starts a circle and clear', () {
    final still = ReactionChipChange.still(_count(1), _boxOf(_count(1)));
    for (final (grown, width) in [(0.0, 26.0), (0.5, 37.0), (1.0, 48.0)]) {
      final frame = _at(still, 1, grown: grown);
      expect(frame.pillIn(48).width, width);
      expect(frame.alpha, grown);
    }
  });
}
