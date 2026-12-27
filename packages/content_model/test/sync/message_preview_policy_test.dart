import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const cover = ContentKey.document('cover');
  const words = (title: 'Unknown title', performer: 'Unknown artist');
  const music = MessagePreviewKind.music;
  const voice = MessagePreviewKind.voice;
  const caption = RichText.plain('listen');

  const policies = [
    MessagePreviewPolicy.android,
    MessagePreviewPolicy.ios,
    MessagePreviewPolicy.desktop,
    MessagePreviewPolicy.web,
  ];
  final lists = [for (final policy in policies) policy.chatList];
  final replies = [for (final policy in policies) policy.reply];

  List<String> texts(
    List<MessagePreviewForm> forms,
    MediaItem item, {
    RichText body = RichText.empty,
  }) => [
    for (final form in forms)
      MessagePreview.of(
        body,
        media: [item],
        form: form,
        songWords: words,
      ).text.plain,
  ];

  List<int> thumbs(List<MessagePreviewForm> forms, MediaItem item) => [
    for (final form in forms)
      MessagePreview.of(
        RichText.empty,
        media: [item],
        form: form,
      ).thumbs.length,
  ];

  group('V-58, P-69: voice and round in the chat list', () {
    test('the caption is the text, and how it stands beside the word', () {
      expect(
        texts(lists, MediaItemFixtures.voice(), body: caption),
        List.filled(4, 'listen'),
      );
      expect(
        [for (final form in lists) form.recordingCaption],
        [
          RecordingCaption.afterGlyph,
          RecordingCaption.afterGlyph,
          RecordingCaption.afterWord,
          RecordingCaption.afterWord,
        ],
      );
    });

    test('the voice glyph, and a forwarded one', () {
      expect(
        [for (final form in lists) form.showsGlyph(voice)],
        [false, true, false, false],
      );
      expect([
        for (final form in lists) form.showsGlyph(voice, forwarded: true),
      ], List.filled(4, false));
    });

    test('a round has its picture, a voice none', () {
      expect(thumbs(lists, MediaItemFixtures.round()), [1, 1, 1, 1]);
      expect(
        thumbs(lists, MediaItemFixtures.round(lifetime: MediaLifetime.once)),
        [1, 0, 1, 1],
      );
      expect(thumbs(lists, MediaItemFixtures.voice()), [0, 0, 0, 0]);
    });

    test('a word for one opened once', () {
      expect(
        [for (final form in lists) form.namesViewOnce],
        [true, false, true, true],
      );
      expect(
        [for (final form in replies) form.namesViewOnce],
        [true, false, true, true],
      );
    });
  });

  group('V-58, P-70: voice and round in a reply', () {
    test('the caption, and how it stands beside the word', () {
      expect(
        [for (final form in replies) form.recordingCaption],
        [
          RecordingCaption.alone,
          RecordingCaption.alone,
          RecordingCaption.afterWord,
          RecordingCaption.afterWord,
        ],
      );
    });

    test('no voice glyph; a round has its picture', () {
      expect([
        for (final form in replies) form.showsGlyph(voice),
      ], List.filled(4, false));
      expect(thumbs(replies, MediaItemFixtures.round()), [1, 1, 1, 1]);
      expect(
        thumbs(replies, MediaItemFixtures.round(lifetime: MediaLifetime.once)),
        [1, 0, 1, 1],
      );
    });
  });

  test('a picture seen once or for a while is told by its kind alone', () {
    for (final forms in [lists, replies]) {
      for (final lifetime in const [
        MediaLifetime.once,
        MediaLifetime.seconds(10),
      ]) {
        for (final item in [
          MediaItemFixtures.photo(lifetime: lifetime),
          MediaItemFixtures.video(lifetime: lifetime),
        ]) {
          expect(texts(forms, item, body: caption), List.filled(4, ''));
          expect(thumbs(forms, item), [0, 0, 0, 0]);
          expect(MessagePreview.of(caption, media: [item]).viewOnce, isTrue);
        }
      }
    }
  });

  test('V-58, P-71: a voice not listened to is marked on the desktop', () {
    for (final forms in [lists, replies]) {
      expect(
        [for (final form in forms) form.marksUnlistened],
        [false, false, true, false],
      );
    }
  });

  group('V-58, M-41: a song', () {
    // The song, its text in the chat list, and in a reply.
    final table = <(String, MediaItem, List<String>, List<String>)>[
      (
        'both names',
        MediaItemFixtures.audio(),
        [
          'The Larks - Morning',
          'Morning — The Larks',
          'The Larks – Morning',
          'Morning - The Larks',
        ],
        [
          '',
          'Morning — The Larks',
          'The Larks – Morning',
          'Morning - The Larks',
        ],
      ),
      (
        'a title only',
        MediaItemFixtures.audio(performer: null),
        ['Unknown artist - Morning', 'Morning', 'Morning', 'Morning'],
        ['', 'Morning', 'Morning', 'Morning'],
      ),
      (
        'a performer only',
        MediaItemFixtures.audio(title: ''),
        [
          'The Larks - Unknown title',
          'The Larks',
          'The Larks – Unknown title',
          'The Larks',
        ],
        ['', 'The Larks', 'The Larks – Unknown title', 'The Larks'],
      ),
      (
        'a file name only',
        MediaItemFixtures.audio(title: null, performer: null),
        List.filled(4, 'morning.mp3'),
        ['', 'morning.mp3', 'morning.mp3', 'morning.mp3'],
      ),
    ];
    for (final (name, item, list, reply) in table) {
      test(name, () {
        expect(texts(lists, item), list);
        expect(texts(replies, item), reply);
      });
    }

    test('a reply shows the caption where the names are not shown', () {
      expect(texts(replies, MediaItemFixtures.audio(), body: caption), [
        'listen',
        'Morning — The Larks',
        'The Larks – Morning',
        'Morning - The Larks',
      ]);
    });

    test('the glyph before it', () {
      expect([
        for (final form in lists) form.showsGlyph(music),
      ], List.filled(4, true));
    });

    test('its cover', () {
      final item = MediaItemFixtures.audio(cover: cover);
      expect(thumbs(lists, item), [0, 1, 0, 0]);
      expect(thumbs(replies, item), [0, 1, 1, 0]);
      expect(thumbs(replies, MediaItemFixtures.audio()), [0, 0, 0, 0]);
    });
  });

  test("a host's own form needs no preset", () {
    const own = MessagePreviewForm(separator: ' / ', songThumb: true);
    expect(
      MessagePreview.of(
        RichText.empty,
        media: [MediaItemFixtures.audio(cover: cover)],
        form: own,
      ),
      const MessagePreview(
        kind: music,
        text: RichText.plain('The Larks / Morning'),
        thumbs: [MessagePreviewThumb(cover)],
        fileName: 'morning.mp3',
      ),
    );
  });
}
