import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  Uint8List bytes(Object? json) => utf8.encode(jsonEncode(json));
  final emoji = like.key.encoded;
  final custom = cat.key.encoded;

  group('ReactionSetCodec', () {
    const codec = ReactionSetCodec();

    for (final (name, set) in [
      ('nothing chosen', const <Reaction>[]),
      ('one emoji', const [heart]),
      ('several, custom among them, in order', const [cat, like, heart]),
      (
        'an external key',
        const [Reaction.custom(ContentKey.external('a/b c'))],
      ),
    ]) {
      test('round trip: $name', () {
        expect(codec.decode(codec.encode(set)), set);
      });
    }

    test('the bytes are the documented form', () {
      expect(jsonDecode(utf8.decode(codec.encode(const [like, cat]))), {
        'v': 1,
        'set': [emoji, custom],
      });
    });

    test('a form of a later build is ignored, the rest kept', () {
      expect(
        codec.decode(
          bytes({
            'v': 1,
            'set': [emoji, 'zz:later', custom],
            'later': true,
          }),
        ),
        const [like, cat],
      );
    });

    for (final (name, input) in [
      ('not JSON', Uint8List.fromList([0xff, 0x00])),
      ('not an object', bytes([1])),
      ('no version', bytes({'set': <Object>[]})),
      ('another version', bytes({'v': 2, 'set': <Object>[]})),
      ('no set', bytes({'v': 1})),
      (
        'a reaction that is no text',
        bytes({
          'v': 1,
          'set': [7],
        }),
      ),
    ]) {
      test('rejects: $name', () {
        expect(() => codec.decode(input), throwsFormatException);
      });
    }
  });

  group('MessageReactionsCodec', () {
    const codec = MessageReactionsCodec();
    final full = picture(
      [count(like, 3, 1), count(cat, 1, 0), count(heart, 2)],
      recent: [
        by(ann, heart, minute: 1, unread: true),
        by(me, like, minute: 2),
      ],
      canSeeList: true,
    );

    for (final (name, value) in [
      ('no reactions', MessageReactions.none),
      ('counts, own order, reactors, readable list', full),
    ]) {
      test('round trip: $name', () {
        expect(codec.decode(codec.encode(value)), value);
      });
    }

    test('the bytes are the documented form', () {
      final date = at(1).microsecondsSinceEpoch;
      final value = picture(
        [count(like, 3, 1), count(cat, 1)],
        recent: [by(ann, like, minute: 1, unread: true)],
        canSeeList: true,
      );
      expect(jsonDecode(utf8.decode(codec.encode(value))), {
        'v': 1,
        'counts': [
          {'r': emoji, 'n': 3, 'own': 1},
          {'r': custom, 'n': 1},
        ],
        'recent': [
          {'u': 2, 'r': emoji, 'at': date, 'unread': true},
        ],
        'list': true,
      });
    });

    test('a form of a later build is ignored with its reactors', () {
      final decoded = codec.decode(
        bytes({
          'v': 1,
          'counts': [
            {'r': 'zz:later', 'n': 4},
            {'r': emoji, 'n': 1},
          ],
          'recent': [
            {'u': 2, 'r': 'zz:later', 'at': 0},
            {'u': 3, 'r': emoji, 'at': at(5).microsecondsSinceEpoch},
          ],
        }),
      );
      expect(
        decoded,
        picture([count(like, 1)], recent: [by(bob, like, minute: 5)]),
      );
    });

    for (final (name, json) in <(String, Object?)>[
      ('another version', {'v': 9, 'counts': <Object>[]}),
      ('no counts', {'v': 1}),
      (
        'a count of zero',
        {
          'v': 1,
          'counts': [
            {'r': emoji, 'n': 0},
          ],
        },
      ),
      (
        'a count that is no number',
        {
          'v': 1,
          'counts': [
            {'r': emoji, 'n': 'x'},
          ],
        },
      ),
      (
        'a reactor without a date',
        {
          'v': 1,
          'counts': <Object>[],
          'recent': [
            {'u': 1, 'r': emoji},
          ],
        },
      ),
    ]) {
      test('rejects: $name', () {
        expect(() => codec.decode(bytes(json)), throwsFormatException);
      });
    }
  });
}
