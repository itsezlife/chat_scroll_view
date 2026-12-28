import 'dart:convert';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const codec = NoticeSoundsCodec();
  const all = NoticeSounds(
    group: NoticeSound.tone(NoticeToneId('bell'), volume: 0.5),
    channel: NoticeSound.none(),
    chats: {
      CachedChatId('42'): NoticeSound.none(),
      CachedChatId('43'): NoticeSound.standard(volume: 0),
      CachedChatId('44'): NoticeSound.tone(NoticeToneId('horn')),
    },
  );
  const wire = {
    'group': {'sound': 'tone', 'id': 'bell', 'volume': 0.5},
    'channel': {'sound': 'none'},
    'chats': {
      '42': {'sound': 'none'},
      '43': {'sound': 'default', 'volume': 0.0},
      '44': {'sound': 'tone', 'id': 'horn'},
    },
  };

  test('writes what was chosen, and nothing of the rest', () {
    expect(codec.encode(all), wire);
    expect(codec.encode(const NoticeSounds()), isEmpty);
  });

  test('reads it back, from JSON text too', () {
    expect(codec.decode(wire), all);
    expect(codec.decode(const {}), const NoticeSounds());
    final text = json.encode(codec.encode(all));
    expect(codec.decode(json.decode(text) as Map<String, Object?>), all);
  });

  test('a whole number is a volume, an unknown key is passed over', () {
    expect(
      codec.decode(const {
        'direct': {'sound': 'default', 'volume': 1, 'later': true},
        'topics': <String, Object?>{},
      }),
      const NoticeSounds(direct: NoticeSound.standard(volume: 1)),
    );
  });

  group('refuses, naming the field', () {
    for (final (name, input, field)
        in const <(String, Map<String, Object?>, String)>[
          ('a kind that is no object', {'group': 'bell'}, '"group"'),
          ('chats that are no object', {'chats': <Object?>[]}, '"chats"'),
          ('no sound', {'group': <String, Object?>{}}, '"group.sound"'),
          (
            'a sound of no known name',
            {
              'group': {'sound': 'song'},
            },
            '"group.sound"',
          ),
          (
            'a tone with no id',
            {
              'chats': {
                '42': {'sound': 'tone'},
              },
            },
            '"chats.42.id"',
          ),
          (
            'a tone with an empty id',
            {
              'group': {'sound': 'tone', 'id': ''},
            },
            '"group.id"',
          ),
          (
            'a volume that is no number',
            {
              'group': {'sound': 'default', 'volume': 'loud'},
            },
            '"group.volume"',
          ),
          (
            'a volume past 1',
            {
              'group': {'sound': 'default', 'volume': 1.5},
            },
            '"group.volume"',
          ),
        ]) {
      test(name, () {
        expect(
          () => codec.decode(input),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains(field),
            ),
          ),
        );
      });
    }
  });
}
