import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const policies = [
    MusicPolicy.android,
    MusicPolicy.ios,
    MusicPolicy.desktop,
    MusicPolicy.web,
  ];
  const voice = MediaItemKind.voice;
  const audio = MediaItemKind.audio;
  const file = MediaItemKind.file;

  group('V-41, M-01: what is music', () {
    // The file, and its kind on android, ios, desktop, web.
    final table =
        <
          (
            String,
            ({bool marked, bool voice, String? mime, String? name}),
            List<MediaItemKind>,
          )
        >[
          (
            'marked as audio',
            (marked: true, voice: false, mime: 'audio/mpeg', name: 'a.mp3'),
            [audio, audio, audio, audio],
          ),
          (
            'marked as a voice, Ogg',
            (marked: true, voice: true, mime: 'audio/ogg', name: null),
            [voice, voice, voice, voice],
          ),
          (
            'marked as a voice, not Ogg',
            (marked: true, voice: true, mime: 'audio/mp4', name: null),
            [voice, voice, voice, audio],
          ),
          for (final mime in [
            'audio/flac',
            'audio/ogg',
            'audio/opus',
            'audio/x-opus+ogg',
            'AUDIO/FLAC',
          ])
            (
              'unmarked $mime',
              (marked: false, voice: false, mime: mime, name: null),
              [audio, audio, audio, file],
            ),
          (
            'unmarked audio/mpeg',
            (marked: false, voice: false, mime: 'audio/mpeg', name: 'a.mp3'),
            [file, audio, audio, file],
          ),
          (
            'unmarked .opus',
            (marked: false, voice: false, mime: null, name: 'A.OPUS'),
            [audio, audio, audio, file],
          ),
          (
            'unmarked .wav',
            (marked: false, voice: false, mime: null, name: 'a.wav'),
            [file, audio, file, file],
          ),
          (
            'a document',
            (marked: false, voice: false, mime: 'text/plain', name: 'opus'),
            [file, file, file, file],
          ),
        ];
    for (final (name, facts, kinds) in table) {
      test(name, () {
        expect([
          for (final policy in policies)
            policy.kindOf(
              marked: facts.marked,
              voice: facts.voice,
              mimeType: facts.mime,
              fileName: facts.name,
            ),
        ], kinds);
      });
    }
  });

  group('V-41, M-02: what a track is called', () {
    const title = (source: MusicNameSource.title, text: 'Morning');
    const performer = (source: MusicNameSource.performer, text: 'The Larks');
    const fileName = (source: MusicNameSource.fileName, text: 'morning.mp3');
    const size = (source: MusicNameSource.byteSize, text: null);
    const unknown = (source: MusicNameSource.unknown, text: null);
    // The track, and its two names on android, ios, desktop, web.
    final table = <(String, MediaItem, List<(MusicName?, MusicName?)>)>[
      (
        'both tags',
        MediaItemFixtures.audio(),
        [for (final _ in policies) (title, performer)],
      ),
      (
        'a title only',
        MediaItemFixtures.audio(performer: ' '),
        [(title, unknown), (title, size), (title, null), (title, unknown)],
      ),
      (
        'a performer only',
        MediaItemFixtures.audio(title: null),
        [
          (fileName, performer),
          (fileName, performer),
          (unknown, performer),
          (fileName, performer),
        ],
      ),
      (
        'a file name only',
        MediaItemFixtures.audio(title: null, performer: ''),
        [
          (fileName, unknown),
          (fileName, size),
          (fileName, null),
          (fileName, unknown),
        ],
      ),
      (
        'nothing',
        MediaItemFixtures.audio(title: null, performer: null, fileName: null),
        [(unknown, unknown), (unknown, size), (unknown, null), (null, unknown)],
      ),
    ];
    for (final (name, item, expected) in table) {
      test(name, () {
        expect([
          for (final policy in policies)
            (policy.titleOf(item), policy.performerOf(item)),
        ], expected);
      });
    }

    test('one line or two', () {
      expect(
        [for (final policy in policies) policy.nameSeparator],
        [null, null, ' – ', ' — '],
      );
    });
  });

  group('V-41, M-28: where a cover comes from', () {
    const embedded = MusicCoverSource.embedded;
    const thumbnail = MusicCoverSource.thumbnail;
    const lookup = MusicCoverSource.lookup;
    const all = [embedded, thumbnail, lookup];
    const local = [embedded, thumbnail];
    // The track, and its sources on android and ios.
    final table = <(String, MediaItem, List<List<MusicCoverSource>>)>[
      ('both tags', MediaItemFixtures.audio(), [all, all]),
      ('one tag', MediaItemFixtures.audio(title: null), [all, local]),
      (
        'no tags',
        MediaItemFixtures.audio(title: null, performer: null),
        [local, local],
      ),
      (
        'an Ogg type',
        MediaItemFixtures.audio(mimeType: 'audio/ogg'),
        [local, local],
      ),
      (
        'an .ogg name',
        MediaItemFixtures.audio(fileName: 'a.ogg'),
        [local, local],
      ),
    ];
    for (final (name, item, expected) in table) {
      test(name, () {
        expect(
          [for (final policy in policies) policy.coversOf(item)],
          [
            ...expected,
            [thumbnail],
            [thumbnail],
          ],
        );
      });
    }

    test('how much is read for an embedded picture', () {
      expect(
        [for (final policy in policies) policy.embeddedCoverBytes],
        [null, 256 * 1024, null, null],
      );
    });
  });

  test("a host's own policy needs no preset", () {
    final own = MusicPolicy.desktop.copyWith(
      extensions: {'mod'},
      titleSources: [MusicNameSource.fileName],
      covers: [MusicCoverSource.lookup],
      looksUpOgg: true,
    );
    final item = MediaItemFixtures.audio(performer: null, fileName: 'tune.ogg');

    expect(own.kindOf(fileName: 'tune.mod'), audio);
    expect(own.kindOf(fileName: 'tune.opus'), file);
    expect(own.titleOf(item)?.text, 'tune.ogg');
    expect(own.coversOf(item), [MusicCoverSource.lookup]);
  });
}
