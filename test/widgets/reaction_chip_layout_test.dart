/// The forms a message's reaction chips take, where the row goes, and the
/// chips' places in it, for both families.
///
/// **Seam:** `ReactionChipForm.of`, `ReactionChipPolicy` and
/// `ReactionChipLayout.of`, pure; counts are measured 7 wide per character.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _thumb = Reaction.emoji('👍');
const _heart = Reaction.emoji('❤️');
const _custom = Reaction.custom(ContentKey.document('7'));
const _me = UserId(5);

const _mobile = ReactionChipPolicy.mobile();
const _desktop = ReactionChipPolicy.desktop();

Reactor _reactor(int user, Reaction reaction) => Reactor(
  user: UserId(user),
  reaction: reaction,
  date: DateTime.utc(2026),
  mine: user == _me.value,
);

ReactionChipForm _count(
  int count, {
  Reaction reaction = _thumb,
  bool mine = false,
}) => ReactionChipForm.count(reaction: reaction, count: count, mine: mine);

ReactionChipForm _pictures(int people, {Reaction reaction = _thumb}) =>
    ReactionChipForm.pictures(
      reaction: reaction,
      count: people,
      mine: false,
      people: [
        for (var i = 0; i < people; i++) ReactionChipPerson.member(UserId(i)),
      ],
    );

ReactionChipLayout _layout(
  List<ReactionChipForm> forms, {
  ReactionChipPolicy policy = _mobile,
  double maxWidth = 300,
  double minWidth = 0,
  Size time = Size.zero,
  TextDirection direction = TextDirection.ltr,
  bool inBubble = true,
}) => ReactionChipLayout.of(
  forms,
  policy: policy,
  maxWidth: maxWidth,
  minWidth: minWidth,
  time: time,
  textDirection: direction,
  inBubble: inBubble,
  countWidth: (text) => text.length * 7,
);

void main() {
  group('form', () {
    List<ReactionChipForm> forms(
      List<ReactionCount> counts, {
      required ChatKind kind,
      List<Reactor> recent = const [],
      ReactionChipPolicy policy = _mobile,
    }) => ReactionChipForm.of(
      MessageReactions(counts, recent: recent),
      kind: kind,
      policy: policy,
    );

    test('a direct chat shows who reacted, never a count', () {
      ReactionChipForm of(
        ReactionCount count, [
        ReactionChipPolicy policy = _mobile,
      ]) => forms([count], kind: ChatKind.direct, policy: policy).single;
      List<ReactionChipPerson> people(ReactionChipForm form) => switch (form) {
        ReactionChipForm$Pictures(:final people) => people,
        ReactionChipForm$Count() => fail('a count in a direct chat'),
      };
      const mine = ReactionCount(_thumb, count: 1, chosenOrder: 0);
      const theirs = ReactionCount(_thumb, count: 1);
      const both = ReactionCount(_thumb, count: 2, chosenOrder: 0);

      expect(people(of(mine)), const [ReactionChipPerson.me()]);
      expect(of(mine).mine, isTrue);
      expect(people(of(theirs)), const [ReactionChipPerson.peer()]);
      expect(of(theirs).mine, isFalse);
      expect(people(of(both)), const [
        ReactionChipPerson.me(),
        ReactionChipPerson.peer(),
      ]);
      expect(people(of(both, _desktop)), const [
        ReactionChipPerson.peer(),
        ReactionChipPerson.me(),
      ]);
    });

    test('a group shows who reacted while the message has at most three '
        'reactions and the recent reactors are all of them', () {
      final three = forms(
        kind: ChatKind.group,
        const [
          ReactionCount(_thumb, count: 2, chosenOrder: 0),
          ReactionCount(_heart, count: 1),
        ],
        recent: [_reactor(9, _thumb), _reactor(5, _thumb), _reactor(3, _heart)],
      );
      expect(three, [
        ReactionChipForm.pictures(
          reaction: _thumb,
          count: 2,
          mine: true,
          people: const [
            ReactionChipPerson.me(),
            ReactionChipPerson.member(UserId(9)),
          ],
        ),
        ReactionChipForm.pictures(
          reaction: _heart,
          count: 1,
          mine: false,
          people: const [ReactionChipPerson.member(UserId(3))],
        ),
      ]);

      expect(
        forms(
          kind: ChatKind.group,
          const [
            ReactionCount(_thumb, count: 3),
            ReactionCount(_heart, count: 1),
          ],
          recent: [
            _reactor(9, _thumb),
            _reactor(5, _thumb),
            _reactor(3, _heart),
          ],
        ),
        [_count(3), _count(1, reaction: _heart)],
        reason: 'four reactions',
      );
      expect(
        forms(
          kind: ChatKind.group,
          const [ReactionCount(_thumb, count: 2)],
          recent: [_reactor(9, _thumb)],
        ),
        [_count(2)],
        reason: 'one of the two is not known',
      );
    });

    test('a channel always counts', () {
      expect(
        forms(
          kind: ChatKind.channel,
          const [ReactionCount(_thumb, count: 1)],
          recent: [_reactor(9, _thumb)],
        ),
        [_count(1)],
      );
    });

    test('a count is shortened from 1000 on a phone, from 10 000 on a '
        'desktop, cut, not rounded', () {
      const table = [
        (999, '999', '999'),
        (1000, '1K', '1000'),
        (1250, '1.2K', '1250'),
        (1500, '1.5K', '1500'),
        (9999, '9.9K', '9999'),
        (10000, '10K', '10K'),
        (12345, '12.3K', '12.3K'),
        (999999, '999.9K', '999.9K'),
        (1250000, '1.2M', '1.2M'),
        (2000000000, '2B', '2B'),
      ];
      for (final (count, phone, desktop) in table) {
        expect(_mobile.countText(count), phone);
        expect(_desktop.countText(count), desktop);
      }
      expect(_desktop.shortens(9999), isFalse);
      expect(_desktop.shortens(10000), isTrue);
      expect(_desktop.showsExactCount, isTrue);
      expect(_mobile.showsExactCount, isFalse);
    });
  });

  group('the row', () {
    test('is in the bubble or under it by the message', () {
      const table = [
        (ReactionMessageKind.text, true, 5.0, true, 5.0),
        (ReactionMessageKind.caption, true, 12.0, true, 5.0),
        (ReactionMessageKind.media, true, 12.0, false, 5.0),
        (ReactionMessageKind.sticker, false, 8.0, false, 5.0),
        (ReactionMessageKind.emojiOnly, false, 8.0, false, 5.0),
      ];
      for (final (kind, phoneIn, phoneGap, desktopIn, desktopGap) in table) {
        expect(_mobile.inBubble(kind), phoneIn, reason: '$kind');
        expect(_mobile.gapAbove(kind), phoneGap, reason: '$kind');
        expect(_desktop.inBubble(kind), desktopIn, reason: '$kind');
        expect(_desktop.gapAbove(kind), desktopGap, reason: '$kind');
      }
    });

    test('a phone\'s starts 2 before the text; a host gives measures of its '
        'own', () {
      double startOf(ReactionChipPolicy policy) => ReactionChipLayout.of(
        [_count(3)],
        policy: policy,
        maxWidth: 200,
        countWidth: (_) => 8,
      ).chips.single.rect.left;
      expect(startOf(_mobile), -2);
      final own = ReactionChipPolicy.mobile(
        metrics: ReactionChipMetrics.phone.copyWith(bubbleShift: 0, textGap: 9),
      );
      expect(startOf(own), 0);
      expect(own.gapAbove(ReactionMessageKind.text), 9);
      expect(own, isNot(_mobile));
    });

    test('the family is the platform; on the web, the width and the input', () {
      ReactionChipPolicy of(
        TargetPlatform platform, {
        bool web = false,
        bool compact = false,
        bool touch = false,
      }) => ReactionChipPolicy.forPlatform(
        platform: platform,
        isWeb: web,
        compactWidth: compact,
        touch: touch,
      );
      expect(of(TargetPlatform.android), _mobile);
      expect(of(TargetPlatform.iOS), _mobile);
      expect(of(TargetPlatform.macOS), _desktop);
      expect(of(TargetPlatform.windows, compact: true), _desktop);
      for (final platform in TargetPlatform.values) {
        expect(of(platform, web: true), _desktop);
        expect(of(platform, web: true, compact: true), _mobile);
        expect(of(platform, web: true, touch: true), _mobile);
      }
    });
  });

  group('phone layout', () {
    test('a chip of each form', () {
      final chip = _layout([_count(12)]).chips.single;
      // In a bubble it starts 2 before the text.
      expect(chip.rect, const Rect.fromLTWH(-2, 0, 54, 26));
      expect(chip.picture, const Rect.fromLTWH(8, 3, 20, 20));
      expect(chip.count, const Rect.fromLTWH(30, 0, 14, 26));

      // One digit is 7 wide: the chip hugs it, its slot is 12.
      final one = _layout([_count(1)]).chips.single;
      expect(one.rect.width, 47);
      expect(one.count, const Rect.fromLTWH(30, 0, 12, 26));

      final custom = _layout([_count(12, reaction: _custom)]).chips.single;
      expect(custom.rect.width, 56);
      expect(custom.picture, const Rect.fromLTWH(6, 1, 24, 24));
      expect(custom.count, const Rect.fromLTWH(33, 0, 14, 26));

      final people = _layout([_pictures(3)]).chips.single;
      expect(people.rect.width, 8 + 20 + 4 + 2 + 20 + 2 * 16 + 1);
      expect(people.count, isNull);
      expect(people.people, const [
        Rect.fromLTWH(32, 3, 20, 20),
        Rect.fromLTWH(48, 3, 20, 20),
        Rect.fromLTWH(64, 3, 20, 20),
      ]);
    });

    test('chips wrap 4 apart', () {
      final layout = _layout([
        _count(12),
        _count(12),
        _count(1),
      ], maxWidth: 110);
      expect(
        [for (final chip in layout.chips) chip.rect],
        const [
          Rect.fromLTWH(-2, 0, 54, 26),
          Rect.fromLTWH(56, 0, 54, 26),
          Rect.fromLTWH(-2, 30, 47, 26),
        ],
      );
      expect(layout.size, const Size(110, 56));
    });

    test('the time is on the last line while 6 are left between them, else '
        'on a line of its own, 14 tall', () {
      const time = Size(40, 12);
      final beside = _layout([_count(12)], maxWidth: 102, time: time);
      expect(beside.timeOnOwnLine, isFalse);
      expect(beside.size, const Size(102, 26));
      expect(beside.time, const Offset(62, 14));

      final under = _layout([_count(12)], maxWidth: 101, time: time);
      expect(under.timeOnOwnLine, isTrue);
      expect(under.size, const Size(52, 40));
      expect(under.time, const Offset(12, 28));
    });

    test('a row at least as wide as asked puts the time at its end', () {
      final layout = _layout(
        [_count(12)],
        minWidth: 200,
        time: const Size(40, 12),
      );
      expect(layout.size, const Size(200, 26));
      expect(layout.time, const Offset(160, 14));
    });

    test('mirrored: chips from the right, their parts too, the time on its '
        'own line', () {
      final layout = _layout(
        [_count(12), _pictures(2)],
        minWidth: 200,
        time: const Size(40, 12),
        direction: TextDirection.rtl,
      );
      expect(layout.chips.first.rect, const Rect.fromLTWH(148, 0, 54, 26));
      expect(layout.chips.first.picture, const Rect.fromLTWH(26, 3, 20, 20));
      expect(layout.chips.first.count, const Rect.fromLTWH(10, 0, 14, 26));
      expect(layout.chips.last.rect, const Rect.fromLTWH(73, 0, 71, 26));
      expect(layout.chips.last.people, const [
        Rect.fromLTWH(19, 3, 20, 20),
        Rect.fromLTWH(3, 3, 20, 20),
      ]);
      expect(layout.timeOnOwnLine, isTrue);
      expect(layout.time, const Offset(0, 28));
    });

    test('nothing for no reactions', () {
      final layout = _layout(const []);
      expect(layout.size, Size.zero);
      expect(layout.chips, isEmpty);
    });
  });

  group('desktop layout', () {
    ReactionChipLayout layout(
      List<ReactionChipForm> forms, {
      double maxWidth = 300,
      double minWidth = 0,
      Size time = Size.zero,
      TextDirection direction = TextDirection.ltr,
      bool inBubble = false,
    }) => _layout(
      forms,
      policy: _desktop,
      maxWidth: maxWidth,
      minWidth: minWidth,
      time: time,
      direction: direction,
      inBubble: inBubble,
    );

    test('a chip of each form', () {
      final chip = layout([_count(12)]).chips.single;
      expect(chip.rect, const Rect.fromLTWH(0, 0, 47, 22));
      expect(chip.box, const Rect.fromLTWH(5, 2, 18, 18));
      expect(chip.picture, const Rect.fromLTWH(-2, -5, 32, 32));
      expect(chip.count, const Rect.fromLTWH(26, 0, 14, 22));

      final custom = layout([_count(12, reaction: _custom)]).chips.single;
      expect(custom.rect.width, 47);
      expect(custom.picture, const Rect.fromLTWH(4, 1, 20, 20));

      final people = layout([_pictures(3)]).chips.single;
      expect(people.rect.width, 5 + 18 + 1 + 20 + 2 * 13 + 1);
      expect(people.people, const [
        Rect.fromLTWH(24, 1, 20, 20),
        Rect.fromLTWH(37, 1, 20, 20),
        Rect.fromLTWH(50, 1, 20, 20),
      ]);
    });

    test('at most five on a line where the row may choose its width', () {
      final six = [for (var i = 0; i < 6; i++) _count(1)];
      final narrow = layout(six, maxWidth: 1000);
      expect(narrow.size, const Size(3 * 40 + 2 * 4, 22 + 4 + 22));
      expect(narrow.chips[3].rect.topLeft, const Offset(0, 26));

      final wide = layout(six, maxWidth: 1000, minWidth: 400);
      expect(wide.size, const Size(400, 22));
    });

    test('in a bubble the row starts 3 before the text', () {
      final inside = layout([_count(12)], inBubble: true);
      expect(inside.chips.single.rect.left, -3);
      expect(inside.size, const Size(44, 22));
      final mirrored = layout(
        [_count(12)],
        inBubble: true,
        direction: TextDirection.rtl,
      );
      expect(mirrored.chips.single.rect.right, 44 + 3);
    });

    test('the time is on the last line while it fits after the last chip', () {
      const time = Size(40, 12);
      expect(
        layout([_count(12)], maxWidth: 91, time: time).size,
        const Size(91, 22),
      );
      final under = layout([_count(12)], maxWidth: 90, time: time);
      expect(under.timeOnOwnLine, isTrue);
      expect(under.size, const Size(47, 34));
    });
  });
}
