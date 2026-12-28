// Values are built at run time on purpose: equality must hold without
// const canonicalisation.
// ignore_for_file: prefer_const_constructors

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  group('Reaction', () {
    test('is equal to one that names the same emoji', () {
      expect(Reaction.emoji('👍'), like);
      expect(Reaction.emoji('👍').hashCode, like.hashCode);
      expect(Reaction.custom(ContentKey.document('cat')), cat);
      expect(cat, isNot(dog));
      expect(like, isNot(cat));
    });

    test('goes to its content key and back', () {
      expect(like.key, const ContentKey.unicode('👍'));
      expect(cat.key, const ContentKey.document('cat'));
      for (final reaction in [like, cat]) {
        expect(Reaction.ofKey(reaction.key), reaction);
      }
    });

    test('a custom one never names a unicode emoji', () {
      expect(
        () => Reaction.custom(ContentKey.unicode('👍')),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('MessageReactions', () {
    test('lists the user\'s own in the order they chose them', () {
      final reactions = picture([
        count(like, 5, 2),
        count(heart, 2),
        count(fire, 1, 0),
      ]);

      expect(reactions.own, [fire, like]);
      expect(reactions.total, 8);
      expect(reactions.countOf(heart), count(heart, 2));
      expect(reactions.countOf(party), isNull);
    });

    test('keeps the three newest reactors, the newest last', () {
      final reactions = picture(
        [count(like, 4)],
        recent: [for (var i = 0; i < 4; i++) by(UserId(i + 10), like)],
      );

      expect([for (final r in reactions.recent) r.user], [11, 12, 13]);
    });

    test('compares by value, dates as instants', () {
      MessageReactions build(DateTime date) => MessageReactions(
        [count(like, 1)],
        recent: [Reactor(user: ann, reaction: like, date: date)],
        canSeeList: true,
      );

      expect(build(at(1)), build(at(1).toLocal()));
      expect(build(at(1)).hashCode, build(at(1).toLocal()).hashCode);
      expect(build(at(1)), isNot(build(at(2))));
    });

    test('knows whether a reactor is unread', () {
      expect(
        picture(
          [count(like, 1)],
          recent: [by(ann, like, unread: true)],
        ).hasUnread,
        isTrue,
      );
      expect(MessageReactions.none.hasUnread, isFalse);
      expect(MessageReactions.none.isEmpty, isTrue);
    });

    test('cannot be changed through its lists', () {
      final counts = [count(like, 1)];
      final reactions = picture(counts);
      counts.clear();

      expect(reactions.counts, hasLength(1));
      expect(reactions.counts.clear, throwsUnsupportedError);
      expect(reactions.recent.clear, throwsUnsupportedError);
    });
  });
}
