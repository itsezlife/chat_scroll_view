import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const limit = 100 * 1024;
  const five = Duration(seconds: 5);

  ToneCandidate file(
    String name, {
    String? mimeType,
    int bytes = limit,
    Duration? length = five,
  }) => ToneCandidate(
    file: Uri.parse('file:///music/$name'),
    name: name,
    bytes: bytes,
    length: length,
    mimeType: mimeType,
  );

  group('the check of a tone made from a file (V-50, N-10): platform x '
      'file', () {
    const type = ToneRefusal.wrongType;
    const large = ToneRefusal.tooLarge;
    const long = ToneRefusal.tooLong;
    const many = ToneRefusal.tooMany;
    // Android, iOS, desktop, web.
    final rows = <(String, ToneCandidate, int, List<ToneRefusal?>)>[
      ('an MP3 at both limits', file('a.mp3'), 0, [null, null, null, type]),
      (
        'an MP3 a byte too large',
        file('a.mp3', bytes: limit + 1),
        0,
        [large, large, large, type],
      ),
      (
        'an MP3 a moment too long',
        file('a.mp3', length: five + const Duration(milliseconds: 1)),
        0,
        [long, long, long, type],
      ),
      (
        'an MP3 whose length cannot be read',
        file('a.mp3', length: null),
        0,
        [long, long, long, type],
      ),
      (
        'an MP3 with no length',
        file('a.mp3', length: Duration.zero),
        0,
        [long, long, long, type],
      ),
      ('an Ogg', file('a.ogg'), 0, [null, type, type, type]),
      ('an M4A', file('a.m4a'), 0, [null, type, type, type]),
      ('a WAV', file('a.wav'), 0, [type, type, type, type]),
      ('a file of no known type', file('a'), 0, [type, type, type, type]),
      ('the hundredth', file('a.mp3'), 99, [null, null, null, type]),
      ('one past a hundred', file('a.mp3'), 100, [null, many, many, type]),
      (
        'wrong in every way',
        file('a.wav', bytes: limit * 2, length: five * 2),
        100,
        [type, type, type, type],
      ),
      (
        'too large, too long and too many',
        file('a.mp3', bytes: limit * 2, length: five * 2),
        100,
        [large, large, large, type],
      ),
    ];
    const platforms = [
      ('Android', ToneRules.android),
      ('iOS', ToneRules.ios),
      ('desktop', ToneRules.desktop),
      ('web', ToneRules.web),
    ];
    for (final (index, (platform, rules)) in platforms.indexed) {
      for (final (name, candidate, saved, expected) in rows) {
        test('$platform: $name', () {
          expect(rules.check(candidate, saved: saved), expected[index]);
        });
      }
    }

    test('adding is offered where a file can pass', () {
      expect(
        [for (final (_, rules) in platforms) rules.takesAny],
        [true, true, true, false],
      );
      expect(ToneRules.ios.copyWith(maxCount: () => 0).takesAny, isFalse);
    });
  });

  group('one file has one type, however it came (N-10, N-11)', () {
    for (final (name, type, candidates) in [
      (
        'MP3',
        'audio/mpeg',
        [
          file('a.mp3'),
          file('A.MP3'),
          file('a.mp3', mimeType: 'audio/mpeg'),
          file('a.mp3', mimeType: 'audio/mp3'),
          file('a', mimeType: 'audio/mpeg3'),
          file('a.mp3', mimeType: 'Audio/MPEG; charset=binary'),
          file('a.mp3', mimeType: 'application/octet-stream'),
          file('a.mp3', mimeType: ''),
        ],
      ),
      (
        'Ogg',
        'audio/ogg',
        [
          file('a.ogg'),
          file('a.oga'),
          file('a.opus'),
          file('voice', mimeType: 'audio/ogg; codecs=opus'),
          file('a.ogg', mimeType: 'application/ogg'),
        ],
      ),
      (
        'M4A',
        'audio/mp4',
        [
          file('a.m4a'),
          file('a', mimeType: 'audio/m4a'),
          file('a', mimeType: 'audio/x-m4a'),
          file('a.m4a', mimeType: 'audio/mp4'),
        ],
      ),
    ]) {
      test(name, () {
        for (final candidate in candidates) {
          expect(
            candidate.type,
            type,
            reason: '${candidate.name}, ${candidate.mimeType}',
          );
        }
      });
    }

    test('a type that says something wins over the name', () {
      expect(file('a.mp3', mimeType: 'audio/wav').type, 'audio/wav');
    });

    test('a host names the types it takes by any of their names', () {
      const rules = ToneRules(mimeTypes: {'audio/mp3', 'audio/wav'});

      expect(rules.check(file('a.mp3'), saved: 0), isNull);
      expect(rules.check(file('a.wav'), saved: 0), isNull);
    });
  });
}
